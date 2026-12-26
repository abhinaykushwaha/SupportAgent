import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["field", "counter"]
  static values = { max: { type: Number, default: 0 } }

  connect() {
    this.update()
  }

  update() {
    if (!this.hasFieldTarget || !this.hasCounterTarget) return
    const len = this.fieldTarget.value.length
    this.counterTarget.textContent = this.maxValue > 0 ? `${len} / ${this.maxValue}` : `${len}`
  }
}
