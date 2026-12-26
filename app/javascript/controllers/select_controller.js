import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "button", "label", "menu", "search", "option", "empty"]
  static values = {
    open: { type: Boolean, default: false },
    submitOnChange: { type: Boolean, default: false }
  }

  connect() {
    this.activeIndex = -1
    this.outsideClickHandler = (event) => {
      if (this.openValue && !this.element.contains(event.target)) {
        this.close()
      }
    }
    window.addEventListener("click", this.outsideClickHandler)
  }

  disconnect() {
    window.removeEventListener("click", this.outsideClickHandler)
  }

  toggle(event) {
    event?.preventDefault()
    if (this.openValue) {
      this.close()
    } else {
      this.open()
    }
  }

  open() {
    this.openValue = true
    this.menuTarget.classList.remove("hidden")
    this.buttonTarget.setAttribute("aria-expanded", "true")
    this.resetFilter()

    const selectedIdx = this.visibleOptions().findIndex((el) => el.dataset.selected === "true")
    this.highlightIndex(selectedIdx >= 0 ? selectedIdx : 0)

    if (this.hasSearchTarget) {
      requestAnimationFrame(() => this.searchTarget.focus())
    }
  }

  close() {
    if (!this.openValue) return
    this.openValue = false
    this.menuTarget.classList.add("hidden")
    this.buttonTarget.setAttribute("aria-expanded", "false")
    this.activeIndex = -1
  }

  select(event) {
    const optionEl = event.currentTarget
    this.applySelection(optionEl)
  }

  applySelection(optionEl) {
    if (!optionEl) return
    const value = optionEl.dataset.value ?? ""
    const label = optionEl.dataset.label ?? optionEl.textContent.trim()

    this.inputTarget.value = value
    this.labelTarget.textContent = label

    this.optionTargets.forEach((el) => {
      const isMatch = el === optionEl
      el.dataset.selected = isMatch ? "true" : "false"
      el.setAttribute("aria-selected", isMatch ? "true" : "false")
      const check = el.querySelector("[data-check]")
      if (check) check.classList.toggle("opacity-0", !isMatch)
    })

    this.inputTarget.dispatchEvent(new Event("change", { bubbles: true }))
    this.close()
    this.buttonTarget.focus()

    if (this.submitOnChangeValue && this.inputTarget.form) {
      this.inputTarget.form.requestSubmit()
    }
  }

  filter() {
    if (!this.hasSearchTarget) return
    const query = this.searchTarget.value.trim().toLowerCase()
    let visibleCount = 0

    this.optionTargets.forEach((el) => {
      const text = (el.dataset.label || el.textContent).toLowerCase()
      const matches = !query || text.includes(query)
      el.classList.toggle("hidden", !matches)
      if (matches) visibleCount += 1
    })

    if (this.hasEmptyTarget) {
      this.emptyTarget.classList.toggle("hidden", visibleCount > 0)
    }

    this.highlightIndex(visibleCount > 0 ? 0 : -1)
  }

  resetFilter() {
    if (this.hasSearchTarget) this.searchTarget.value = ""
    this.optionTargets.forEach((el) => el.classList.remove("hidden"))
    if (this.hasEmptyTarget) this.emptyTarget.classList.add("hidden")
  }

  handleKeydown(event) {
    const visible = this.visibleOptions()

    if (!this.openValue) {
      if (event.key === "ArrowDown" || event.key === "ArrowUp" || event.key === "Enter" || event.key === " ") {
        event.preventDefault()
        this.open()
      }
      return
    }

    if (event.key === "Escape") {
      event.preventDefault()
      this.close()
      this.buttonTarget.focus()
    } else if (event.key === "ArrowDown") {
      event.preventDefault()
      if (visible.length > 0) {
        this.highlightIndex((this.activeIndex + 1) % visible.length)
      }
    } else if (event.key === "ArrowUp") {
      event.preventDefault()
      if (visible.length > 0) {
        this.highlightIndex((this.activeIndex - 1 + visible.length) % visible.length)
      }
    } else if (event.key === "Enter") {
      if (this.activeIndex >= 0 && visible[this.activeIndex]) {
        event.preventDefault()
        this.applySelection(visible[this.activeIndex])
      }
    }
  }

  visibleOptions() {
    return this.optionTargets.filter((el) => !el.classList.contains("hidden"))
  }

  highlightIndex(index) {
    const visible = this.visibleOptions()
    this.optionTargets.forEach((el) => el.removeAttribute("data-highlighted"))
    this.activeIndex = index

    if (index >= 0 && visible[index]) {
      visible[index].setAttribute("data-highlighted", "true")
      visible[index].scrollIntoView({ block: "nearest" })
    }
  }
}
