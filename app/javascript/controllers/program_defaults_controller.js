import { Controller } from "@hotwired/stimulus"
export default class extends Controller {
  static targets = ["select", "duration", "price", "free", "location", "preview"]
  static values = { map: Object }

  connect() { this.renderPreview() }
  apply() {
    const p = this.mapValue[this.selectTarget.value]
    if (!p) return
    this.durationTarget.value = p.duration
    this.priceTarget.value = p.price
    this.freeTarget.checked = p.price === 0
    this.priceTarget.disabled = p.price === 0
    this.locationTarget.value = p.location
    this.renderPreview()
  }
  renderPreview() {
    const p = this.mapValue[this.selectTarget.value]
    this.previewTarget.textContent = p
      ? `${p.label} · ${p.age} · ${p.duration} мин · ${p.price > 0 ? p.price.toLocaleString("ru-RU") + " ₽" : "Бесплатно"}`
      : ""
  }
}