import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "replyBody", "searchInput", "messages",
    "typingIndicator", "typingLabel", "messageCount",
    "presenceBadge", "unreadBadge", "unreadBadgeLabel", "unreadDivider",
    "lightbox", "lightboxImage", "lightboxLabel", "lightboxDownload"
  ]
  static values = {
    conversationId: Number,
    lastMessageId: Number,
    contactName: String,
    unreadCount: Number
  }

  connect() {
    this.baseTitle = document.title
    this.pendingReadAck = this.hasUnreadCountValue && this.unreadCountValue > 0

    this.keydownHandler = (event) => {
      if (event.key === "Escape") {
        this.closeLightbox()
      }
      if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === "k") {
        if (this.hasSearchInputTarget) {
          event.preventDefault()
          this.searchInputTarget.focus()
          this.searchInputTarget.select()
        }
      }
    }
    window.addEventListener("keydown", this.keydownHandler)

    this.focusHandler = () => {
      if (this.isActivelyViewing() && this.pendingReadAck) {
        this.scheduleMarkRead(1800)
      }
    }
    window.addEventListener("focus", this.focusHandler)
    document.addEventListener("visibilitychange", this.focusHandler)

    this.scrollHandler = () => {
      if (this.isActivelyViewing() && this.pendingReadAck) {
        this.scheduleMarkRead(1800)
      }
    }

    if (this.hasMessagesTarget) {
      this.scrollToInitialPosition()
      this.messagesTarget.addEventListener("scroll", this.scrollHandler, { passive: true })
      this.messagesObserver = new MutationObserver((mutations) => {
        const addedMessage = mutations.some((m) =>
          Array.from(m.addedNodes).some((node) => node.nodeType === 1 && node.hasAttribute("data-message-id"))
        )
        if (addedMessage && this.wasNearBottomBeforeAppend !== false) {
          this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
        }
      })
      this.messagesObserver.observe(this.messagesTarget, { childList: true })
    }

    if (this.pendingReadAck) {
      this.updateTitleBadge(this.unreadCountValue)
    }

    if (this.hasConversationIdValue && this.conversationIdValue > 0) {
      this.connectCable()
    }
  }

  disconnect() {
    window.removeEventListener("keydown", this.keydownHandler)
    window.removeEventListener("focus", this.focusHandler)
    document.removeEventListener("visibilitychange", this.focusHandler)
    if (this.hasMessagesTarget && this.scrollHandler) {
      this.messagesTarget.removeEventListener("scroll", this.scrollHandler)
    }
    if (this.messagesObserver) this.messagesObserver.disconnect()
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer)
    if (this.heartbeatTimer) clearInterval(this.heartbeatTimer)
    if (this.markReadTimer) clearTimeout(this.markReadTimer)
    if (this.dividerFadeTimer) clearTimeout(this.dividerFadeTimer)
    if (this.typingHideTimer) clearTimeout(this.typingHideTimer)
    if (this.typingDebounceTimer) clearTimeout(this.typingDebounceTimer)
    if (this.socket) this.socket.close()
    this.updateTitleBadge(0)
  }

  isActivelyViewing() {
    return document.visibilityState === "visible" && document.hasFocus() && this.isNearBottom()
  }

  isNearBottom() {
    if (!this.hasMessagesTarget) return true
    const el = this.messagesTarget
    return el.scrollHeight - el.scrollTop - el.clientHeight <= 160
  }

  scrollToInitialPosition() {
    if (!this.hasMessagesTarget) return
    if (this.hasUnreadDividerTarget) {
      const targetOffset = Math.max(0, this.unreadDividerTarget.offsetTop - 48)
      this.messagesTarget.scrollTop = targetOffset
    } else {
      this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
    }
  }

  insertSavedReply(event) {
    const value = event.target.value
    if (!value || !this.hasReplyBodyTarget) return

    this.replyBodyTarget.value = value
    this.replyBodyTarget.focus()
    event.target.value = ""
  }

  connectCable() {
    if (this.socket && this.socket.readyState <= 1) return

    const protocol = window.location.protocol === "https:" ? "wss:" : "ws:"
    this.socket = new WebSocket(`${protocol}//${window.location.host}/cable`)
    this.cableIdentifier = JSON.stringify({
      channel: "ConversationChannel",
      conversation_id: this.conversationIdValue
    })

    this.socket.addEventListener("open", () => {
      this.socket.send(JSON.stringify({ command: "subscribe", identifier: this.cableIdentifier }))
    })

    this.socket.addEventListener("message", (event) => {
      const payload = JSON.parse(event.data)
      if (payload.type === "confirm_subscription") {
        this.socket.send(JSON.stringify({
          command: "message",
          identifier: this.cableIdentifier,
          data: JSON.stringify({ action: "catch_up", after_id: this.lastMessageIdValue || 0 })
        }))
        this.startHeartbeat()
        if (this.pendingReadAck && this.isActivelyViewing()) {
          this.scheduleMarkRead(2500)
        }
        return
      }

      const msg = payload.message
      if (!msg) return

      if (msg.type === "presence" && msg.role === "contact") {
        this.updatePresence(msg)
      } else if (msg.type === "read_receipt" && msg.reader_type === "agent") {
        this.clearUnreadHighlights()
      } else if (msg.type === "message" && msg.message) {
        this.appendMessage(msg.message, true)
      } else if (msg.type === "catch_up" && Array.isArray(msg.messages)) {
        msg.messages.forEach((m) => this.appendMessage(m, false))
      } else if (msg.type === "typing" && msg.sender_type !== "agent") {
        if (msg.typing) {
          const label = msg.sender_type === "bot" ? "AI is thinking..." : "Customer is typing..."
          this.showTyping(label)
        } else {
          this.hideTyping()
        }
      }
    })

    this.socket.addEventListener("close", () => {
      this.stopHeartbeat()
      this.reconnectTimer = setTimeout(() => this.connectCable(), 4000)
    })
  }

  startHeartbeat() {
    this.stopHeartbeat()
    this.heartbeatTimer = setInterval(() => {
      if (this.socket && this.socket.readyState === 1 && this.cableIdentifier) {
        this.socket.send(JSON.stringify({
          command: "message",
          identifier: this.cableIdentifier,
          data: JSON.stringify({ action: "heartbeat" })
        }))
      }
    }, 20000)
  }

  stopHeartbeat() {
    if (this.heartbeatTimer) {
      clearInterval(this.heartbeatTimer)
      this.heartbeatTimer = null
    }
  }

  updatePresence(payload) {
    if (!this.hasPresenceBadgeTarget) return
    const el = this.presenceBadgeTarget
    const dot = el.querySelector("[data-presence-dot]")
    const labelEl = el.querySelector("[data-presence-label]")

    const state = (payload && typeof payload === "object" && payload.state)
      ? payload.state
      : (payload ? "live" : "offline")
    const lastSeenIso = payload && typeof payload === "object" ? payload.last_seen_at : null

    el.dataset.presenceState = state
    if (lastSeenIso) el.dataset.lastSeenAt = lastSeenIso

    el.classList.remove(
      "hidden",
      "border-emerald-500/35", "bg-emerald-500/12", "text-emerald-300",
      "border-amber-500/35", "bg-amber-500/10", "text-amber-300",
      "border-white/10", "bg-white/[0.04]", "text-zinc-400"
    )
    el.classList.add("inline-flex")

    if (dot) {
      dot.classList.remove("bg-emerald-400", "animate-pulse", "bg-amber-400", "bg-zinc-500")
    }

    if (state === "live") {
      el.classList.add("border-emerald-500/35", "bg-emerald-500/12", "text-emerald-300")
      el.title = "Customer is currently in this chat room"
      if (dot) dot.classList.add("bg-emerald-400", "animate-pulse")
      if (labelEl) labelEl.textContent = "LIVE"
    } else if (state === "online") {
      el.classList.add("border-amber-500/35", "bg-amber-500/10", "text-amber-300")
      el.title = "Customer is online in another chat or page"
      if (dot) dot.classList.add("bg-amber-400")
      if (labelEl) labelEl.textContent = "Online · Away"
    } else {
      el.classList.add("border-white/10", "bg-white/[0.04]", "text-zinc-400")
      el.title = "Customer is offline"
      if (dot) dot.classList.add("bg-zinc-500")
      if (labelEl) {
        const rel = this.formatRelativeTime(lastSeenIso || el.dataset.lastSeenAt)
        labelEl.textContent = rel ? `Offline · Last seen ${rel}` : "Offline"
      }
    }
  }

  formatRelativeTime(isoString) {
    if (!isoString) return ""
    const date = new Date(isoString)
    if (Number.isNaN(date.getTime())) return ""
    const diffSec = Math.max(0, Math.floor((Date.now() - date.getTime()) / 1000))
    if (diffSec < 60) return "just now"
    const mins = Math.floor(diffSec / 60)
    if (mins < 60) return `${mins}m ago`
    const hrs = Math.floor(mins / 60)
    if (hrs < 24) return `${hrs}h ago`
    const days = Math.floor(hrs / 24)
    return `${days}d ago`
  }

  scheduleMarkRead(delayMs = 2500) {
    if (this.markReadTimer) clearTimeout(this.markReadTimer)
    this.markReadTimer = setTimeout(() => {
      if (this.pendingReadAck && this.isActivelyViewing()) {
        this.sendMarkRead()
      }
    }, delayMs)
  }

  markReadNow() {
    if (this.markReadTimer) clearTimeout(this.markReadTimer)
    if (!this.pendingReadAck && !(this.unreadCountValue > 0)) {
      this.clearUnreadHighlights()
      return
    }
    this.sendMarkRead()
  }

  sendMarkRead() {
    if (!this.lastMessageIdValue || this.lastMessageIdValue <= 0) return

    this.pendingReadAck = false
    this.clearUnreadHighlights()

    if (!this.socket || this.socket.readyState !== 1 || !this.cableIdentifier) {
      this.pendingReadAck = true
      return
    }

    this.socket.send(JSON.stringify({
      command: "message",
      identifier: this.cableIdentifier,
      data: JSON.stringify({ action: "mark_read", last_read_id: this.lastMessageIdValue })
    }))
  }

  clearUnreadHighlights() {
    this.unreadCountValue = 0
    this.updateUnreadIndicators(0)
    this.updateTitleBadge(0)

    if (this.hasMessagesTarget) {
      const unreadRows = this.messagesTarget.querySelectorAll('[data-unread-message="true"]')
      unreadRows.forEach((row) => {
        row.setAttribute("data-unread-message", "false")

        const bubble = row.querySelector("[data-message-bubble]")
        if (bubble) {
          bubble.classList.remove(
            "border-cyan-400/55",
            "border-l-2",
            "border-l-cyan-400",
            "bg-cyan-500/[0.085]",
            "text-white",
            "ring-1",
            "ring-cyan-400/20"
          )
          bubble.classList.add("border-white/10", "bg-[#11141a]", "text-zinc-100")
        }

        const pill = row.querySelector("[data-unread-pill]")
        if (pill) pill.remove()

        const sender = row.querySelector("strong")
        if (sender) {
          sender.classList.remove("text-cyan-200")
          sender.classList.add("text-zinc-300")
        }

        const avatar = row.querySelector("span[aria-hidden='true']")
        if (avatar) {
          avatar.classList.remove("border-cyan-400/55", "bg-cyan-500/15", "text-cyan-200")
          avatar.classList.add("border-white/15", "bg-zinc-800", "text-zinc-200")
        }
      })

      const divider = document.getElementById("unread_messages_divider")
      if (divider) {
        divider.classList.add("opacity-0")
        if (this.dividerFadeTimer) clearTimeout(this.dividerFadeTimer)
        this.dividerFadeTimer = setTimeout(() => divider.remove(), 450)
      }
    }
  }

  updateTitleBadge(count) {
    if (!this.baseTitle) return
    document.title = count > 0 ? `(${count}) ${this.baseTitle}` : this.baseTitle
  }

  appendMessage(msg, isLive = false) {
    if (!msg || !this.hasMessagesTarget) return
    if (this.messagesTarget.querySelector(`[data-message-id="${msg.id}"]`)) return
    if (msg.id <= (this.lastMessageIdValue || 0)) return
    this.lastMessageIdValue = msg.id

    if (msg.sender_type !== "agent") {
      this.hideTyping()
    }

    if (this.hasMessageCountTarget) {
      const next = (parseInt(this.messageCountTarget.textContent, 10) || 0) + 1
      this.messageCountTarget.textContent = `${next} ${next === 1 ? "message" : "messages"}`
    }

    const senderType = msg.sender_type || "system"
    const formattedTime = this.formatTimestamp(msg.created_at)

    if (senderType === "system") {
      const wrap = document.createElement("div")
      wrap.id = `message_${msg.id}`
      wrap.setAttribute("data-message-id", String(msg.id))
      wrap.className = "flex items-center justify-center gap-3 py-1.5"

      const leftLine = document.createElement("span")
      leftLine.className = "hidden h-px flex-1 bg-white/[0.08] sm:block"
      leftLine.setAttribute("aria-hidden", "true")

      const pill = document.createElement("div")
      pill.className = "flex min-w-0 max-w-full items-start gap-2 rounded-xl border border-white/10 bg-[#11141a]/90 px-3 py-2 text-xs leading-snug text-zinc-300 sm:max-w-2xl sm:items-center sm:px-3.5"

      const text = document.createElement("span")
      text.className = "min-w-0 break-words"
      text.textContent = msg.body || ""
      pill.appendChild(text)

      if (formattedTime) {
        const time = document.createElement("span")
        time.className = "shrink-0 whitespace-nowrap font-mono text-[10px] text-zinc-500"
        time.textContent = `· ${formattedTime}`
        pill.appendChild(time)
      }

      const rightLine = document.createElement("span")
      rightLine.className = "hidden h-px flex-1 bg-white/[0.08] sm:block"
      rightLine.setAttribute("aria-hidden", "true")

      wrap.appendChild(leftLine)
      wrap.appendChild(pill)
      wrap.appendChild(rightLine)
      this.messagesTarget.appendChild(wrap)
      this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
      return
    }

    const isContact = senderType === "contact"
    const isBot = senderType === "bot"
    const isUnread = isContact && !msg.read_at
    const attachments = Array.isArray(msg.attachments) ? msg.attachments : []
    const hasAttachments = attachments.length > 0
    const rawBody = msg.body || ""
    const showBodyText = !(hasAttachments && rawBody.trim() === "[Attachment]")
    const contactName = this.hasContactNameValue && this.contactNameValue ? this.contactNameValue : "Customer"

    this.wasNearBottomBeforeAppend = this.isNearBottom()

    if (isUnread) {
      const nextUnread = (this.unreadCountValue || 0) + 1
      this.unreadCountValue = nextUnread
      this.updateUnreadIndicators(nextUnread)
      this.updateTitleBadge(nextUnread)
      this.ensureUnreadDivider(nextUnread)
      this.pendingReadAck = true
      if (this.isActivelyViewing()) {
        this.scheduleMarkRead(2500)
      }
    }

    const row = document.createElement("div")
    row.id = `message_${msg.id}`
    row.setAttribute("data-message-id", String(msg.id))
    row.setAttribute("data-unread-message", String(isUnread))
    row.className = `flex ${isContact ? "justify-start" : "justify-end"}`

    const inner = document.createElement("div")
    inner.className = `flex max-w-[94%] items-start gap-2 sm:max-w-[80%] sm:gap-2.5 ${isContact ? "" : "flex-row-reverse"}`

    const avatar = document.createElement("span")
    avatar.setAttribute("aria-hidden", "true")
    const avatarPalette = isContact && isUnread
      ? "border-cyan-400/55 bg-cyan-500/15 text-cyan-200"
      : isContact
        ? "border-white/15 bg-zinc-800 text-zinc-200"
        : isBot
          ? "border-cyan-500/35 bg-cyan-500/15 text-cyan-300"
          : "border-blue-500/35 bg-blue-500/15 text-blue-300"
    avatar.className = `mt-0.5 flex h-7 w-7 shrink-0 items-center justify-center rounded-full border font-mono text-[10px] font-semibold sm:h-8 sm:w-8 sm:text-[11px] ${avatarPalette}`
    avatar.textContent = isContact
      ? contactName.split(/\s+/).slice(0, 2).map((p) => p[0] || "").join("").toUpperCase() || "U"
      : isBot
        ? "AI"
        : "AG"

    const article = document.createElement("article")
    article.setAttribute("data-message-bubble", "")
    const bubblePalette = isContact && isUnread
      ? "border-cyan-400/55 border-l-2 border-l-cyan-400 bg-cyan-500/[0.085] text-white ring-1 ring-cyan-400/20 rounded-tl-sm"
      : isContact
        ? "border-white/10 bg-[#11141a] text-zinc-100 rounded-tl-sm"
        : isBot
          ? "border-cyan-500/25 bg-cyan-500/[0.07] text-cyan-50 rounded-tr-sm"
          : "border-blue-500/30 bg-blue-500/[0.11] text-blue-50 rounded-tr-sm"
    article.className = `min-w-0 rounded-2xl border px-3 py-2.5 transition-colors duration-300 sm:px-4 sm:py-3 ${bubblePalette}`

    const header = document.createElement("div")
    header.className = "mb-1.5 flex flex-wrap items-center justify-between gap-x-3 gap-y-0.5 font-mono text-[11px]"

    const senderWrap = document.createElement("div")
    senderWrap.className = "flex items-center gap-2"

    const sender = document.createElement("strong")
    const roleColor = isContact && isUnread
      ? "text-cyan-200"
      : isContact
        ? "text-zinc-300"
        : isBot
          ? "text-cyan-300"
          : "text-blue-300"
    sender.className = `font-medium ${roleColor}`
    sender.textContent = isContact
      ? `${contactName} · Customer`
      : isBot
        ? "AI Assistant · Bot"
        : "Support Agent"
    senderWrap.appendChild(sender)

    if (isUnread) {
      const pill = document.createElement("span")
      pill.setAttribute("data-unread-pill", "")
      pill.className = "rounded-full border border-cyan-400/45 bg-cyan-500/20 px-1.5 py-px font-mono text-[9px] font-semibold uppercase tracking-wider text-cyan-200"
      pill.textContent = "New"
      senderWrap.appendChild(pill)
    }

    const time = document.createElement("span")
    time.className = "whitespace-nowrap text-zinc-500"
    time.textContent = formattedTime

    header.appendChild(senderWrap)
    header.appendChild(time)
    article.appendChild(header)

    if (showBodyText) {
      const body = document.createElement("div")
      body.className = "whitespace-pre-wrap break-words text-sm leading-relaxed"
      const linkClass = isBot
        ? "font-medium text-cyan-300 underline decoration-cyan-400/50 underline-offset-2 transition hover:text-cyan-200"
        : "font-medium text-blue-300 underline decoration-blue-400/50 underline-offset-2 transition hover:text-blue-200"
      this.renderSafeFormattedText(body, rawBody, linkClass)
      article.appendChild(body)
    }

    if (hasAttachments) {
      this.renderAttachments(article, attachments, showBodyText)
    }

    inner.appendChild(avatar)
    inner.appendChild(article)
    row.appendChild(inner)
    this.messagesTarget.appendChild(row)
    if (this.wasNearBottomBeforeAppend !== false) {
      this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
    }
  }

  renderAttachments(container, attachments, hasBodyAbove) {
    const list = document.createElement("div")
    list.className = `${hasBodyAbove ? "mt-2.5 border-t border-white/10 pt-2.5" : "mt-1"} flex flex-col gap-2`

    attachments.forEach((att) => {
      if (!att || !this.isSafeAttachmentUrl(att.download_url)) return

      const ext = this.extensionLabel(att.filename, att.content_type)
      const size = this.formatBytes(att.byte_size)
      const downloadUrl = att.download_url
      const previewUrl = att.is_image ? `${downloadUrl}?inline=1` : null

      if (att.is_image && previewUrl) {
        const card = document.createElement("div")
        card.className = "overflow-hidden rounded-xl border border-white/15 bg-[#0b0d10]"

        const btn = document.createElement("button")
        btn.type = "button"
        btn.className = "group relative block cursor-zoom-in overflow-hidden bg-[#07080a] focus:outline-none focus:ring-2 focus:ring-cyan-400/50"
        btn.dataset.action = "click->inbox#openLightbox"
        btn.dataset.lightboxSrc = previewUrl
        btn.dataset.lightboxDownload = downloadUrl
        btn.dataset.lightboxLabel = `${ext} Image · ${size}`

        const img = document.createElement("img")
        img.src = previewUrl
        img.alt = `Image attachment (${ext}, ${size})`
        img.loading = "lazy"
        img.className = "block max-h-60 w-auto max-w-[280px] object-cover transition duration-200 group-hover:scale-[1.02] sm:max-w-[340px]"
        btn.appendChild(img)

        const meta = document.createElement("div")
        meta.className = "flex items-center justify-between gap-3 border-t border-white/10 px-2.5 py-1.5 font-mono text-[10px] text-zinc-400"

        const metaText = document.createElement("span")
        metaText.className = "truncate"
        metaText.textContent = `${ext} · ${size}`

        const dl = document.createElement("a")
        dl.href = downloadUrl
        dl.className = "inline-flex shrink-0 items-center gap-1 font-medium text-cyan-300 transition hover:text-cyan-200 hover:underline"
        dl.textContent = "Download"

        meta.appendChild(metaText)
        meta.appendChild(dl)
        card.appendChild(btn)
        card.appendChild(meta)
        list.appendChild(card)
      } else {
        const link = document.createElement("a")
        link.href = downloadUrl
        link.className = "group flex items-center gap-3 rounded-xl border border-white/12 bg-[#0b0d10]/85 px-3 py-2.5 text-xs transition hover:border-cyan-400/40 hover:bg-[#11141a]"

        const badge = document.createElement("span")
        badge.className = "flex h-9 w-9 shrink-0 items-center justify-center rounded-lg border border-white/10 bg-[#171b23] font-mono text-[10px] font-semibold uppercase text-cyan-300"
        badge.textContent = ext.slice(0, 4)

        const info = document.createElement("div")
        info.className = "min-w-0 flex-1"

        const fname = document.createElement("div")
        fname.className = "truncate font-mono text-[11px] font-medium text-zinc-200 group-hover:text-white"
        fname.textContent = att.filename || "attachment"

        const sub = document.createElement("div")
        sub.className = "font-mono text-[10px] text-zinc-500"
        sub.textContent = `${ext} · ${size}`

        info.appendChild(fname)
        info.appendChild(sub)

        const cta = document.createElement("span")
        cta.className = "shrink-0 rounded-md border border-white/10 bg-[#171b23] px-2 py-1 font-mono text-[10px] text-zinc-300 transition group-hover:border-cyan-400/35 group-hover:text-cyan-200"
        cta.textContent = "Download"

        link.appendChild(badge)
        link.appendChild(info)
        link.appendChild(cta)
        list.appendChild(link)
      }
    })

    if (list.childNodes.length > 0) {
      container.appendChild(list)
    }
  }

  ensureUnreadDivider(count) {
    if (!this.hasMessagesTarget) return
    const existing = document.getElementById("unread_messages_divider")
    if (existing) {
      const label = existing.querySelector("[data-divider-count]")
      if (label) label.textContent = `New messages (${count})`
      return
    }

    const divider = document.createElement("div")
    divider.id = "unread_messages_divider"
    divider.setAttribute("data-inbox-target", "unreadDivider")
    divider.setAttribute("role", "separator")
    divider.setAttribute("aria-label", "New unread messages")
    divider.className = "flex items-center gap-3 py-1 transition-opacity duration-500"

    const left = document.createElement("span")
    left.className = "h-px flex-1 bg-gradient-to-r from-transparent to-cyan-400/50"
    left.setAttribute("aria-hidden", "true")

    const chip = document.createElement("span")
    chip.className = "inline-flex shrink-0 items-center gap-1.5 rounded-full border border-cyan-400/40 bg-cyan-500/15 px-3 py-0.5 font-mono text-[10px] font-semibold uppercase tracking-wider text-cyan-200"

    const dot = document.createElement("span")
    dot.className = "h-1.5 w-1.5 rounded-full bg-cyan-400"
    dot.setAttribute("aria-hidden", "true")

    const txt = document.createElement("span")
    txt.setAttribute("data-divider-count", "")
    txt.textContent = `New messages (${count})`

    const markBtn = document.createElement("button")
    markBtn.type = "button"
    markBtn.dataset.action = "click->inbox#markReadNow"
    markBtn.className = "ml-1 cursor-pointer rounded border border-cyan-400/35 bg-cyan-500/20 px-1.5 py-px text-[9px] font-semibold uppercase text-cyan-100 transition hover:bg-cyan-400/30"
    markBtn.textContent = "Mark read"

    chip.appendChild(dot)
    chip.appendChild(txt)
    chip.appendChild(markBtn)

    const right = document.createElement("span")
    right.className = "h-px flex-1 bg-gradient-to-l from-transparent to-cyan-400/50"
    right.setAttribute("aria-hidden", "true")

    divider.appendChild(left)
    divider.appendChild(chip)
    divider.appendChild(right)
    this.messagesTarget.appendChild(divider)
  }

  updateUnreadIndicators(count) {
    if (!this.hasUnreadBadgeTarget) return
    const show = count > 0
    this.unreadBadgeTarget.classList.toggle("hidden", !show)
    this.unreadBadgeTarget.classList.toggle("inline-flex", show)
    if (this.hasUnreadBadgeLabelTarget) {
      this.unreadBadgeLabelTarget.textContent = `${count} unread`
    }
  }

  openLightbox(event) {
    const btn = event.currentTarget
    const src = btn.dataset.lightboxSrc
    const download = btn.dataset.lightboxDownload
    const label = btn.dataset.lightboxLabel || "Attachment preview"
    if (!this.hasLightboxTarget || !this.isSafeAttachmentUrl(src)) return

    if (this.hasLightboxImageTarget) this.lightboxImageTarget.src = src
    if (this.hasLightboxDownloadTarget && this.isSafeAttachmentUrl(download)) {
      this.lightboxDownloadTarget.href = download
    }
    if (this.hasLightboxLabelTarget) this.lightboxLabelTarget.textContent = label
    this.lightboxTarget.classList.remove("hidden")
    this.lightboxTarget.classList.add("flex")
  }

  closeLightbox() {
    if (!this.hasLightboxTarget) return
    this.lightboxTarget.classList.add("hidden")
    this.lightboxTarget.classList.remove("flex")
    if (this.hasLightboxImageTarget) this.lightboxImageTarget.src = ""
  }

  closeLightboxOnBackdrop(event) {
    if (event.target === this.lightboxTarget) {
      this.closeLightbox()
    }
  }

  isSafeAttachmentUrl(url) {
    return typeof url === "string" && /^\/(api\/v1\/attachments\/\d+(\?inline=1)?|rails\/active_storage\/.+)$/.test(url)
  }

  extensionLabel(filename, contentType) {
    const match = (filename || "").match(/\.([a-zA-Z0-9]+)$/)
    if (match) return match[1].toUpperCase()
    if (contentType && contentType.includes("/")) return contentType.split("/")[1].toUpperCase()
    return "FILE"
  }

  formatBytes(bytes) {
    const num = Number(bytes) || 0
    if (num < 1024) return `${num} B`
    if (num < 1024 * 1024) return `${Math.round(num / 1024)} KB`
    return `${(num / (1024 * 1024)).toFixed(1)} MB`
  }

  formatTimestamp(isoString) {
    if (!isoString) return ""
    const date = new Date(isoString)
    if (Number.isNaN(date.getTime())) return isoString.slice(0, 16).replace("T", " ")
    const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    const hh = String(date.getHours()).padStart(2, "0")
    const mm = String(date.getMinutes()).padStart(2, "0")
    return `${months[date.getMonth()]} ${String(date.getDate()).padStart(2, "0")}, ${hh}:${mm}`
  }

  renderSafeFormattedText(container, text, linkClass) {
    const tokenRegex = /(\*\*[^*\n]+\*\*|https:\/\/[^\s<>"']+|\/help\/[a-zA-Z0-9\-_\/]+)/g
    let lastIndex = 0
    let match

    while ((match = tokenRegex.exec(text)) !== null) {
      if (match.index > lastIndex) {
        container.appendChild(document.createTextNode(text.slice(lastIndex, match.index)))
      }

      const token = match[1]
      if (token.startsWith("**") && token.endsWith("**") && token.length > 4) {
        const strong = document.createElement("strong")
        strong.className = "font-semibold text-white"
        strong.textContent = token.slice(2, -2)
        container.appendChild(strong)
      } else {
        const cleanHref = token.replace(/[.,;:!?)]+$/, "")
        const trailing = token.slice(cleanHref.length)
        const isSafe = /^\/help\/[a-zA-Z0-9\-_/]+$/.test(cleanHref) || /^https:\/\/[^\s<>"']+$/.test(cleanHref)
        if (isSafe) {
          const link = document.createElement("a")
          link.href = cleanHref
          link.target = "_blank"
          link.rel = "noopener noreferrer nofollow"
          link.className = linkClass
          link.textContent = cleanHref.startsWith("/help/") ? "Open Help Article →" : cleanHref
          container.appendChild(link)
        } else {
          container.appendChild(document.createTextNode(cleanHref))
        }
        if (trailing) {
          container.appendChild(document.createTextNode(trailing))
        }
      }

      lastIndex = tokenRegex.lastIndex
    }

    if (lastIndex < text.length) {
      container.appendChild(document.createTextNode(text.slice(lastIndex)))
    }
  }

  handleTyping() {
    this.sendTypingState(true)
    if (this.typingDebounceTimer) clearTimeout(this.typingDebounceTimer)
    this.typingDebounceTimer = setTimeout(() => {
      this.sendTypingState(false)
    }, 2000)
  }

  sendTypingState(typing) {
    if (!this.socket || this.socket.readyState !== 1 || !this.cableIdentifier) return
    this.socket.send(JSON.stringify({
      command: "message",
      identifier: this.cableIdentifier,
      data: JSON.stringify({ action: "typing", typing: typing })
    }))
  }

  showTyping(label) {
    if (!this.hasTypingIndicatorTarget) return
    if (this.hasTypingLabelTarget) {
      this.typingLabelTarget.textContent = label
    }
    this.typingIndicatorTarget.classList.remove("hidden")
    this.typingIndicatorTarget.classList.add("flex")

    if (this.typingHideTimer) clearTimeout(this.typingHideTimer)
    this.typingHideTimer = setTimeout(() => this.hideTyping(), 25000)
  }

  hideTyping() {
    if (this.typingHideTimer) {
      clearTimeout(this.typingHideTimer)
      this.typingHideTimer = null
    }
    if (this.hasTypingIndicatorTarget) {
      this.typingIndicatorTarget.classList.add("hidden")
      this.typingIndicatorTarget.classList.remove("flex")
    }
  }
}
