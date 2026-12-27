import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.rafId = null
    this.activeCards = new Set()
    this.reducedMotion = window.matchMedia?.("(prefers-reduced-motion: reduce)").matches ?? false

    this.moveHandler = (event) => {
      if (this.rafId) cancelAnimationFrame(this.rafId)
      this.rafId = requestAnimationFrame(() => this.updateGlow(event.clientX, event.clientY, event.target))
    }

    this.leaveHandler = () => this.clearAll()

    this.element.addEventListener("pointermove", this.moveHandler, { passive: true })
    this.element.addEventListener("pointerleave", this.leaveHandler)
  }

  disconnect() {
    if (this.rafId) cancelAnimationFrame(this.rafId)
    this.element.removeEventListener("pointermove", this.moveHandler)
    this.element.removeEventListener("pointerleave", this.leaveHandler)
    this.clearAll()
  }

  updateGlow(clientX, clientY, target) {
    const hoveredCard = target?.closest?.(".hairline-card, .glow-card, .glow-card-paper")
    if (!hoveredCard) {
      this.clearAll()
      return
    }

    const group = hoveredCard.parentElement
    const candidates = group
      ? Array.from(group.querySelectorAll(":scope > .hairline-card, :scope > .glow-card, :scope > .glow-card-paper"))
      : [hoveredCard]

    const nextSet = new Set(candidates.length > 0 ? candidates : [hoveredCard])

    this.activeCards.forEach((card) => {
      if (!nextSet.has(card)) {
        card.style.setProperty("--glow-opacity", "0")
        card.removeAttribute("data-glow-hovered")
      }
    })

    nextSet.forEach((card) => {
      const rect = card.getBoundingClientRect()
      const relX = clientX - rect.left
      const relY = clientY - rect.top
      card.style.setProperty("--glow-x", `${relX}px`)
      card.style.setProperty("--glow-y", `${relY}px`)
      card.style.setProperty("--glow-opacity", "1")
      if (card === hoveredCard) {
        if (!this.reducedMotion) {
          const nx = Math.max(-1, Math.min(1, (relX / Math.max(rect.width, 1) - 0.5) * 2))
          const ny = Math.max(-1, Math.min(1, (relY / Math.max(rect.height, 1) - 0.5) * 2))
          card.style.setProperty("--shadow-x", `${(nx * 14).toFixed(1)}px`)
          card.style.setProperty("--shadow-y", `${(ny * 14).toFixed(1)}px`)
        }
        card.setAttribute("data-glow-hovered", "true")
      } else {
        card.removeAttribute("data-glow-hovered")
      }
    })

    this.activeCards = nextSet
  }

  clearAll() {
    this.activeCards.forEach((card) => {
      card.style.setProperty("--glow-opacity", "0")
      card.removeAttribute("data-glow-hovered")
    })
    this.activeCards.clear()
  }
}
