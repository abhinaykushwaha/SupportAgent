import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["replyBody"]

  insertSavedReply(event) {
    const value = event.target.value
    if (!value || !this.hasReplyBodyTarget) return

    this.replyBodyTarget.value = value
    this.replyBodyTarget.focus()
    event.target.value = ""
  }
}
