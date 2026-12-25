import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["replyBody", "searchInput", "messages", "typingIndicator", "typingLabel"]
  static values = { conversationId: Number, lastMessageId: Number }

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

    if (this.hasConversationIdValue && this.conversationIdValue > 0) {
      this.connectCable()
    }
  }

  disconnect() {
    window.removeEventListener("keydown", this.keydownHandler)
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
    if (!msg || !this.hasMessagesTarget || msg.id <= (this.lastMessageIdValue || 0)) return
    this.lastMessageIdValue = msg.id

    if (msg.sender_type !== "agent") {
      this.hideTyping()
    }

    const article = document.createElement("article")
    const isAgent = msg.sender_type === "agent"
    article.className = isAgent
      ? "rounded-lg border p-3.5 border-blue-500/25 bg-blue-500/10"
      : "rounded-lg border p-3.5 border-white/10 bg-[#0b0d10]"

    const header = document.createElement("div")
    header.className = "mb-1.5 flex items-center justify-between font-mono text-[11px] text-zinc-400"

    const sender = document.createElement("strong")
    sender.className = `uppercase tracking-wider ${isAgent ? "text-blue-400" : "text-zinc-300"}`
    sender.textContent = msg.sender_type || "system"

    const time = document.createElement("span")
    time.textContent = msg.created_at ? msg.created_at.slice(0, 16).replace("T", " ") : ""

    header.appendChild(sender)
    header.appendChild(time)

    const body = document.createElement("div")
    body.className = "whitespace-pre-wrap text-sm leading-relaxed text-zinc-100"
    body.textContent = msg.body || ""

    article.appendChild(header)
    article.appendChild(body)
    this.messagesTarget.appendChild(article)
    this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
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
