import { Controller } from "@hotwired/stimulus"
export default class extends Controller {
  navigate(e) {
    const deltas = { ArrowLeft: -1, ArrowRight: 1, ArrowUp: -7, ArrowDown: 7 }
    if (!(e.key in deltas)) return
    const cell = e.target.closest("[data-date]")
    if (!cell) return
    e.preventDefault()
    const d = new Date(cell.dataset.date + "T00:00:00")
    d.setDate(d.getDate() + deltas[e.key])
    const iso = d.toISOString().slice(0, 10)
    this.element.querySelector(`[data-date="${iso}"]`)?.focus()
  }
}