import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.reducedMotion = window.matchMedia?.("(prefers-reduced-motion: reduce)").matches ?? false
    if (this.reducedMotion) return

    this.rafId = null
    this.moveHandler = (event) => {
      if (this.rafId) cancelAnimationFrame(this.rafId)
      this.rafId = requestAnimationFrame(() => this.applyTilt(event.clientX, event.clientY))
    }
    this.leaveHandler = () => this.reset()

    this.element.addEventListener("pointermove", this.moveHandler, { passive: true })
    this.element.addEventListener("pointerleave", this.leaveHandler)
  }

  disconnect() {
    if (this.rafId) cancelAnimationFrame(this.rafId)
    if (this.moveHandler) this.element.removeEventListener("pointermove", this.moveHandler)
    if (this.leaveHandler) this.element.removeEventListener("pointerleave", this.leaveHandler)
  }

  applyTilt(clientX, clientY) {
    const rect = this.element.getBoundingClientRect()
    if (!rect.width || !rect.height) return

    const px = Math.max(0, Math.min(1, (clientX - rect.left) / rect.width))
    const py = Math.max(0, Math.min(1, (clientY - rect.top) / rect.height))
    const rotateY = (px - 0.5) * 6.5
    const rotateX = (0.5 - py) * 5.5

    this.element.style.transform = `perspective(900px) rotateX(${rotateX.toFixed(2)}deg) rotateY(${rotateY.toFixed(2)}deg)`
    this.element.style.setProperty("--glare-x", `${(px * 100).toFixed(1)}%`)
    this.element.style.setProperty("--glare-y", `${(py * 100).toFixed(1)}%`)
    this.element.style.setProperty("--glare-opacity", "1")
  }

  reset() {
    this.element.style.transform = "perspective(900px) rotateX(0deg) rotateY(0deg)"
    this.element.style.setProperty("--glare-opacity", "0")
  }
}
