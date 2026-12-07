import { Controller } from "@hotwired/stimulus"
export default class extends Controller {
  static targets = ["input"]
  step(e) {
    const input = this.inputTarget
    const min = +input.min || 15, max = +input.max || 480
    input.value = Math.min(max, Math.max(min, (parseInt(input.value) || 60) + e.params.delta))
    input.dispatchEvent(new Event("input", { bubbles: true }))
  }
}