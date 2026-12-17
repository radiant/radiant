import { Controller } from "@hotwired/stimulus"

// Reorders pages among their siblings in the admin page tree (#471), by
// dragging a row or with its Move Up and Move Down buttons. Works with the
// tree controller on the same table: rows are <tr class="page level_N"
// id="page_ID" data-parent-id="PARENT">, and a page's branch is the rows
// after it with a higher level, which move with it.
//
// Dragging uses the browser's own drag and drop. A page can be dropped
// before or after a sibling, never into another parent. The buttons are
// forms that work without JavaScript; here they're sent in the background
// so the tree keeps its place. The page moves at once, and goes back if the
// server refuses.
//
// Usage:
//   <table data-controller="tree reorder"
//          data-reorder-url-value="/admin/pages/ID/position"
//          data-action="dragstart->reorder#start dragover->reorder#over
//                       drop->reorder#drop dragend->reorder#end
//                       submit->reorder#submit">
export default class extends Controller {
  static values = { url: String }

  start(event) {
    const row = event.target.closest?.("tr.page[draggable=true]")
    if (!row || event.target.closest("form")) return
    this.dragged = row
    this.branch = this.branchOf(row)
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", row.id)
    this.branch.forEach(r => r.classList.add("dragging"))
  }

  over(event) {
    const target = this.dropTarget(event)
    this.clearMarker()
    if (!target) return
    event.preventDefault()
    event.dataTransfer.dropEffect = "move"
    this.placement = this.placementFor(event, target)
    this.marked = target
    target.classList.add(this.placement === "before" ? "drop_before" : "drop_after")
  }

  drop(event) {
    const target = this.dropTarget(event)
    if (!target) return
    event.preventDefault()
    const placement = this.placementFor(event, target)
    const row = this.dragged
    this.end()
    this.move(row, target, placement, { [placement]: this.pageId(target) })
  }

  end() {
    this.clearMarker()
    this.branch?.forEach(r => r.classList.remove("dragging"))
    this.dragged = this.branch = null
  }

  submit(event) {
    const form = event.target.closest("form[data-reorder-direction]")
    if (!form) return
    event.preventDefault()
    const row = form.closest("tr.page")
    const direction = form.dataset.reorderDirection
    const sibling = direction === "up" ? this.previousSibling(row) : this.nextSibling(row)
    if (!sibling) return
    this.move(row, sibling, direction === "up" ? "before" : "after", { position: direction }, direction)
  }

  // private

  async move(row, target, placement, params, refocus) {
    const branch = this.branchOf(row)
    const anchor = branch[branch.length - 1].nextElementSibling
    const parent = row.parentElement
    if (placement === "before") {
      target.before(...branch)
    } else {
      this.branchOf(target).at(-1).after(...branch)
    }
    this.updateButtons(row.dataset.parentId)
    if (refocus) row.querySelector(`form[data-reorder-direction=${refocus}] button:not([disabled])`)?.focus()

    try {
      const body = new FormData()
      Object.entries(params).forEach(([key, value]) => body.append(key, value))
      const response = await fetch(this.urlValue.replace("ID", this.pageId(row)), {
        method: "PATCH",
        body,
        credentials: "same-origin",
        headers: { "X-Requested-With": "XMLHttpRequest", "X-CSRF-Token": this.csrfToken() }
      })
      if (!response.ok) throw new Error(await response.text() || response.statusText)
    } catch (error) {
      anchor ? anchor.before(...branch) : parent.append(...branch)
      this.updateButtons(row.dataset.parentId)
      window.alert(error.message)
    }
  }

  // A row the dragged page can be dropped next to: a sibling outside its
  // own branch.
  dropTarget(event) {
    if (!this.dragged) return
    const target = event.target.closest?.("tr.page")
    if (!target || this.branch.includes(target)) return
    return target.dataset.parentId === this.dragged.dataset.parentId ? target : null
  }

  placementFor(event, target) {
    const box = target.getBoundingClientRect()
    return event.clientY < box.top + box.height / 2 ? "before" : "after"
  }

  clearMarker() {
    this.marked?.classList.remove("drop_before", "drop_after")
    this.marked = null
  }

  // Disables Move Up on the first of a parent's children and Move Down on
  // the last.
  updateButtons(parentId) {
    const siblings = this.siblingsOf(parentId)
    siblings.forEach((row, i) => {
      const up = row.querySelector("form[data-reorder-direction=up] button")
      const down = row.querySelector("form[data-reorder-direction=down] button")
      if (up) up.disabled = i === 0
      if (down) down.disabled = i === siblings.length - 1
    })
  }

  siblingsOf(parentId) {
    return [...this.element.querySelectorAll("tr.page")].filter(r => r.dataset.parentId === parentId)
  }

  previousSibling(row) {
    const siblings = this.siblingsOf(row.dataset.parentId)
    return siblings[siblings.indexOf(row) - 1]
  }

  nextSibling(row) {
    const siblings = this.siblingsOf(row.dataset.parentId)
    return siblings[siblings.indexOf(row) + 1]
  }

  branchOf(row) {
    const level = this.level(row)
    const rows = [row]
    for (let r = row.nextElementSibling; r?.classList.contains("page") && this.level(r) > level; r = r.nextElementSibling) {
      rows.push(r)
    }
    return rows
  }

  level(row) {
    const match = row.className.match(/\blevel_(\d+)\b/)
    return match ? Number(match[1]) : 0
  }

  pageId(row) {
    return row.id.replace("page_", "")
  }

  csrfToken() {
    return document.querySelector("meta[name=csrf-token]")?.content || ""
  }
}
