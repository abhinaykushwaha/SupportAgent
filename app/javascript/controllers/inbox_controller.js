import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["replyBody", "searchInput"]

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
  }

  disconnect() {
    window.removeEventListener("keydown", this.keydownHandler)
  }

  insertSavedReply(event) {
    const value = event.target.value
    if (!value || !this.hasReplyBodyTarget) return

    this.replyBodyTarget.value = value
    this.replyBodyTarget.focus()
    event.target.value = ""
  }
}
