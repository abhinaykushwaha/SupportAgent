import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    duration: { type: Number, default: 4500 }
  }

  connect() {
    requestAnimationFrame(() => {
      this.element.classList.remove("opacity-0", "translate-y-2")
      this.element.classList.add("opacity-100", "translate-y-0")
    })

    this.startTimer()
  }

  disconnect() {
    this.clearTimer()
  }

  pause() {
    this.clearTimer()
  }

  resume() {
    this.startTimer()
  }

  dismiss() {
    this.clearTimer()
    this.element.classList.remove("opacity-100", "translate-y-0")
    this.element.classList.add("opacity-0", "translate-y-2")
    setTimeout(() => this.element.remove(), 220)
  }

  startTimer() {
    if (this.durationValue <= 0) return
    this.clearTimer()
    this.timer = setTimeout(() => this.dismiss(), this.durationValue)
  }

  clearTimer() {
    if (this.timer) {
      clearTimeout(this.timer)
      this.timer = null
    }
  }
}
