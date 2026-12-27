import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "messages", "input", "status",
    "historyPanel", "historyList", "historyBtn",
    "composer", "closedBanner",
    "typingIndicator", "typingLabel",
    "messagesPanel", "articlesPanel", "searchPanel",
    "tabMessages", "tabArticles", "tabSearch",
    "articlesList", "searchInput", "searchResults",
    "welcomeCard", "actionsMenu", "expandLabel"
  ]
  static values = { appSlug: String, accent: String, webview: Boolean }

  connect() {
    this.widgetToken = null
    this.conversationId = null
    this.conversationStatus = null
    this.lastMessageId = 0
    this.userIsTyping = false
    this.expanded = false
    this.articlesLoaded = false

    if (this.hasAccentValue && /^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(this.accentValue)) {
      this.element.style.setProperty("--widget-accent", this.accentValue)
      if (window.parent && window.parent !== window) {
        window.parent.postMessage({ type: "support:theme", color: this.accentValue }, "*")
      }
    }

    this.keydownHandler = (event) => {
      if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === "k") {
        event.preventDefault()
        this.showSearchTab()
      }
    }
    window.addEventListener("keydown", this.keydownHandler)

    window.addEventListener("message", (event) => {
      if (event.data && event.data.type === "support:auth" && event.data.token) {
        this.authenticate(event.data.token)
      }
    })

    if (window.location.hash.startsWith("#token=")) {
      const jwt = decodeURIComponent(window.location.hash.slice(7))
      if (jwt) this.authenticate(jwt)
    }
  }

  disconnect() {
    if (this.keydownHandler) window.removeEventListener("keydown", this.keydownHandler)
    if (this.searchTimer) clearTimeout(this.searchTimer)
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer)
    if (this.typingHideTimer) clearTimeout(this.typingHideTimer)
    if (this.typingDebounceTimer) clearTimeout(this.typingDebounceTimer)
    if (this.socket) this.socket.close()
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
    const map = [
      [ "messages", this.hasTabMessagesTarget ? this.tabMessagesTarget : null ],
      [ "articles", this.hasTabArticlesTarget ? this.tabArticlesTarget : null ],
      [ "search", this.hasTabSearchTarget ? this.tabSearchTarget : null ]
    ]
    map.forEach(([ name, el ]) => {
      if (!el) return
      const isActive = name === activeName
      el.classList.toggle("widget-accent-bg", isActive)
      el.classList.toggle("text-white", isActive)
      el.classList.toggle("font-semibold", isActive)
      el.classList.toggle("shadow-xs", isActive)
      el.classList.toggle("text-[#525866]", !isActive)
      el.classList.toggle("font-medium", !isActive)
    })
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
      empty.className = "rounded-xl border border-dashed border-[#e5e2dc] bg-white p-6 text-center text-xs text-[#525866]"
      empty.textContent = emptyMessage
      container.appendChild(empty)
      return
    }

    items.forEach((article) => {
      const link = document.createElement("a")
      link.href = article.url && (article.url.startsWith("/help/") || article.url.startsWith("https://")) ? article.url : "#"
      link.target = "_blank"
      link.rel = "noopener noreferrer"
      link.className = "block rounded-xl border border-[#e5e2dc] bg-white p-3.5 shadow-2xs transition hover:border-[#111318]/30 hover:shadow-xs"

      const title = document.createElement("div")
      title.className = "text-xs font-semibold text-[#111318]"
      title.textContent = article.title || "Untitled"

      const excerpt = document.createElement("p")
      excerpt.className = "mt-1 line-clamp-2 text-[11px] leading-relaxed text-[#525866]"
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
      this.historyBtnTarget.textContent = "Back"
      await this.loadConversations()
    } else {
      this.showChatView()
    }
  }

  showChatView() {
    this.historyPanelTarget.classList.add("hidden")
    this.messagesTarget.classList.remove("hidden")
    this.historyBtnTarget.textContent = "Chats"
    this.updateComposerState()
  }

  async loadConversations() {
    const res = await fetch("/api/v1/conversations", {
      headers: { "Authorization": `Bearer ${this.widgetToken}` }
    })
    if (!res.ok) return

    const data = await res.json()
    const list = data.conversations || []
    this.historyListTarget.replaceChildren()

    if (list.length === 0) {
      const empty = document.createElement("p")
      empty.className = "py-6 text-center text-xs text-slate-500"
      empty.textContent = "No conversations yet. Start a new chat!"
      this.historyListTarget.appendChild(empty)
      return
    }

    list.forEach((conv) => {
      const btn = document.createElement("button")
      btn.type = "button"
      btn.className = "w-full cursor-pointer rounded-xl border border-[#e5e2dc] bg-white p-3.5 text-left shadow-2xs transition hover:border-[#111318]/30 hover:shadow-sm"
      btn.addEventListener("click", () => this.selectConversation(conv.id))

      const top = document.createElement("div")
      top.className = "flex items-center justify-between gap-2"

      const idSpan = document.createElement("span")
      idSpan.className = "font-mono text-[11px] font-semibold text-slate-700"
      idSpan.textContent = conv.chat_number || `#${conv.id}`

      const badge = document.createElement("span")
      badge.className = conv.resolved
        ? "rounded bg-emerald-100 px-1.5 py-0.5 font-mono text-[10px] text-emerald-800"
        : "rounded bg-blue-100 px-1.5 py-0.5 font-mono text-[10px] text-blue-800"
      badge.textContent = conv.resolved ? "closed" : conv.status

      top.appendChild(idSpan)
      top.appendChild(badge)

      const subj = document.createElement("div")
      subj.className = "mt-1 truncate text-xs font-medium text-slate-900"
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
        return
      }

      const msg = payload.message
      if (!msg) return
      if (msg.type === "message" && msg.message) {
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
      if (!this.widgetToken) return
      this.reconnectTimer = setTimeout(() => this.connectCable(), 4000)
    })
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
      this.messagesTarget.replaceChildren()
    }
    const items = data.messages || []
    if (items.length === 0 && this.lastMessageId === 0) {
      if (this.hasWelcomeCardTarget) this.welcomeCardTarget.classList.remove("hidden")
      const welcome = document.createElement("div")
      welcome.className = "mr-auto max-w-[84%] rounded-xl border border-slate-200 bg-white px-3.5 py-2 text-sm text-slate-700 shadow-xs"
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
      this.setStatus("Uploaded")
      await this.loadMessages()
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
    if (!msg || msg.id <= this.lastMessageId) return
    this.lastMessageId = msg.id

    if (msg.sender_type !== "contact") {
      this.hideTyping()
    }
    if (this.hasWelcomeCardTarget) {
      this.welcomeCardTarget.classList.add("hidden")
    }

    const div = document.createElement("div")
    div.className = msg.sender_type === "contact"
      ? "widget-accent-bg ml-auto max-w-[85%] whitespace-pre-wrap rounded-2xl rounded-br-sm px-3.5 py-2.5 text-sm leading-relaxed text-white shadow-xs break-words"
      : "mr-auto max-w-[85%] whitespace-pre-wrap rounded-2xl rounded-bl-sm border border-[#e5e2dc] bg-white px-3.5 py-2.5 text-sm leading-relaxed text-[#111318] shadow-2xs break-words"

    const fullText = msg.body || ""
    this.messagesTarget.appendChild(div)

    if (animate && (msg.sender_type === "bot" || msg.sender_type === "agent") && fullText.length > 0) {
      let idx = 0
      const step = 2
      const timer = setInterval(() => {
        idx = Math.min(idx + step, fullText.length)
        div.textContent = fullText.slice(0, idx)
        this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
        if (idx >= fullText.length) {
          clearInterval(timer)
          div.replaceChildren()
          this.renderSafeTextWithHttpsLinks(div, fullText)
          this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
        }
      }, 14)
    } else {
      this.renderSafeTextWithHttpsLinks(div, fullText)
      this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
    }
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

  setStatus(text) {
    this.statusTarget.textContent = text
  }
}
