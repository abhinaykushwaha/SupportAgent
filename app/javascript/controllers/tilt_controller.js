import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }

  move(event) {
    if (this.reducedMotion) return
    const rect = this.element.getBoundingClientRect()
    const x = (event.clientX - rect.left) / rect.width - 0.5
    const y = (event.clientY - rect.top) / rect.height - 0.5
    this.element.style.transform = `perspective(900px) rotateX(${(-y * 5).toFixed(2)}deg) rotateY(${(x * 5).toFixed(2)}deg)`
  }

  reset() {
    this.element.style.transform = "perspective(900px) rotateX(0deg) rotateY(0deg)"
  }
}
