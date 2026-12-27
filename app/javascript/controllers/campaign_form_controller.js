import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["allCheckbox", "countryCheckbox"]

  toggleAll() {
    if (!this.hasAllCheckboxTarget) return
    if (this.allCheckboxTarget.checked) {
      this.countryCheckboxTargets.forEach((cb) => { cb.checked = false })
    }
  }

  toggleCountry() {
    if (!this.hasAllCheckboxTarget) return
    const anySpecific = this.countryCheckboxTargets.some((cb) => cb.checked)
    if (anySpecific) {
      this.allCheckboxTarget.checked = false
    } else {
      this.allCheckboxTarget.checked = true
    }
  }
}
