import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static classes = [ "rising" ]
  static values = { writing: Boolean }

  connect() {
    if (!this.writingValue) this.element.classList.add(this.risingClass)
  }
}
