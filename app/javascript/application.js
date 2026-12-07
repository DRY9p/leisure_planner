import "@hotwired/turbo-rails"
import "controllers"

Turbo.setConfirmMethod((message) => new Promise((resolve) => {
  const dialog = document.getElementById("confirm-template").content.firstElementChild.cloneNode(true)
  dialog.querySelector("[data-confirm-message]").textContent = message // textContent — безопасно
  document.body.appendChild(dialog)
  dialog.showModal()
  dialog.addEventListener("close", () => { resolve(dialog.returnValue === "ok"); dialog.remove() }, { once: true })
  dialog.querySelector("[data-cancel]").addEventListener("click", () => dialog.close("cancel"))
  dialog.querySelector("[data-ok]").addEventListener("click", () => dialog.close("ok"))
}))
Turbo.StreamActions.navigate = function () {
  const url = this.getAttribute("target")
  if (url) Turbo.visit(url)
}