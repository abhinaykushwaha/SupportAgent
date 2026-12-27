import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["replyBody", "searchInput", "messages", "typingIndicator", "typingLabel", "messageCount"]
  static values = { conversationId: Number, lastMessageId: Number, contactName: String }

  connect() {
    this.keydownHandler = (event) => {
      if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === "k") {
        if (this.hasSearchInputTarget) {
          event.preventDefault()
          this.searchInputTarget.focus()
          this.searchInputTarget.select()
        }
      }
    }
    window.addEventListener("keydown", this.keydownHandler)

    if (this.hasMessagesTarget) {
      this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
      this.messagesObserver = new MutationObserver((mutations) => {
        const addedMessage = mutations.some((m) =>
          Array.from(m.addedNodes).some((node) => node.nodeType === 1 && node.hasAttribute("data-message-id"))
        )
        if (addedMessage) {
          this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
        }
      })
      this.messagesObserver.observe(this.messagesTarget, { childList: true })
    }

    if (this.hasConversationIdValue && this.conversationIdValue > 0) {
      this.connectCable()
    }
  }

  disconnect() {
    window.removeEventListener("keydown", this.keydownHandler)
    if (this.messagesObserver) this.messagesObserver.disconnect()
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer)
    if (this.typingHideTimer) clearTimeout(this.typingHideTimer)
    if (this.typingDebounceTimer) clearTimeout(this.typingDebounceTimer)
    if (this.socket) this.socket.close()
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
        return
      }

      const msg = payload.message
      if (!msg) return

      if (msg.type === "message" && msg.message) {
        this.appendMessage(msg.message)
      } else if (msg.type === "catch_up" && Array.isArray(msg.messages)) {
        msg.messages.forEach((m) => this.appendMessage(m))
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
      this.reconnectTimer = setTimeout(() => this.connectCable(), 4000)
    })
  }

  appendMessage(msg) {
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
    const timeLabel = msg.created_at ? msg.created_at.slice(11, 16) : ""

    if (senderType === "system") {
      const wrap = document.createElement("div")
      wrap.id = `message_${msg.id}`
      wrap.setAttribute("data-message-id", String(msg.id))
      wrap.className = "flex items-center gap-3 py-1.5"

      const leftLine = document.createElement("span")
      leftLine.className = "h-px flex-1 bg-white/[0.08]"
      leftLine.setAttribute("aria-hidden", "true")

      const pill = document.createElement("div")
      pill.className = "flex max-w-2xl items-center gap-2 rounded-xl border border-white/10 bg-[#11141a]/90 px-3.5 py-2 text-xs leading-snug text-zinc-300"

      const text = document.createElement("span")
      text.className = "min-w-0 break-words"
      text.textContent = msg.body || ""
      pill.appendChild(text)

      if (timeLabel) {
        const time = document.createElement("span")
        time.className = "shrink-0 whitespace-nowrap font-mono text-[10px] text-zinc-500"
        time.textContent = `· ${timeLabel}`
        pill.appendChild(time)
      }

      const rightLine = document.createElement("span")
      rightLine.className = "h-px flex-1 bg-white/[0.08]"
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
    const contactName = this.hasContactNameValue && this.contactNameValue ? this.contactNameValue : "Customer"

    const row = document.createElement("div")
    row.id = `message_${msg.id}`
    row.setAttribute("data-message-id", String(msg.id))
    row.className = `flex ${isContact ? "justify-start" : "justify-end"}`

    const inner = document.createElement("div")
    inner.className = `flex max-w-[88%] items-start gap-2.5 sm:max-w-[80%] ${isContact ? "" : "flex-row-reverse"}`

    const avatar = document.createElement("span")
    avatar.setAttribute("aria-hidden", "true")
    const avatarPalette = isContact
      ? "border-white/15 bg-zinc-800 text-zinc-200"
      : isBot
        ? "border-cyan-500/35 bg-cyan-500/15 text-cyan-300"
        : "border-blue-500/35 bg-blue-500/15 text-blue-300"
    avatar.className = `mt-0.5 flex h-8 w-8 shrink-0 items-center justify-center rounded-full border font-mono text-[11px] font-semibold ${avatarPalette}`
    avatar.textContent = isContact
      ? contactName.split(/\s+/).slice(0, 2).map((p) => p[0] || "").join("").toUpperCase() || "U"
      : isBot
        ? "AI"
        : "AG"

    const article = document.createElement("article")
    const bubblePalette = isContact
      ? "border-white/10 bg-[#11141a] text-zinc-100 rounded-tl-sm"
      : isBot
        ? "border-cyan-500/25 bg-cyan-500/[0.07] text-cyan-50 rounded-tr-sm"
        : "border-blue-500/30 bg-blue-500/[0.11] text-blue-50 rounded-tr-sm"
    article.className = `min-w-0 rounded-2xl border px-4 py-3 ${bubblePalette}`

    const header = document.createElement("div")
    header.className = "mb-1.5 flex flex-wrap items-center justify-between gap-4 font-mono text-[11px]"

    const sender = document.createElement("strong")
    const roleColor = isContact ? "text-zinc-300" : isBot ? "text-cyan-300" : "text-blue-300"
    sender.className = `font-medium ${roleColor}`
    sender.textContent = isContact
      ? `${contactName} · Customer`
      : isBot
        ? "AI Assistant · Bot"
        : "Support Agent"

    const time = document.createElement("span")
    time.className = "whitespace-nowrap text-zinc-500"
    time.textContent = msg.created_at ? msg.created_at.slice(0, 16).replace("T", " ") : ""

    header.appendChild(sender)
    header.appendChild(time)

    const body = document.createElement("div")
    body.className = "whitespace-pre-wrap break-words text-sm leading-relaxed"
    const linkClass = isBot
      ? "font-medium text-cyan-300 underline decoration-cyan-400/50 underline-offset-2 transition hover:text-cyan-200"
      : "font-medium text-blue-300 underline decoration-blue-400/50 underline-offset-2 transition hover:text-blue-200"
    this.renderSafeFormattedText(body, msg.body || "", linkClass)

    article.appendChild(header)
    article.appendChild(body)
    inner.appendChild(avatar)
    inner.appendChild(article)
    row.appendChild(inner)
    this.messagesTarget.appendChild(row)
    this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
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
