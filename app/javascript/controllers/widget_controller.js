import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "messages", "input", "status",
    "historyPanel", "historyList", "historyBtn", "historyBtnLabel", "historyUnreadDot",
    "composer", "closedBanner",
    "typingIndicator", "typingLabel",
    "messagesPanel", "articlesPanel", "searchPanel",
    "tabMessages", "tabArticles", "tabSearch",
    "articlesList", "searchInput", "searchResults",
    "welcomeCard", "actionsMenu", "expandLabel",
    "lightbox", "lightboxImage", "lightboxLabel", "lightboxDownload"
  ]
  static values = { appSlug: String, accent: String, colors: Object, webview: Boolean }

  connect() {
    this.widgetToken = null
    this.conversationId = null
    this.conversationStatus = null
    this.lastMessageId = 0
    this.userIsTyping = false
    this.expanded = false
    this.articlesLoaded = false
    this.widgetOpen = true
    this.activeTab = "messages"
    this.unreadCount = 0
    this.pendingReadAck = false
    this.totalUnreadOtherChats = 0

    const hexPattern = /^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/
    const cssVarMap = {
      primary_color: "--widget-accent",
      primary_text_color: "--widget-accent-text",
      surface_color: "--widget-surface",
      background_color: "--widget-bg",
      border_color: "--widget-border",
      text_color: "--widget-ink",
      muted_text_color: "--widget-muted"
    }

    let accentTextColor = "#ffffff"
    if (this.hasColorsValue && this.colorsValue && typeof this.colorsValue === "object") {
      Object.entries(cssVarMap).forEach(([key, cssVar]) => {
        const val = this.colorsValue[key]
        if (typeof val === "string" && hexPattern.test(val)) {
          this.element.style.setProperty(cssVar, val)
          if (key === "primary_text_color") accentTextColor = val
        }
      })
    }

    if (this.hasAccentValue && hexPattern.test(this.accentValue)) {
      this.element.style.setProperty("--widget-accent", this.accentValue)
      if (window.parent && window.parent !== window) {
        window.parent.postMessage({ type: "support:theme", color: this.accentValue, textColor: accentTextColor }, "*")
      }
    }

    this.keydownHandler = (event) => {
      if (event.key === "Escape") {
        this.closeLightbox()
      }
      if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === "k") {
        event.preventDefault()
        this.showSearchTab()
      }
    }
    window.addEventListener("keydown", this.keydownHandler)

    this.messageHandler = (event) => {
      if (!event.data) return
      if (event.data.type === "support:auth" && event.data.token) {
        this.authenticate(event.data.token)
      } else if (event.data.type === "support:visibility") {
        this.widgetOpen = Boolean(event.data.open)
        if (this.isActivelyViewing() && this.pendingReadAck) {
          this.scheduleMarkRead(2500)
        }
      }
    }
    window.addEventListener("message", this.messageHandler)

    this.visibilityHandler = () => {
      if (this.isActivelyViewing() && this.pendingReadAck) {
        this.scheduleMarkRead(2500)
      }
    }
    window.addEventListener("focus", this.visibilityHandler)
    document.addEventListener("visibilitychange", this.visibilityHandler)

    if (window.location.hash.startsWith("#token=")) {
      const jwt = decodeURIComponent(window.location.hash.slice(7))
      if (jwt) this.authenticate(jwt)
    }
  }

  disconnect() {
    if (this.keydownHandler) window.removeEventListener("keydown", this.keydownHandler)
    if (this.messageHandler) window.removeEventListener("message", this.messageHandler)
    if (this.visibilityHandler) {
      window.removeEventListener("focus", this.visibilityHandler)
      document.removeEventListener("visibilitychange", this.visibilityHandler)
    }
    if (this.searchTimer) clearTimeout(this.searchTimer)
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer)
    if (this.heartbeatTimer) clearInterval(this.heartbeatTimer)
    if (this.markReadTimer) clearTimeout(this.markReadTimer)
    if (this.dividerFadeTimer) clearTimeout(this.dividerFadeTimer)
    if (this.typingHideTimer) clearTimeout(this.typingHideTimer)
    if (this.typingDebounceTimer) clearTimeout(this.typingDebounceTimer)
    if (this.socket) this.socket.close()
  }

  isActivelyViewing() {
    const historyVisible = this.hasHistoryPanelTarget && !this.historyPanelTarget.classList.contains("hidden")
    return this.widgetOpen &&
           this.activeTab === "messages" &&
           !historyVisible &&
           document.visibilityState === "visible"
  }

  setHistoryBtnText(label) {
    if (this.hasHistoryBtnLabelTarget) {
      this.historyBtnLabelTarget.textContent = label
    } else if (this.hasHistoryBtnTarget) {
      this.historyBtnTarget.textContent = label
    }
  }

  updateUnreadBadge(total) {
    const safeTotal = Math.max(0, Number(total) || 0)
    if (this.hasHistoryUnreadDotTarget) {
      this.historyUnreadDotTarget.classList.toggle("hidden", safeTotal === 0)
      this.historyUnreadDotTarget.classList.toggle("inline-flex", safeTotal > 0)
      this.historyUnreadDotTarget.textContent = safeTotal > 9 ? "9+" : String(safeTotal)
    }
    if (window.parent && window.parent !== window) {
      window.parent.postMessage({ type: "support:unread", count: safeTotal }, "*")
    }
  }

  showMessagesTab() {
    this.setActiveTab("messages")
    if (this.hasMessagesPanelTarget) this.messagesPanelTarget.classList.remove("hidden")
    if (this.hasArticlesPanelTarget) this.articlesPanelTarget.classList.add("hidden")
    if (this.hasSearchPanelTarget) this.searchPanelTarget.classList.add("hidden")
  }

  showArticlesTab() {
    this.setActiveTab("articles")
    if (this.hasMessagesPanelTarget) this.messagesPanelTarget.classList.add("hidden")
    if (this.hasArticlesPanelTarget) this.articlesPanelTarget.classList.remove("hidden")
    if (this.hasSearchPanelTarget) this.searchPanelTarget.classList.add("hidden")
    if (!this.articlesLoaded) this.loadArticles()
  }

  showSearchTab() {
    this.setActiveTab("search")
    if (this.hasMessagesPanelTarget) this.messagesPanelTarget.classList.add("hidden")
    if (this.hasArticlesPanelTarget) this.articlesPanelTarget.classList.add("hidden")
    if (this.hasSearchPanelTarget) this.searchPanelTarget.classList.remove("hidden")
    if (this.hasSearchInputTarget) requestAnimationFrame(() => this.searchInputTarget.focus())
  }

  setActiveTab(activeName) {
    this.activeTab = activeName
    const map = [
      [ "messages", this.hasTabMessagesTarget ? this.tabMessagesTarget : null ],
      [ "articles", this.hasTabArticlesTarget ? this.tabArticlesTarget : null ],
      [ "search", this.hasTabSearchTarget ? this.tabSearchTarget : null ]
    ]
    map.forEach(([ name, el ]) => {
      if (!el) return
      const isActive = name === activeName
      el.classList.toggle("widget-tab-active", isActive)
      el.classList.toggle("widget-tab-inactive", !isActive)
      el.classList.remove("text-[#525866]", "hover:text-[#111318]", "text-white", "widget-accent-bg", "shadow-xs", "font-medium", "font-semibold")
    })
    if (activeName === "messages" && this.isActivelyViewing() && this.pendingReadAck) {
      this.scheduleMarkRead(2500)
    }
  }

  closeActionsMenu() {
    if (this.hasActionsMenuTarget) this.actionsMenuTarget.open = false
  }

  toggleExpand() {
    this.expanded = !this.expanded
    if (this.hasExpandLabelTarget) {
      this.expandLabelTarget.textContent = this.expanded ? "Collapse view" : "Expand view"
    }
    if (window.parent && window.parent !== window) {
      window.parent.postMessage({ type: "support:resize", expanded: this.expanded }, "*")
    }
  }

  sendPrompt(event) {
    const prompt = event.currentTarget.dataset.prompt
    if (!prompt) return
    this.showMessagesTab()
    this.inputTarget.value = prompt
    this.sendMessage(new Event("submit"))
  }

  async loadArticles() {
    try {
      const res = await fetch(`/api/v1/articles?app=${encodeURIComponent(this.appSlugValue)}`)
      if (!res.ok) return
      const data = await res.json()
      this.articlesLoaded = true
      this.renderArticlesList(this.articlesListTarget, data.articles || [], "No published articles yet.")
    } catch (_err) {
      // Keep server-rendered fallback articles on transient failure
    }
  }

  handleSearchInput() {
    if (this.searchTimer) clearTimeout(this.searchTimer)
    const query = this.searchInputTarget.value.trim()
    this.searchTimer = setTimeout(() => this.performSearch(query), 240)
  }

  runSuggestedSearch(event) {
    const query = event.currentTarget.dataset.query
    if (!query || !this.hasSearchInputTarget) return
    this.searchInputTarget.value = query
    this.performSearch(query)
  }

  async performSearch(query) {
    if (!this.hasSearchResultsTarget || !query) return
    try {
      const url = `/api/v1/articles?app=${encodeURIComponent(this.appSlugValue)}&q=${encodeURIComponent(query)}`
      const res = await fetch(url)
      if (!res.ok) return
      const data = await res.json()
      this.renderArticlesList(this.searchResultsTarget, data.articles || [], `No articles matched "${query}".`)
    } catch (_err) {
      this.searchResultsTarget.replaceChildren()
    }
  }

  renderArticlesList(container, items, emptyMessage) {
    if (!container) return
    container.replaceChildren()

    if (items.length === 0) {
      const empty = document.createElement("p")
      empty.className = "widget-surface widget-border widget-muted rounded-xl border border-dashed p-6 text-center text-xs"
      empty.textContent = emptyMessage
      container.appendChild(empty)
      return
    }

    items.forEach((article) => {
      const link = document.createElement("a")
      link.href = article.url && (article.url.startsWith("/help/") || article.url.startsWith("https://")) ? article.url : "#"
      link.target = "_blank"
      link.rel = "noopener noreferrer"
      link.className = "widget-surface widget-border block rounded-xl border p-3.5 shadow-2xs transition hover:shadow-xs"

      const title = document.createElement("div")
      title.className = "widget-ink text-xs font-semibold"
      title.textContent = article.title || "Untitled"

      const excerpt = document.createElement("p")
      excerpt.className = "widget-muted mt-1 line-clamp-2 text-[11px] leading-relaxed"
      excerpt.textContent = article.excerpt || ""

      link.appendChild(title)
      if (article.excerpt) link.appendChild(excerpt)
      container.appendChild(link)
    })
  }

  async authenticate(jwt) {
    try {
      const res = await fetch("/api/v1/widget_sessions", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ app_slug: this.appSlugValue, token: jwt })
      })
      if (!res.ok) {
        this.setStatus("Authentication failed. Please refresh the app.")
        return
      }
      const data = await res.json()
      this.widgetToken = data.widget_token
      this.setStatus("Connected")
      await this.loadMessages()
      this.connectCable()
    } catch (_e) {
      this.setStatus("Connection error. Retrying...")
    }
  }

  async toggleHistory() {
    this.showMessagesTab()
    if (!this.widgetToken) return
    const isHidden = this.historyPanelTarget.classList.contains("hidden")
    if (isHidden) {
      this.historyPanelTarget.classList.remove("hidden")
      this.messagesTarget.classList.add("hidden")
      this.composerTarget.classList.add("hidden")
      this.closedBannerTarget.classList.add("hidden")
      if (this.hasWelcomeCardTarget) this.welcomeCardTarget.classList.add("hidden")
      this.setHistoryBtnText("Back")
      await this.loadConversations()
    } else {
      this.showChatView()
    }
  }

  showChatView() {
    this.historyPanelTarget.classList.add("hidden")
    this.messagesTarget.classList.remove("hidden")
    this.setHistoryBtnText("Chats")
    this.updateComposerState()
    if (this.isActivelyViewing() && this.pendingReadAck) {
      this.scheduleMarkRead(2500)
    }
  }

  async loadConversations() {
    const res = await fetch("/api/v1/conversations", {
      headers: { "Authorization": `Bearer ${this.widgetToken}` }
    })
    if (!res.ok) return

    const data = await res.json()
    const list = data.conversations || []
    this.totalUnreadOtherChats = list.reduce((sum, c) => sum + (c.id !== this.conversationId ? (Number(c.unread_count) || 0) : 0), 0)
    this.updateUnreadBadge(this.totalUnreadOtherChats + this.unreadCount)
    this.historyListTarget.replaceChildren()

    if (list.length === 0) {
      const empty = document.createElement("p")
      empty.className = "widget-muted py-6 text-center text-xs"
      empty.textContent = "No conversations yet. Start a new chat!"
      this.historyListTarget.appendChild(empty)
      return
    }

    list.forEach((conv) => {
      const unread = Number(conv.unread_count) || 0
      const isUnread = unread > 0

      const btn = document.createElement("button")
      btn.type = "button"
      btn.className = isUnread
        ? "widget-unread-card w-full cursor-pointer rounded-xl border p-3.5 text-left shadow-xs transition hover:opacity-95"
        : "widget-surface widget-border w-full cursor-pointer rounded-xl border p-3.5 text-left shadow-2xs transition hover:shadow-sm"
      btn.addEventListener("click", () => this.selectConversation(conv.id))

      const top = document.createElement("div")
      top.className = "flex items-center justify-between gap-2"

      const leftMeta = document.createElement("div")
      leftMeta.className = "flex items-center gap-1.5"

      const idSpan = document.createElement("span")
      idSpan.className = isUnread ? "widget-ink font-mono text-[11px] font-bold" : "widget-muted font-mono text-[11px] font-semibold"
      idSpan.textContent = conv.chat_number || `#${conv.id}`
      leftMeta.appendChild(idSpan)

      if (isUnread) {
        const unreadPill = document.createElement("span")
        unreadPill.className = "widget-unread-pill rounded-full px-1.5 py-0.5 font-mono text-[9px] font-semibold"
        unreadPill.textContent = `${unread} new`
        leftMeta.appendChild(unreadPill)
      }

      const badge = document.createElement("span")
      badge.className = conv.resolved
        ? "rounded-full bg-emerald-100 px-2 py-0.5 font-mono text-[10px] font-medium text-emerald-800"
        : "rounded-full bg-blue-100 px-2 py-0.5 font-mono text-[10px] font-medium text-blue-800"
      badge.textContent = conv.resolved ? "closed" : conv.status

      top.appendChild(leftMeta)
      top.appendChild(badge)

      const subj = document.createElement("div")
      subj.className = isUnread ? "widget-ink mt-1 truncate text-xs font-semibold" : "widget-ink mt-1 truncate text-xs font-medium"
      subj.textContent = conv.subject

      btn.appendChild(top)
      btn.appendChild(subj)
      this.historyListTarget.appendChild(btn)
    })
  }

  async selectConversation(id) {
    if (this.socket) {
      this.socket.close()
      this.socket = null
    }
    this.hideTyping()
    this.conversationId = id
    this.lastMessageId = 0
    this.unreadCount = 0
    this.pendingReadAck = false
    this.messagesTarget.replaceChildren()
    this.showChatView()
    await this.loadMessages()
    this.connectCable()
  }

  async startNewChat() {
    if (!this.widgetToken) return
    const res = await fetch("/api/v1/conversations", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Authorization": `Bearer ${this.widgetToken}`
      },
      body: JSON.stringify({})
    })
    if (!res.ok) return

    const data = await res.json()
    await this.selectConversation(data.conversation.id)
    this.setStatus(`New chat ${data.conversation.chat_number || `#${data.conversation.id}`} started`)
  }

  connectCable() {
    if (!this.widgetToken || !this.conversationId) return
    if (this.socket && this.socket.readyState <= 1) return

    const protocol = window.location.protocol === "https:" ? "wss:" : "ws:"
    const url = `${protocol}//${window.location.host}/cable?token=${encodeURIComponent(this.widgetToken)}`
    this.socket = new WebSocket(url)

    const identifier = JSON.stringify({
      channel: "ConversationChannel",
      conversation_id: this.conversationId
    })
    this.cableIdentifier = identifier

    this.socket.addEventListener("open", () => {
      this.socket.send(JSON.stringify({ command: "subscribe", identifier }))
    })

    this.socket.addEventListener("message", (event) => {
      const payload = JSON.parse(event.data)
      if (payload.type === "confirm_subscription") {
        this.socket.send(JSON.stringify({
          command: "message",
          identifier,
          data: JSON.stringify({ action: "catch_up", after_id: this.lastMessageId })
        }))
        this.startHeartbeat()
        if (this.pendingReadAck && this.isActivelyViewing()) {
          this.scheduleMarkRead(2500)
        }
        return
      }

      const msg = payload.message
      if (!msg) return
      if (msg.type === "read_receipt" && msg.reader_type === "contact") {
        this.clearUnreadHighlights()
      } else if (msg.type === "message" && msg.message) {
        this.appendMessage(msg.message, true)
      } else if (msg.type === "catch_up" && Array.isArray(msg.messages)) {
        msg.messages.forEach((m) => this.appendMessage(m, false))
      } else if (msg.type === "typing" && msg.sender_type !== "contact") {
        if (msg.typing && !this.userIsTyping) {
          const label = msg.sender_type === "bot" ? "Thinking..." : "Agent is typing..."
          this.showTyping(label)
        } else if (!msg.typing) {
          this.hideTyping()
        }
      }
    })

    this.socket.addEventListener("close", () => {
      this.stopHeartbeat()
      if (!this.widgetToken) return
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

  async loadMessages() {
    if (!this.widgetToken) return
    const params = new URLSearchParams()
    if (this.conversationId) params.set("conversation_id", this.conversationId)
    if (this.lastMessageId > 0) params.set("after_id", this.lastMessageId)

    const query = params.toString()
    const url = query ? `/api/v1/messages?${query}` : "/api/v1/messages"

    const res = await fetch(url, {
      headers: { "Authorization": `Bearer ${this.widgetToken}` }
    })
    if (!res.ok) return

    const data = await res.json()
    this.conversationId = data.conversation_id
    this.conversationStatus = data.conversation_status
    this.updateComposerState()

    if (this.lastMessageId === 0) {
      this.unreadCount = 0
      this.pendingReadAck = false
      this.messagesTarget.replaceChildren()
    }
    const items = data.messages || []
    if (items.length === 0 && this.lastMessageId === 0) {
      if (this.hasWelcomeCardTarget) this.welcomeCardTarget.classList.remove("hidden")
      const welcome = document.createElement("div")
      welcome.className = "widget-surface widget-border widget-ink mr-auto max-w-[84%] rounded-2xl rounded-bl-sm border px-3.5 py-2.5 text-sm shadow-2xs"
      welcome.textContent = "How can we help you today?"
      this.messagesTarget.appendChild(welcome)
    } else if (items.length > 0 && this.hasWelcomeCardTarget) {
      this.welcomeCardTarget.classList.add("hidden")
    }
    items.forEach((msg) => this.appendMessage(msg))
  }

  updateComposerState() {
    const isClosed = this.conversationStatus === "resolved"
    if (isClosed) {
      this.composerTarget.classList.add("hidden")
      this.closedBannerTarget.classList.remove("hidden")
    } else {
      this.composerTarget.classList.remove("hidden")
      this.closedBannerTarget.classList.add("hidden")
    }
  }

  async sendMessage(event) {
    event.preventDefault()
    const body = this.inputTarget.value.trim()
    if (!body || !this.widgetToken) return

    this.inputTarget.value = ""
    this.resizeComposer()
    this.userIsTyping = false
    const clientMessageId = crypto.randomUUID ? crypto.randomUUID() : String(Date.now())

    const res = await fetch("/api/v1/messages", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Authorization": `Bearer ${this.widgetToken}`
      },
      body: JSON.stringify({
        conversation_id: this.conversationId,
        body: body,
        client_message_id: clientMessageId
      })
    })

    if (res.ok) {
      const data = await res.json()
      this.conversationId = data.conversation_id
      if (data.conversation_status) {
        this.conversationStatus = data.conversation_status
      }
      this.appendMessage(data.message)
      this.sendTypingState(false)
      this.connectCable()
      if (!this.conversationStatus || this.conversationStatus === "bot") {
        this.showTyping("Thinking...")
      }
    } else {
      const err = await res.json().catch(() => ({}))
      this.setStatus(err.error || "Failed to send message.")
    }
  }

  async uploadFile(event) {
    const file = event.target.files[0]
    if (!file || !this.widgetToken) return

    const formData = new FormData()
    formData.append("file", file)
    if (this.conversationId) formData.append("conversation_id", this.conversationId)
    formData.append("client_message_id", crypto.randomUUID ? crypto.randomUUID() : String(Date.now()))

    this.setStatus("Uploading...")
    const res = await fetch("/api/v1/attachments", {
      method: "POST",
      headers: { "Authorization": `Bearer ${this.widgetToken}` },
      body: formData
    })

    event.target.value = ""
    if (res.ok) {
      const data = await res.json().catch(() => ({}))
      this.setStatus("Uploaded")
      if (data.conversation_id) this.conversationId = data.conversation_id
      if (data.conversation_status) this.conversationStatus = data.conversation_status
      if (data.message) {
        this.appendMessage(data.message, false)
        this.connectCable()
      } else {
        await this.loadMessages()
        this.connectCable()
      }
    } else {
      const err = await res.json().catch(() => ({}))
      this.setStatus(err.error || "Upload failed")
    }
  }

  requestHuman() {
    this.inputTarget.value = "I would like to talk to a human agent."
    this.sendMessage(new Event("submit"))
  }

  reportUrgent() {
    this.inputTarget.value = "URGENT: I need immediate help with an urgent issue."
    this.sendMessage(new Event("submit"))
  }

  close() {
    if (window.parent && window.parent !== window) {
      window.parent.postMessage({ type: "support:close" }, "*")
    }
  }

  appendMessage(msg, animate = false) {
    if (!msg) return
    if (this.messagesTarget.querySelector(`[data-message-id="${msg.id}"]`)) return
    if (msg.id <= this.lastMessageId) return
    this.lastMessageId = msg.id

    if (msg.sender_type !== "contact") {
      this.hideTyping()
    }
    if (this.hasWelcomeCardTarget) {
      this.welcomeCardTarget.classList.add("hidden")
    }

    const isContact = msg.sender_type === "contact"
    const isUnread = (msg.sender_type === "agent" || msg.sender_type === "bot") && !msg.read_at
    const attachments = Array.isArray(msg.attachments) ? msg.attachments : []
    const hasAttachments = attachments.length > 0
    const fullText = msg.body || ""
    const showBodyText = !(hasAttachments && fullText.trim() === "[Attachment]")

    if (isUnread) {
      this.unreadCount = (this.unreadCount || 0) + 1
      this.pendingReadAck = true
      this.ensureUnreadDivider(this.unreadCount)
      this.updateUnreadBadge(this.totalUnreadOtherChats + this.unreadCount)
      if (this.isActivelyViewing()) {
        this.scheduleMarkRead(2500)
      }
    }

    const div = document.createElement("div")
    div.setAttribute("data-message-id", String(msg.id))
    div.setAttribute("data-widget-unread", String(isUnread))
    div.className = isContact
      ? "widget-accent-bg ml-auto max-w-[85%] whitespace-pre-wrap rounded-2xl rounded-br-sm px-3.5 py-2.5 text-sm leading-relaxed shadow-xs break-words transition-colors duration-300"
      : isUnread
        ? "widget-unread-bubble widget-ink mr-auto max-w-[85%] whitespace-pre-wrap rounded-2xl rounded-bl-sm border px-3.5 py-2.5 text-sm leading-relaxed shadow-xs break-words transition-colors duration-300"
        : "widget-surface widget-border widget-ink mr-auto max-w-[85%] whitespace-pre-wrap rounded-2xl rounded-bl-sm border px-3.5 py-2.5 text-sm leading-relaxed shadow-2xs break-words transition-colors duration-300"

    if (isUnread) {
      const tagRow = document.createElement("div")
      tagRow.setAttribute("data-widget-unread-pill", "")
      tagRow.className = "mb-1 flex items-center gap-1.5 font-mono text-[9px] font-semibold uppercase tracking-wider"
      const pill = document.createElement("span")
      pill.className = "widget-unread-pill rounded-full px-1.5 py-px"
      pill.textContent = "New"
      tagRow.appendChild(pill)
      div.appendChild(tagRow)
    }

    this.messagesTarget.appendChild(div)

    if (showBodyText) {
      const bodyEl = document.createElement("div")
      div.appendChild(bodyEl)

      if (animate && (msg.sender_type === "bot" || msg.sender_type === "agent") && fullText.length > 0) {
        let idx = 0
        const step = 2
        const timer = setInterval(() => {
          idx = Math.min(idx + step, fullText.length)
          bodyEl.textContent = fullText.slice(0, idx)
          this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
          if (idx >= fullText.length) {
            clearInterval(timer)
            bodyEl.replaceChildren()
            this.renderSafeTextWithHttpsLinks(bodyEl, fullText)
            if (hasAttachments) this.renderWidgetAttachments(div, attachments, isContact, true)
            this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
          }
        }, 14)
        return
      }
      this.renderSafeTextWithHttpsLinks(bodyEl, fullText)
    }

    if (hasAttachments) {
      this.renderWidgetAttachments(div, attachments, isContact, showBodyText)
    }

    this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
  }

  renderWidgetAttachments(container, attachments, isContact, hasBodyAbove) {
    const list = document.createElement("div")
    list.className = `${hasBodyAbove ? "mt-2 pt-2 border-t " + (isContact ? "border-white/20" : "widget-border") : ""} flex flex-col gap-2`

    attachments.forEach((att) => {
      if (!att || !this.isSafeAttachmentUrl(att.download_url)) return

      const ext = this.extensionLabel(att.filename, att.content_type)
      const size = this.formatBytes(att.byte_size)
      const downloadUrl = att.download_url
      const previewUrl = att.is_image && this.isSafeAttachmentUrl(att.preview_url) ? att.preview_url : null

      if (att.is_image && previewUrl) {
        const card = document.createElement("div")
        card.className = isContact
          ? "overflow-hidden rounded-xl border border-white/20 bg-black/20"
          : "widget-bg widget-border overflow-hidden rounded-xl border"

        const btn = document.createElement("button")
        btn.type = "button"
        btn.className = "block w-full cursor-zoom-in overflow-hidden focus:outline-none"
        btn.dataset.action = "click->widget#openLightbox"
        btn.dataset.lightboxSrc = previewUrl
        btn.dataset.lightboxDownload = downloadUrl
        btn.dataset.lightboxLabel = `${ext} Image · ${size}`
        btn.dataset.lightboxFilename = att.filename || `attachment.${ext.toLowerCase()}`

        const img = document.createElement("img")
        img.src = previewUrl
        img.alt = `Image attachment (${ext}, ${size})`
        img.loading = "lazy"
        img.className = "block max-h-48 w-full max-w-[240px] object-cover"
        btn.appendChild(img)

        const meta = document.createElement("div")
        meta.className = `flex items-center justify-between gap-2 px-2.5 py-1.5 font-mono text-[10px] ${isContact ? "border-t border-white/15 opacity-90" : "widget-border widget-muted border-t"}`

        const info = document.createElement("span")
        info.className = "truncate"
        info.textContent = `${ext} · ${size}`

        const dlBtn = document.createElement("button")
        dlBtn.type = "button"
        dlBtn.className = `shrink-0 cursor-pointer font-semibold underline-offset-2 hover:underline ${isContact ? "" : "widget-ink"}`
        dlBtn.textContent = "Download"
        dlBtn.dataset.action = "click->widget#downloadAttachment"
        dlBtn.dataset.downloadUrl = downloadUrl
        dlBtn.dataset.downloadFilename = att.filename || `attachment.${ext.toLowerCase()}`

        meta.appendChild(info)
        meta.appendChild(dlBtn)
        card.appendChild(btn)
        card.appendChild(meta)
        list.appendChild(card)
      } else {
        const card = document.createElement("button")
        card.type = "button"
        card.dataset.action = "click->widget#downloadAttachment"
        card.dataset.downloadUrl = downloadUrl
        card.dataset.downloadFilename = att.filename || `attachment.${ext.toLowerCase()}`
        card.className = isContact
          ? "flex w-full cursor-pointer items-center gap-2.5 rounded-xl border border-white/20 bg-black/15 px-2.5 py-2 text-left transition hover:bg-black/25"
          : "widget-bg widget-border flex w-full cursor-pointer items-center gap-2.5 rounded-xl border px-2.5 py-2 text-left transition hover:opacity-90"

        const badge = document.createElement("span")
        badge.className = isContact
          ? "flex h-8 w-8 shrink-0 items-center justify-center rounded-lg bg-white/15 font-mono text-[10px] font-semibold uppercase"
          : "widget-surface widget-border widget-ink flex h-8 w-8 shrink-0 items-center justify-center rounded-lg border font-mono text-[10px] font-semibold uppercase"
        badge.textContent = ext.slice(0, 4)

        const meta = document.createElement("div")
        meta.className = "min-w-0 flex-1"

        const fname = document.createElement("div")
        fname.className = `truncate font-mono text-[11px] font-medium ${isContact ? "" : "widget-ink"}`
        fname.textContent = att.filename || "attachment"

        const sub = document.createElement("div")
        sub.className = `font-mono text-[10px] ${isContact ? "opacity-80" : "widget-muted"}`
        sub.textContent = `${ext} · ${size} · Tap to download`

        meta.appendChild(fname)
        meta.appendChild(sub)
        card.appendChild(badge)
        card.appendChild(meta)
        list.appendChild(card)
      }
    })

    if (list.childNodes.length > 0) {
      container.appendChild(list)
    }
  }

  async downloadAttachment(event) {
    event.preventDefault()
    event.stopPropagation()
    const el = event.currentTarget
    const url = el.dataset.downloadUrl
    const filename = el.dataset.downloadFilename || "attachment"
    if (!this.widgetToken || !this.isSafeAttachmentUrl(url)) return

    try {
      const res = await fetch(url, {
        headers: { "Authorization": `Bearer ${this.widgetToken}` }
      })
      if (!res.ok) {
        this.setStatus("Could not download file.")
        return
      }
      const blob = await res.blob()
      const objectUrl = URL.createObjectURL(blob)
      const anchor = document.createElement("a")
      anchor.href = objectUrl
      anchor.download = filename
      document.body.appendChild(anchor)
      anchor.click()
      anchor.remove()
      setTimeout(() => URL.revokeObjectURL(objectUrl), 1500)
    } catch (_err) {
      this.setStatus("Download failed. Please try again.")
    }
  }

  openLightbox(event) {
    const btn = event.currentTarget
    const src = btn.dataset.lightboxSrc
    const download = btn.dataset.lightboxDownload
    const label = btn.dataset.lightboxLabel || "Image preview"
    const filename = btn.dataset.lightboxFilename || "image"
    if (!this.hasLightboxTarget || !this.isSafeAttachmentUrl(src)) return

    if (this.hasLightboxImageTarget) this.lightboxImageTarget.src = src
    if (this.hasLightboxLabelTarget) this.lightboxLabelTarget.textContent = label
    if (this.hasLightboxDownloadTarget && this.isSafeAttachmentUrl(download)) {
      this.lightboxDownloadTarget.dataset.downloadUrl = download
      this.lightboxDownloadTarget.dataset.downloadFilename = filename
    }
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

  renderSafeTextWithHttpsLinks(container, text) {
    const tokenRegex = /(\*\*[^*]+\*\*|https:\/\/[^\s<>"']+|\/help\/[a-zA-Z0-9\-_\/]+)/g
    let lastIndex = 0
    let match

    while ((match = tokenRegex.exec(text)) !== null) {
      if (match.index > lastIndex) {
        container.appendChild(document.createTextNode(text.slice(lastIndex, match.index)))
      }

      const token = match[1]
      if (token.startsWith("**") && token.endsWith("**")) {
        const strong = document.createElement("strong")
        strong.className = "font-semibold"
        strong.textContent = token.slice(2, -2)
        container.appendChild(strong)
      } else {
        const cleanHref = token.replace(/[.,;:!?)]+$/, "")
        const trailing = token.slice(cleanHref.length)
        const link = document.createElement("a")
        link.href = cleanHref
        link.target = "_blank"
        link.rel = "noopener noreferrer nofollow"
        link.className = "underline font-medium text-blue-600 hover:text-blue-800"
        link.textContent = cleanHref.startsWith("/help/") ? "Open Help Article →" : cleanHref
        container.appendChild(link)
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

  handleComposerKeydown(event) {
    if (event.key === "Enter" && !event.shiftKey) {
      event.preventDefault()
      this.sendMessage(new Event("submit"))
    }
  }

  resizeComposer() {
    if (!this.hasInputTarget) return
    this.inputTarget.style.height = "auto"
    this.inputTarget.style.height = `${Math.min(this.inputTarget.scrollHeight, 112)}px`
  }

  handleTyping() {
    this.userIsTyping = this.inputTarget.value.trim().length > 0
    this.resizeComposer()
    this.hideTyping()
    this.sendTypingState(this.userIsTyping)
    if (this.typingDebounceTimer) clearTimeout(this.typingDebounceTimer)
    this.typingDebounceTimer = setTimeout(() => {
      this.userIsTyping = false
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

  showTyping(label = "Thinking...") {
    if (!this.hasTypingIndicatorTarget) return
    if (this.hasTypingLabelTarget) {
      this.typingLabelTarget.textContent = label
    }
    this.typingIndicatorTarget.classList.remove("hidden")
    this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight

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
    }
  }

  ensureUnreadDivider(count) {
    if (!this.hasMessagesTarget) return
    const existing = this.messagesTarget.querySelector("[data-widget-unread-divider]")
    if (existing) {
      const label = existing.querySelector("[data-divider-label]")
      if (label) label.textContent = `New messages (${count})`
      return
    }

    const wrap = document.createElement("div")
    wrap.setAttribute("data-widget-unread-divider", "")
    wrap.setAttribute("role", "separator")
    wrap.className = "flex items-center gap-2 py-1 transition-opacity duration-500"

    const left = document.createElement("span")
    left.className = "widget-unread-divider-line h-px flex-1"

    const chip = document.createElement("span")
    chip.className = "widget-unread-card inline-flex shrink-0 items-center gap-1.5 rounded-full border px-2.5 py-0.5 font-mono text-[9px] font-semibold uppercase tracking-wider widget-ink"

    const txt = document.createElement("span")
    txt.setAttribute("data-divider-label", "")
    txt.textContent = `New messages (${count})`

    const markBtn = document.createElement("button")
    markBtn.type = "button"
    markBtn.dataset.action = "click->widget#markReadNow"
    markBtn.className = "widget-unread-pill cursor-pointer rounded px-1.5 py-px text-[8px] font-semibold uppercase"
    markBtn.textContent = "Read"

    chip.appendChild(txt)
    chip.appendChild(markBtn)

    const right = document.createElement("span")
    right.className = "widget-unread-divider-line h-px flex-1"

    wrap.appendChild(left)
    wrap.appendChild(chip)
    wrap.appendChild(right)
    this.messagesTarget.appendChild(wrap)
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
    if (!this.pendingReadAck && !(this.unreadCount > 0)) {
      this.clearUnreadHighlights()
      return
    }
    this.sendMarkRead()
  }

  async sendMarkRead() {
    if (!this.widgetToken || !this.conversationId) return
    if (!this.lastMessageId || this.lastMessageId <= 0) return

    const readUpToId = this.lastMessageId
    this.pendingReadAck = false
    this.clearUnreadHighlights()

    try {
      const res = await fetch(`/api/v1/conversations/${encodeURIComponent(this.conversationId)}/mark_read`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "Authorization": `Bearer ${this.widgetToken}`
        },
        body: JSON.stringify({ last_read_id: readUpToId })
      })

      if (res.ok) {
        const data = await res.json().catch(() => null)
        if (data && typeof data.total_unread === "number") {
          this.unreadCount = Number(data.unread_count) || 0
          this.totalUnreadOtherChats = Math.max(0, data.total_unread - this.unreadCount)
          this.updateUnreadBadge(data.total_unread)
        }
      } else {
        this.pendingReadAck = true
      }
    } catch (_err) {
      this.pendingReadAck = true
    }
  }

  clearUnreadHighlights() {
    this.unreadCount = 0
    this.updateUnreadBadge(this.totalUnreadOtherChats)

    if (!this.hasMessagesTarget) return
    this.messagesTarget.querySelectorAll('[data-widget-unread="true"]').forEach((el) => {
      el.setAttribute("data-widget-unread", "false")
      el.classList.remove("widget-unread-bubble")
      el.classList.add("widget-surface", "widget-border")
      const pill = el.querySelector("[data-widget-unread-pill]")
      if (pill) pill.remove()
    })

    const divider = this.messagesTarget.querySelector("[data-widget-unread-divider]")
    if (divider) {
      divider.classList.add("opacity-0")
      if (this.dividerFadeTimer) clearTimeout(this.dividerFadeTimer)
      this.dividerFadeTimer = setTimeout(() => divider.remove(), 450)
    }
  }

  setStatus(text) {
    this.statusTarget.textContent = text
  }
}
