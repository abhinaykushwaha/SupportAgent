import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "area", "preview", "fileName", "fileMeta"]

  openPicker(event) {
    if (event.target.closest("[data-remove-btn]")) return
    this.inputTarget.click()
  }

  dragOver(event) {
    event.preventDefault()
    this.areaTarget.setAttribute("data-dragging", "true")
  }

  dragLeave() {
    this.areaTarget.removeAttribute("data-dragging")
  }

  drop(event) {
    event.preventDefault()
    this.areaTarget.removeAttribute("data-dragging")

    const files = event.dataTransfer?.files
    if (!files || files.length === 0) return

    const dt = new DataTransfer()
    dt.items.add(files[0])
    this.inputTarget.files = dt.files
    this.renderPreview(files[0])
  }

  change() {
    const file = this.inputTarget.files?.[0]
    if (file) {
      this.renderPreview(file)
    } else {
      this.clear()
    }
  }

  clear(event) {
    if (event) event.stopPropagation()
    this.inputTarget.value = ""
    if (this.hasPreviewTarget) {
      this.previewTarget.classList.add("hidden")
      this.previewTarget.classList.remove("flex")
    }
  }

  renderPreview(file) {
    if (!this.hasPreviewTarget) return
    this.fileNameTarget.textContent = file.name
    const ext = (file.name.split(".").pop() || "FILE").toUpperCase()
    this.fileMetaTarget.textContent = `${ext} • ${this.formatBytes(file.size)}`
    this.previewTarget.classList.remove("hidden")
    this.previewTarget.classList.add("flex")
  }

  formatBytes(bytes) {
    if (bytes < 1024) return `${bytes} B`
    if (bytes < 1048576) return `${Math.round(bytes / 1024)} KB`
    return `${(bytes / 1048576).toFixed(1)} MB`
  }
}
