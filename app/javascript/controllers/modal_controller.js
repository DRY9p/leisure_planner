import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    if (this.element.open) return
    if (typeof this.element.showModal === "function") {
      this.element.showModal()
    } else {
      this.element.setAttribute("open", "")
    }
  }

  close() {
    this.element.close ? this.element.close() : this.element.removeAttribute("open")
  }

  backdrop(e) {
    if (e.target === this.element) this.close()
  }

  cleanup() {
    this.element.closest("turbo-frame")?.replaceChildren()
  }

  closeSoon() { 
    setTimeout(() => this.close(), 0) 
  } // даём нативной отправке формы стартовать
}