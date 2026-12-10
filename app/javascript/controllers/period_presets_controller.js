import { Controller } from "@hotwired/stimulus"
export default class extends Controller {
  static targets = ["from", "to"]
  set(e) {
    this.fromTarget.value = e.params.from
    this.toTarget.value = e.params.to
  }
}