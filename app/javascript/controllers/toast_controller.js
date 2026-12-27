import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    duration: { type: Number, default: 4500 }
  }

  connect() {
    this.dismissing = false
    this.removed = false
    this.startTimer()
  }

  disconnect() {
    this.clearTimer()
    this.clearRemoveTimer()
    if (this.onAnimationEnd) {
      this.element.removeEventListener("animationend", this.onAnimationEnd)
      this.onAnimationEnd = null
    }
  }

  pause() {
    if (this.dismissing) return
    this.clearTimer()
  }

  resume() {
    if (this.dismissing) return
    this.startTimer()
  }

  dismiss() {
    if (this.dismissing) return
    this.dismissing = true
    this.clearTimer()

    this.onAnimationEnd = (event) => {
      if (event.target === this.element) this.removeElement()
    }
    this.element.addEventListener("animationend", this.onAnimationEnd)

    this.element.classList.remove("toast-enter")
    this.element.classList.add("toast-leave")

    // Fallback removal when animations are disabled (e.g. prefers-reduced-motion) or tab is backgrounded
    this.removeTimer = setTimeout(() => this.removeElement(), 280)
  }

  removeElement() {
    if (this.removed) return
    this.removed = true
    this.clearRemoveTimer()
    if (this.onAnimationEnd) {
      this.element.removeEventListener("animationend", this.onAnimationEnd)
      this.onAnimationEnd = null
    }

    const container = this.element.parentElement
    this.element.remove()
    if (container && container.id === "toast-container" && container.children.length === 0) {
      container.remove()
    }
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

  clearRemoveTimer() {
    if (this.removeTimer) {
      clearTimeout(this.removeTimer)
      this.removeTimer = null
    }
  }
}
