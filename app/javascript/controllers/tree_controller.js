import { Controller } from "@hotwired/stimulus"

// Expands and collapses branches of the page tree (the sitemap on the
// admin pages index). Replaces the Prototype SiteMapBehavior that was
// removed in the move to Stimulus.
//
// Each row is a <tr class="page level_N children_visible|children_hidden|no_children"
// id="page_ID">, and its descendants are the rows after it with a higher
// level. Clicking a row's expander (or pressing Enter or Space on it) hides
// or shows them. Children the server didn't render yet are fetched from
// childrenUrl, with ID replaced by the page's id. Open rows are remembered
// in the expanded_rows cookie, which Admin::NodeHelper reads to decide what
// to render expanded.
//
// Usage:
//   <table data-controller="tree"
//          data-tree-children-url-value="/admin/pages/ID/children.js"
//          data-tree-expand-image-value="..." data-tree-collapse-image-value="..."
//          data-action="click->tree#toggle keydown->tree#keydown">
export default class extends Controller {
  static values = {
    childrenUrl: String,
    cookiePath: { type: String, default: "/admin" },
    expandImage: String,
    collapseImage: String
  }

  connect() {
    this.loading = new Set()
  }

  toggle(event) {
    const expander = event.target.closest("img.expander")
    if (!expander || !this.element.contains(expander)) return
    event.preventDefault()
    const row = expander.closest("tr")
    if (!row || row.classList.contains("no_children") || this.loading.has(row.id)) return
    if (this.isExpanded(row)) {
      this.hideBranch(row)
    } else {
      this.showBranch(row)
    }
  }

  keydown(event) {
    if (event.key === "Enter" || event.key === " ") this.toggle(event)
  }

  // private

  hideBranch(parent) {
    const level = this.level(parent)
    for (let row = parent.nextElementSibling; this.isRow(row) && this.level(row) > level; row = row.nextElementSibling) {
      row.hidden = true
    }
    this.setExpanded(parent, false)
  }

  // Shows the rows below the parent, except those inside a branch that is
  // itself collapsed. Fetches the children if none were rendered.
  showBranch(parent) {
    const level = this.level(parent)
    const expandLevels = [level + 1]
    let found = false
    for (let row = parent.nextElementSibling; this.isRow(row); row = row.nextElementSibling) {
      const current = this.level(row)
      if (current <= level) break
      found = true
      while (current < expandLevels[expandLevels.length - 1]) expandLevels.pop()
      if (expandLevels.includes(current)) {
        row.hidden = false
        if (this.isExpanded(row)) expandLevels.push(current + 1)
      }
    }
    this.setExpanded(parent, true)
    if (!found) this.fetchChildren(parent)
  }

  async fetchChildren(parent) {
    const id = this.pageId(parent)
    const spinner = document.getElementById(`busy_${id}`)
    const url = new URL(this.childrenUrlValue.replace("ID", id), window.location.href)
    url.searchParams.set("level", this.level(parent))
    this.loading.add(parent.id)
    if (spinner) spinner.style.display = ""
    try {
      const response = await fetch(url, {
        headers: { "X-Requested-With": "XMLHttpRequest", "Accept": "text/html" },
        credentials: "same-origin"
      })
      if (!response.ok) throw new Error(`${response.status} ${response.statusText}`)
      parent.insertAdjacentHTML("afterend", await response.text())
    } catch (error) {
      console.error("Couldn't load the page's children", error)
      this.setExpanded(parent, false)
    } finally {
      this.loading.delete(parent.id)
      if (spinner) spinner.style.display = "none"
    }
  }

  setExpanded(row, expanded) {
    row.classList.toggle("children_visible", expanded)
    row.classList.toggle("children_hidden", !expanded)
    const expander = row.querySelector("img.expander")
    if (expander) {
      const src = expanded ? this.collapseImageValue : this.expandImageValue
      if (src) expander.src = src
      expander.setAttribute("aria-expanded", String(expanded))
    }
    this.remember(this.pageId(row), expanded)
  }

  remember(id, expanded) {
    const rows = new Set(this.expandedRows())
    expanded ? rows.add(String(id)) : rows.delete(String(id))
    document.cookie = `expanded_rows=${encodeURIComponent([...rows].join(","))}; path=${this.cookiePathValue}; SameSite=Lax`
  }

  expandedRows() {
    const match = document.cookie.match(/(?:^|;\s*)expanded_rows=([^;]*)/)
    return match ? decodeURIComponent(match[1]).split(",").filter(id => /^\d+$/.test(id)) : []
  }

  isExpanded(row) {
    return row.classList.contains("children_visible")
  }

  isRow(element) {
    return element?.tagName === "TR" && element.classList.contains("page")
  }

  level(row) {
    const match = row.className.match(/\blevel_(\d+)\b/)
    return match ? Number(match[1]) : 0
  }

  pageId(row) {
    return Number(row.id.replace("page_", ""))
  }
}
