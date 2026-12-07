import { Controller } from "@hotwired/stimulus"
export default class extends Controller {
  static targets = ["checkbox", "price"]
  toggle() {
    this.priceTarget.disabled = this.checkboxTarget.checked
    if (!this.checkboxTarget.checked && +this.priceTarget.value === 0) this.priceTarget.value = 300
  }
}