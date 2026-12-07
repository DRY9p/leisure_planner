import { Controller } from "@hotwired/stimulus"
export default class extends Controller {
  static targets = ["input"]
  submit() { clearTimeout(this.timer); this.timer = setTimeout(() => this.element.requestSubmit(), 200) }
  disconnect() { clearTimeout(this.timer) }
}