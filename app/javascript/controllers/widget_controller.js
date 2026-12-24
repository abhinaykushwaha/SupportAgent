import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["messages", "input", "status"]
  static values = { appSlug: String, webview: Boolean }

  connect() {
    this.widgetToken = null
    this.conversationId = null
    this.lastMessageId = 0

    window.addEventListener("message", (event) => {
      if (event.data && event.data.type === "support:auth" && event.data.token) {
        this.authenticate(event.data.token)
      }
    })

    // WebView token handoff via URL fragment (#token=...)
    if (window.location.hash.startsWith("#token=")) {
      const jwt = decodeURIComponent(window.location.hash.slice(7))
      if (jwt) this.authenticate(jwt)
    }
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

  disconnect() {
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer)
    if (this.socket) this.socket.close()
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
        this.appendMessage(msg.message)
      } else if (msg.type === "catch_up" && Array.isArray(msg.messages)) {
        msg.messages.forEach((m) => this.appendMessage(m))
      }
    })

    this.socket.addEventListener("close", () => {
      if (!this.widgetToken) return
      this.reconnectTimer = setTimeout(() => this.connectCable(), 4000)
    })
  }

  async loadMessages() {
    if (!this.widgetToken) return
    const url = this.lastMessageId > 0
      ? `/api/v1/messages?after_id=${this.lastMessageId}`
      : "/api/v1/messages"

    const res = await fetch(url, {
      headers: { "Authorization": `Bearer ${this.widgetToken}` }
    })
    if (!res.ok) return

    const data = await res.json()
    this.conversationId = data.conversation_id
    if (this.lastMessageId === 0) {
      this.messagesTarget.replaceChildren()
    }
    const items = data.messages || []
    items.forEach((msg) => this.appendMessage(msg))
  }

  async sendMessage(event) {
    event.preventDefault()
    const body = this.inputTarget.value.trim()
    if (!body || !this.widgetToken) return

    this.inputTarget.value = ""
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
      this.appendMessage(data.message)
      this.connectCable()
    } else {
      this.setStatus("Failed to send message.")
    }
  }

  async uploadFile(event) {
    const file = event.target.files[0]
    if (!file || !this.widgetToken) return

    const formData = new FormData()
    formData.append("file", file)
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

  appendMessage(msg) {
    if (!msg || msg.id <= this.lastMessageId) return
    this.lastMessageId = msg.id

    const div = document.createElement("div")
    div.className = msg.sender_type === "contact"
      ? "ml-auto max-w-[84%] rounded-xl bg-[#0f172a] px-3.5 py-2 text-sm text-white shadow-xs break-words"
      : "mr-auto max-w-[84%] rounded-xl border border-slate-200 bg-white px-3.5 py-2 text-sm text-slate-900 shadow-xs break-words"
    this.renderSafeTextWithHttpsLinks(div, msg.body || "")
    this.messagesTarget.appendChild(div)
    this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
  }

  renderSafeTextWithHttpsLinks(container, text) {
    const urlRegex = /(https:\/\/[^\s<>"']+)/g
    let lastIndex = 0
    let match

    while ((match = urlRegex.exec(text)) !== null) {
      if (match.index > lastIndex) {
        container.appendChild(document.createTextNode(text.slice(lastIndex, match.index)))
      }
      const link = document.createElement("a")
      link.href = match[1]
      link.target = "_blank"
      link.rel = "noopener noreferrer nofollow"
      link.style.color = "inherit"
      link.style.textDecoration = "underline"
      link.textContent = match[1]
      container.appendChild(link)
      lastIndex = urlRegex.lastIndex
    }

    if (lastIndex < text.length) {
      container.appendChild(document.createTextNode(text.slice(lastIndex)))
    }
  }

  setStatus(text) {
    this.statusTarget.textContent = text
  }
}
