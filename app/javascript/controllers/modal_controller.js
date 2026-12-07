import { Controller } from "@hotwired/stimulus"
export default class extends Controller {
  connect() { this.element.showModal() }
  close() { this.element.close() }
  backdrop(e) { if (e.target === this.element) this.close() }
  cleanup() { this.element.closest("turbo-frame")?.replaceChildren() }
}