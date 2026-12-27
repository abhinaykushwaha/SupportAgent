import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["days", "hours", "minutes", "seconds", "countdownWrap", "copyLabel", "copyButton"]
  static values = {
    campaignId: String,
    endsAt: String,
    accent: String,
    preview: { type: Boolean, default: false }
  }

  connect() {
    if (!this.previewValue && this.isDismissed()) {
      this.element.classList.add("hidden")
      return
    }

    if (this.hasAccentValue && /^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(this.accentValue)) {
      this.element.style.setProperty("--campaign-accent", this.accentValue)
    }

    if (this.hasEndsAtValue && this.endsAtValue) {
      this.endTime = new Date(this.endsAtValue).getTime()
      if (!Number.isNaN(this.endTime)) {
        this.tick()
        this.timer = setInterval(() => this.tick(), 1000)
      }
    }
  }

  disconnect() {
    if (this.timer) {
      clearInterval(this.timer)
      this.timer = null
    }
    if (this.copyTimer) {
      clearTimeout(this.copyTimer)
      this.copyTimer = null
    }
  }

  tick() {
    const diff = Math.max(0, this.endTime - Date.now())
    if (diff === 0 && this.timer) {
      clearInterval(this.timer)
      this.timer = null
    }

    const totalSec = Math.floor(diff / 1000)
    const days = Math.floor(totalSec / 86400)
    const hours = Math.floor((totalSec % 86400) / 3600)
    const minutes = Math.floor((totalSec % 3600) / 60)
    const seconds = totalSec % 60

    if (this.hasDaysTarget) this.daysTarget.textContent = String(days).padStart(2, "0")
    if (this.hasHoursTarget) this.hoursTarget.textContent = String(hours).padStart(2, "0")
    if (this.hasMinutesTarget) this.minutesTarget.textContent = String(minutes).padStart(2, "0")
    if (this.hasSecondsTarget) this.secondsTarget.textContent = String(seconds).padStart(2, "0")
  }

  async copyCode(event) {
    const code = event.currentTarget.dataset.code
    if (!code) return

    try {
      await navigator.clipboard.writeText(code)
    } catch (_err) {
      const temp = document.createElement("textarea")
      temp.value = code
      temp.setAttribute("readonly", "")
      temp.style.position = "fixed"
      temp.style.opacity = "0"
      document.body.appendChild(temp)
      temp.select()
      try { document.execCommand("copy") } catch (_e) {}
      temp.remove()
    }

    if (this.hasCopyLabelTarget) {
      this.copyLabelTarget.textContent = "Copied!"
    }
    if (this.hasCopyButtonTarget) {
      this.copyButtonTarget.classList.add("border-emerald-400/60", "bg-emerald-500/20", "text-emerald-200")
    }

    if (this.copyTimer) clearTimeout(this.copyTimer)
    this.copyTimer = setTimeout(() => {
      if (this.hasCopyLabelTarget) this.copyLabelTarget.textContent = code
      if (this.hasCopyButtonTarget) {
        this.copyButtonTarget.classList.remove("border-emerald-400/60", "bg-emerald-500/20", "text-emerald-200")
      }
    }, 1800)
  }

  dismiss() {
    try {
      if (this.hasCampaignIdValue && this.campaignIdValue) {
        sessionStorage.setItem(`dismissed_campaign_${this.campaignIdValue}`, "1")
      }
    } catch (_e) {}

    this.element.classList.add("hidden")
  }

  isDismissed() {
    try {
      return this.hasCampaignIdValue && sessionStorage.getItem(`dismissed_campaign_${this.campaignIdValue}`) === "1"
    } catch (_e) {
      return false
    }
  }
}
