import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["swatch", "hex"]

  syncFromSwatch() {
    if (!this.hasSwatchTarget || !this.hasHexTarget) return
    this.hexTarget.value = this.swatchTarget.value
  }

  syncFromHex() {
    if (!this.hasSwatchTarget || !this.hasHexTarget) return
    const val = this.hexTarget.value.trim()
    if (/^#[0-9a-fA-F]{6}$/.test(val)) {
      this.swatchTarget.value = val
    }
  }
}
