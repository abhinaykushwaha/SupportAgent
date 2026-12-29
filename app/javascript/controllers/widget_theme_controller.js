import { Controller } from "@hotwired/stimulus"

const HEX_PATTERN = /^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/

export default class extends Controller {
  static targets = ["field", "preview"]

  connect() {
    this.syncPreview()
  }

  applyPreset(event) {
    const raw = event.currentTarget.dataset.colors
    if (!raw) return

    let colors
    try {
      colors = JSON.parse(raw)
    } catch (_err) {
      return
    }

    Object.entries(colors).forEach(([key, value]) => {
      if (!HEX_PATTERN.test(value)) return
      const input = this.element.querySelector(`[data-color-key="${key}"]`)
      const swatch = this.element.querySelector(`[data-swatch-key="${key}"]`)
      if (input) input.value = value
      if (swatch && value.length === 7) swatch.value = value
    })

    this.syncPreview()
  }

  syncSwatch(event) {
    const key = event.currentTarget.dataset.swatchKey
    const value = event.currentTarget.value
    const input = this.element.querySelector(`[data-color-key="${key}"]`)
    if (input) input.value = value
    this.syncPreview()
  }

  syncHex(event) {
    const key = event.currentTarget.dataset.colorKey
    const value = event.currentTarget.value.trim()
    const swatch = this.element.querySelector(`[data-swatch-key="${key}"]`)
    if (swatch && /^#[0-9a-fA-F]{6}$/.test(value)) swatch.value = value
    this.syncPreview()
  }

  syncPreview() {
    if (!this.hasPreviewTarget) return
    const cssVarMap = {
      primary_color: "--widget-accent",
      primary_text_color: "--widget-accent-text",
      surface_color: "--widget-surface",
      background_color: "--widget-bg",
      border_color: "--widget-border",
      text_color: "--widget-ink",
      muted_text_color: "--widget-muted"
    }

    Object.entries(cssVarMap).forEach(([key, cssVar]) => {
      const input = this.element.querySelector(`[data-color-key="${key}"]`)
      const val = input ? input.value.trim() : ""
      if (HEX_PATTERN.test(val)) {
        this.previewTarget.style.setProperty(cssVar, val)
      }
    })
  }
}
