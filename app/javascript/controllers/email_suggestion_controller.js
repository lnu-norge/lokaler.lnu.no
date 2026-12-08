import { Controller } from "@hotwired/stimulus"
import { suggestEmail } from "../lib/email_suggestion"

// Connects to data-controller="email-suggestion"
//
// Shows "Mente du ola@gmail.com?" under an e-mail field once it is left with
// a domain that is a near miss of a common one. A click puts the suggestion
// in. It never stops the form: it is only a suggestion.
export default class extends Controller {
  static targets = ["line"]
  static values = { prompt: String }

  suggest({ target }) {
    if (!(target instanceof HTMLInputElement) || target.type !== "email") return

    const suggestion = suggestEmail(target.value)
    // Already showing this one: leave it alone, or a click that left the
    // field would land on a button that was just replaced.
    if (suggestion && this.lineTarget.dataset.suggestion === suggestion) return
    if (!suggestion) return this.#clear()

    this.lineTarget.dataset.suggestion = suggestion
    this.lineTarget.replaceChildren(...this.#prompt(target, suggestion))
    this.lineTarget.classList.remove("hidden")
  }

  #prompt(input, suggestion) {
    const [before, after] = this.promptValue.split("%{address}")
    const domainAt = suggestion.lastIndexOf("@") + 1
    const domain = Object.assign(document.createElement("strong"), { textContent: suggestion.slice(domainAt) })

    const button = document.createElement("button")
    button.type = "button"
    button.className = "underline text-lnu-pink"
    button.append(suggestion.slice(0, domainAt), domain)
    button.addEventListener("click", () => this.#take(input, suggestion))

    return [before, button, after]
  }

  #take(input, suggestion) {
    input.value = suggestion
    this.#clear()
    input.focus()
    // Tell whoever else listens that the address changed (doubted-email).
    input.dispatchEvent(new Event("input", { bubbles: true }))
  }

  #clear() {
    this.lineTarget.replaceChildren()
    delete this.lineTarget.dataset.suggestion
    this.lineTarget.classList.add("hidden")
  }
}
