import { Controller } from "@hotwired/stimulus"
export default class extends Controller {
  static targets = ["bar"]
  static values = { ttl: { type: Number, default: 5500 } }

  connect() {
    while (this.element.parentElement.children.length > 3) this.element.parentElement.firstElementChild.remove()
    this.remaining = this.ttlValue
    this.barTarget.style.animationDuration = `${this.ttlValue}ms`
    requestAnimationFrame(() => this.element.classList.add("in"))
    this.resume()
  }
  pause() { clearTimeout(this.timer); this.remaining -= Date.now() - this.started; this.barTarget.style.animationPlayState = "paused" }
  resume() { this.started = Date.now(); this.timer = setTimeout(() => this.dismiss(), Math.max(600, this.remaining)); this.barTarget.style.animationPlayState = "running" }
  dismiss() { clearTimeout(this.timer); this.element.classList.add("bye"); setTimeout(() => this.element.remove(), 280) }
  disconnect() { clearTimeout(this.timer) }
}