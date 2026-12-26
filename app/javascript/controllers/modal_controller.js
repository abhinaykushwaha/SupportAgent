import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["dialog", "search", "item", "empty"]
  static values = {
    open: { type: Boolean, default: false },
    shortcut: { type: String, default: "" }
  }

  connect() {
    this.keydownHandler = (event) => {
      if (this.shortcutValue && (event.metaKey || event.ctrlKey) && event.key.toLowerCase() === this.shortcutValue.toLowerCase()) {
        event.preventDefault()
        this.toggle()
      } else if (event.key === "Escape" && this.openValue) {
        event.preventDefault()
        this.close()
      }
    }
    window.addEventListener("keydown", this.keydownHandler)
  }

  disconnect() {
    window.removeEventListener("keydown", this.keydownHandler)
  }

  open() {
    this.openValue = true
    this.dialogTarget.classList.remove("hidden")
    this.dialogTarget.classList.add("flex")
    if (this.hasSearchTarget) {
      this.searchTarget.value = ""
      this.filter()
      requestAnimationFrame(() => this.searchTarget.focus())
    }
  }

  close() {
    this.openValue = false
    this.dialogTarget.classList.add("hidden")
    this.dialogTarget.classList.remove("flex")
  }

  toggle() {
    if (this.openValue) this.close()
    else this.open()
  }

  backdropClose(event) {
    if (event.target === this.dialogTarget) this.close()
  }

  filter() {
    if (!this.hasSearchTarget) return
    const q = this.searchTarget.value.trim().toLowerCase()
    let visible = 0
    this.itemTargets.forEach((el) => {
      const match = !q || el.textContent.toLowerCase().includes(q)
      el.classList.toggle("hidden", !match)
      if (match) visible += 1
    })
    if (this.hasEmptyTarget) {
      this.emptyTarget.classList.toggle("hidden", visible > 0)
    }
  }
}
