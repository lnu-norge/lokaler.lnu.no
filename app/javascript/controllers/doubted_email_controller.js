import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="doubted-email"
//
// When the server doubts an e-mail address (DNS says its domain takes no
// mail), the form comes back with the send button disabled and a speech
// bubble explaining why. As soon as the address is edited, that no longer
// applies: the button is enabled and the bubble hidden, so the new address
// can be sent. Typing the doubted address back in brings both back.
export default class extends Controller {
  static targets = ["submit", "bubble"]
  static values = { address: String }

  reconsider({ target }) {
    if (!this.hasBubbleTarget || target.type !== "email") return

    const stillDoubted = target.value.trim().toLowerCase() === this.addressValue
    this.bubbleTarget.classList.toggle("hidden", !stillDoubted)
    this.submitTarget.disabled = stillDoubted
  }
}
