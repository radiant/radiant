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
// Apply moves immediately, then persist one at a time. If a request fails,
// undo the speculative moves and replay those still in the queue.
export default class extends Controller {
  static values = { url: String, ordered: Boolean, error: String, collapseImage: String }

  connect() {
    this.moves = []
  }

  start(event) {
    const handle = event.target.closest?.(".page-drag-handle")
    if (!handle) return
    const row = handle.closest("tr.page")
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
    this.marked = drop.placement === "after" ? this.branchOf(drop.target).findLast(row => !row.hidden) : drop.target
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
    this.enqueue(row, target, placement)
  }

  end() {
    this.clearMarker()
    this.branch?.forEach(row => row.classList.remove("dragging"))
    this.dragged = this.branch = null
    queueMicrotask(() => this.refresh())
  }

  submit(event) {
    const form = event.target.closest("form[data-reorder-direction]")
    if (!form) return
    event.preventDefault()
    const row = form.closest("tr.page")
    const direction = form.dataset.reorderDirection
    const siblings = this.siblingsOf(row.dataset.parentId)
    const index = siblings.indexOf(row)
    const sibling = direction === "up" ? siblings[index - 1] : siblings[index + 1]
    if (!sibling) return
    this.enqueue(row, sibling, direction === "up" ? "before" : "after")
    row.querySelector(`form[data-reorder-direction=${direction}] button:not([disabled])`)?.focus()
  }

  // private

  enqueue(row, target, placement) {
    const parentId = placement === "into" ? this.pageId(target) : target.dataset.parentId
    const move = { row, target, placement, parentId }
    move.undo = this.apply(move)
    this.moves.push(move)
    if (this.refreshing) this.needsRefresh = true
    if (this.moves.length === 1) this.persist()
  }

  async persist() {
    while (this.moves.length) {
      const move = this.moves[0]
      try {
        await this.send(move.row, move.params)
        this.moves.shift()
        this.needsRefresh ||= move.crossParent
      } catch (error) {
        this.moves.slice().reverse().forEach(pending => pending.undo())
        this.moves.shift()
        this.moves = this.moves.filter(pending => {
          pending.undo = this.apply(pending)
          return pending.undo
        })
        if (this.dragged) {
          this.branch.forEach(row => row.classList.remove("dragging"))
          this.branch = this.branchOf(this.dragged)
          this.branch.forEach(row => row.classList.add("dragging"))
          this.clearMarker()
        }
        this.showError(error instanceof TypeError ? this.errorValue : error.message)
        this.needsRefresh = true
      }
    }
    this.refresh()
  }

  apply(move) {
    const { row, target, placement, parentId } = move
    const branch = this.branchOf(row)
    if (branch.includes(target) || (placement !== "into" && target.dataset.parentId !== parentId)) return

    const oldParentId = row.dataset.parentId
    move.crossParent = parentId !== oldParentId
    move.params = { parent_id: parentId }
    if (placement !== "into") move.params[placement] = this.pageId(target)

    const anchor = branch.at(-1).nextElementSibling
    const body = row.parentElement
    const destination = placement === "into" ? target : document.getElementById(`page_${parentId}`)
    const wasCollapsed = destination.classList.contains("children_hidden")
    const openDestination = placement === "into" && (wasCollapsed || destination.classList.contains("no_children"))
    const insertAfter = this.branchOf(target).findLast(child => !branch.includes(child))
    const destinationRows = openDestination ? this.branchOf(destination).slice(1) : []
    const expander = openDestination ? destination.querySelector(".expander") : null
    const previousImage = expander?.getAttribute("src")
    const hidden = [...branch, ...destinationRows].map(row => [row, row.hidden])

    if (openDestination) {
      // Use the tree's usual visibility rules for any children already loaded.
      if (wasCollapsed) {
        for (const child of destinationRows) {
          const parent = document.getElementById(`page_${child.dataset.parentId}`)
          child.hidden = parent !== destination && (parent.hidden || !parent.classList.contains("children_visible"))
        }
      }
      destination.classList.remove("children_hidden", "no_children")
      destination.classList.add("children_visible")
      expander?.setAttribute("aria-expanded", "true")
      expander?.setAttribute("src", this.collapseImageValue)
    }

    const offset = this.level(destination) + 1 - this.level(row)
    this.indent(branch, offset)
    if (placement === "before") target.before(...branch)
    else insertAfter.after(...branch)
    row.dataset.parentId = parentId
    for (const child of branch) {
      const parent = document.getElementById(`page_${child.dataset.parentId}`)
      child.hidden = parent.hidden || parent.classList.contains("children_hidden")
    }
    this.updateButtons(oldParentId)
    this.updateButtons(parentId)

    return () => {
      anchor ? anchor.before(...branch) : body.append(...branch)
      this.indent(branch, -offset)
      row.dataset.parentId = oldParentId
      if (openDestination) {
        destination.classList.remove("children_visible")
        destination.classList.add(wasCollapsed ? "children_hidden" : "no_children")
        expander?.setAttribute("aria-expanded", "false")
        if (expander) expander.setAttribute("src", previousImage)
      }
      hidden.forEach(([row, wasHidden]) => { row.hidden = wasHidden })
      this.updateButtons(oldParentId)
      this.updateButtons(parentId)
    }
  }

  indent(branch, offset) {
    if (!offset) return
    branch.forEach(row => {
      const level = this.level(row)
      row.classList.replace(`level_${level}`, `level_${level + offset}`)
      const name = row.querySelector("td.name")
      if (name) name.style.paddingLeft = `${parseInt(name.style.paddingLeft, 10) + offset * 23}px`
    })
  }

  // Once the queue drains, refresh server-rendered paths, expanders, and
  // children that weren't loaded when a cross-parent move was made.
  async refresh() {
    if (!this.needsRefresh || this.refreshing || this.dragged || this.moves.length) return
    this.refreshing = true
    this.needsRefresh = false
    try {
      const expanded = this.expansionCookie()
      const response = await fetch(window.location.href, {
        cache: "no-store",
        headers: { Accept: "text/html" }
      })
      if (!response.ok) throw new Error()
      const document = new DOMParser().parseFromString(await response.text(), "text/html")
      const body = document.querySelector("#pages tbody")
      if (!body) throw new Error()
      if (this.moves.length || this.dragged || this.needsRefresh || expanded !== this.expansionCookie()) {
        this.needsRefresh = true
      } else {
        this.element.tBodies[0].replaceWith(body)
      }
    } catch {
      this.showError(this.errorValue)
    } finally {
      this.refreshing = false
    }
    if (this.needsRefresh) this.refresh()
  }

  expansionCookie() {
    return document.cookie.match(/(?:^|;\s*)expanded_rows=([^;]*)/)?.[1]
  }

  showError(message) {
    let flash = document.getElementById("error")
    if (!flash) {
      flash = document.createElement("div")
      flash.id = "error"
      flash.setAttribute("role", "alert")
      document.getElementById("content").before(flash)
    }
    const paragraph = document.createElement("p")
    paragraph.textContent = message
    flash.replaceChildren(paragraph)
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
    if (!response.ok) {
      const message = response.status === 422 ? await response.text() : ""
      throw new Error(message || this.errorValue)
    }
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
