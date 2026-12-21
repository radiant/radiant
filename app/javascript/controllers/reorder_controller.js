import { Controller } from "@hotwired/stimulus"

// Moves pages in the admin page tree (#471), by dragging a handle or with its
// Move Up and Move Down buttons. Works with the tree controller on the same
// table: rows are <tr class="page level_N" id="page_ID"
// data-parent-id="PARENT">, and a page's branch is the rows after it with a
// higher level, which move with it.
//
// Dragging uses the browser's own drag and drop. Dropped on the middle of
// another page's row, a page moves under it. While the tree is listed by
// position (the ordered value), dropping on the top or bottom of a row puts
// it before or after that page, under that page's parent. A page can't be
// dropped into its own branch.
//
// Moves among siblings, and the buttons, which are forms that work without
// JavaScript, are sent in the background so the tree keeps its place: the
// page moves at once, and goes back if the server refuses. A move to
// another parent reloads the tree, which opens the new parent and shows the
// page's new address.
//
// Usage:
//   <table data-controller="tree reorder"
//          data-reorder-url-value="/admin/pages/ID/position"
//          data-reorder-ordered-value="true"
//          data-action="dragstart->reorder#start dragover->reorder#over
//                       drop->reorder#drop dragend->reorder#end
//                       submit->reorder#submit">
export default class extends Controller {
  static values = { url: String, ordered: Boolean }

  start(event) {
    const handle = event.target.closest?.(".page-drag-handle")
    if (!handle) return
    const row = handle.closest("tr.page")
    if (this.pending) {
      event.preventDefault()
      return
    }
    this.dragged = row
    this.branch = this.branchOf(row)
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", row.id)
    this.branch.forEach(r => r.classList.add("dragging"))
  }

  over(event) {
    const drop = this.dropAt(event)
    this.clearMarker()
    if (!drop) return
    event.preventDefault()
    event.dataTransfer.dropEffect = "move"
    this.marked = drop.placement === "after" ? this.branchOf(drop.target).at(-1) : drop.target
    this.marked.classList.add(`drop_${drop.placement}`)
  }

  leave(event) {
    if (!this.element.contains(event.relatedTarget)) this.clearMarker()
  }

  drop(event) {
    const drop = this.dropAt(event)
    if (!drop) return
    event.preventDefault()
    const { target, placement } = drop
    const row = this.dragged
    this.end()
    if (placement === "into") {
      this.moveTo(row, { parent_id: this.pageId(target) })
    } else if (target.dataset.parentId !== row.dataset.parentId) {
      this.moveTo(row, { parent_id: target.dataset.parentId, [placement]: this.pageId(target) })
    } else {
      this.move(row, target, placement, { [placement]: this.pageId(target) })
    }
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
    if (this.pending) return
    const row = form.closest("tr.page")
    const direction = form.dataset.reorderDirection
    const sibling = direction === "up" ? this.previousSibling(row) : this.nextSibling(row)
    if (!sibling) return
    this.move(row, sibling, direction === "up" ? "before" : "after", { position: direction }, direction)
  }

  // private

  // Moves a page under another parent. The server answers with the page's
  // new address, which the reloaded tree shows.
  async moveTo(row, params) {
    this.pending = true
    this.branchOf(row).forEach(r => r.classList.add("moving"))
    try {
      await this.send(row, params)
      window.location.reload()
    } catch (error) {
      this.branchOf(row).forEach(r => r.classList.remove("moving"))
      window.alert(error.message)
    } finally {
      this.pending = false
    }
  }

  async move(row, target, placement, params, refocus) {
    this.pending = true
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
      await this.send(row, params)
    } catch (error) {
      anchor ? anchor.before(...branch) : parent.append(...branch)
      this.updateButtons(row.dataset.parentId)
      window.alert(error.message)
    } finally {
      this.pending = false
    }
  }

  async send(row, params) {
    const body = new FormData()
    Object.entries(params).forEach(([key, value]) => body.append(key, value))
    const response = await fetch(this.urlValue.replace("ID", this.pageId(row)), {
      method: "PATCH",
      body,
      credentials: "same-origin",
      headers: { "X-Requested-With": "XMLHttpRequest", "X-CSRF-Token": this.csrfToken() }
    })
    if (!response.ok) throw new Error(await response.text() || response.statusText)
  }

  // Where the dragged page would go: { target, placement } with placement
  // before, after or into, or nothing if it can't be dropped here. Not in
  // its own branch, not into its own parent (it's already there), and not
  // beside the homepage.
  dropAt(event) {
    if (!this.dragged) return
    const target = event.target.closest?.("tr.page")
    if (!target || this.branch.includes(target)) return
    const placement = this.placementFor(event, target)
    if (placement === "into") {
      return this.pageId(target) === this.dragged.dataset.parentId ? null : { target, placement }
    }
    return { target, placement }
  }

  // The top and bottom quarters of a row are before and after it, while the
  // tree is listed by position and the row isn't the homepage; the rest is
  // into it.
  placementFor(event, target) {
    if (!this.orderedValue || this.level(target) === 0) return "into"
    const box = target.getBoundingClientRect()
    const y = (event.clientY - box.top) / box.height
    return y < 0.25 ? "before" : y > 0.75 ? "after" : "into"
  }

  clearMarker() {
    this.marked?.classList.remove("drop_before", "drop_after", "drop_into")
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
