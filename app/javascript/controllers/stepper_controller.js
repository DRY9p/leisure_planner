import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input"]

  step(e) {
    const input = this.inputTarget
    const min  = input.min !== "" ? +input.min : 0
    const max  = input.max !== "" ? +input.max : Infinity
    const step = input.step !== "" && +input.step > 0 ? +input.step : 1
    const cur  = parseInt(input.value, 10)
    const base = Number.isNaN(cur) ? min : cur

    let next = base + e.params.delta
    next = min + Math.round((next - min) / step) * step
    input.value = Math.min(max, Math.max(min, next))
    input.dispatchEvent(new Event("input", { bubbles: true }))
  }
}