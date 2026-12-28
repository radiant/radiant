import { Controller } from "@hotwired/stimulus"

// Tab control for page parts. Automatically creates tabs from page targets.
// Usage:
//   <div data-controller="tab-control"
//        data-tab-control-remove-label-value="Remove Tab"
//        data-tab-control-remove-image-value="/assets/admin/tab_close.png"
//        data-tab-control-confirm-value="Remove the part “%{name}”?">
//     <div class="tabs" data-tab-control-target="tabs">
//       <div data-tab-control-target="toolbar">...</div>
//     </div>
//     <div class="pages">
//       <div data-tab-control-target="page" data-caption="body">...</div>
//       <div data-tab-control-target="page" data-caption="extended">...</div>
//     </div>
//   </div>
// Each tab has a button to remove its part. A part with a "delete_input" field
// is only marked, and goes when the page is saved.
export default class extends Controller {
  static targets = ["tabs", "toolbar", "page"]
  static values = {
    selectedIndex: { type: Number, default: 0 },
    removeLabel: String,
    removeImage: String,
    confirm: String
  }

  connect() {
    this.rebuildTabs()
  }

  pageTargetConnected() {
    this.rebuildTabs()
    // Select the last tab (newly added part)
    if (this.pageTargets.length > 0) {
      this.select(this.pageTargets.length - 1)
    }
  }

  rebuildTabs() {
    // Remove existing tab links (not toolbar)
    this.tabsTarget.querySelectorAll(".tab").forEach(t => t.remove())

    const toolbar = this.hasToolbarTarget ? this.toolbarTarget : null
    this.pageTargets.forEach((page, index) => {
      const caption = page.getAttribute("data-caption") || `Part ${index + 1}`
      const tab = document.createElement("a")
      tab.className = "tab" + (index === this.selectedIndexValue ? " here" : "")
      tab.href = "#"
      const name = document.createElement("span")
      name.textContent = caption
      tab.append(name)
      if (this.removeImageValue) tab.append(this.removeButton(page, caption))
      tab.addEventListener("click", (e) => {
        e.preventDefault()
        this.select(index)
      })

      if (toolbar) {
        this.tabsTarget.insertBefore(tab, toolbar)
      } else {
        this.tabsTarget.appendChild(tab)
      }

      page.style.display = (index === this.selectedIndexValue) ? "" : "none"
    })
  }

  select(index) {
    this.selectedIndexValue = index
    const tabs = this.tabsTarget.querySelectorAll(".tab")
    tabs.forEach((tab, i) => {
      tab.classList.toggle("here", i === index)
    })
    this.pageTargets.forEach((page, i) => {
      page.style.display = (i === index) ? "" : "none"
    })
  }

  remove(page, caption) {
    if (!confirm(this.confirmValue.replace("%{name}", caption))) return

    const index = this.pageTargets.indexOf(page)
    const destroyInput = page.querySelector(".delete_input")
    if (destroyInput) destroyInput.value = "1"
    page.style.display = "none"
    page.removeAttribute("data-tab-control-target")

    // Stay on the same part, or go to the one before if it was this one.
    const selected = this.selectedIndexValue
    const next = index <= selected ? Math.max(0, selected - 1) : selected
    this.selectedIndexValue = next
    this.rebuildTabs()
    this.tabsTarget.querySelectorAll(".tab")[next]?.focus()
  }

  // An image in the tab's link that works as a button.
  removeButton(page, caption) {
    const button = document.createElement("img")
    button.src = this.removeImageValue
    button.className = "close"
    button.alt = `${this.removeLabelValue}: ${caption}`
    button.title = this.removeLabelValue
    button.tabIndex = 0
    button.setAttribute("role", "button")
    const remove = (event) => {
      if (event.type === "keydown" && event.key !== "Enter" && event.key !== " ") return
      event.preventDefault()
      event.stopPropagation()
      this.remove(page, caption)
    }
    button.addEventListener("click", remove)
    button.addEventListener("keydown", remove)
    return button
  }
}
