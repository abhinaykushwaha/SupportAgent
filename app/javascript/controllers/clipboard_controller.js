import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["source", "button", "label"]

  async copy() {
    if (!this.hasSourceTarget) return
    const text = this.sourceTarget.value !== undefined ? this.sourceTarget.value : this.sourceTarget.textContent
    if (!text) return

    let copied = false
    try {
      await navigator.clipboard.writeText(text)
      copied = true
    } catch (_err) {
      if (typeof this.sourceTarget.select === "function") {
        this.sourceTarget.select()
        copied = document.execCommand("copy")
      }
    }

    if (copied && this.hasLabelTarget) {
      const original = this.labelTarget.textContent
      this.labelTarget.textContent = "Copied!"
      setTimeout(() => {
        if (this.hasLabelTarget) this.labelTarget.textContent = original
      }, 1800)
    }
  }
}
