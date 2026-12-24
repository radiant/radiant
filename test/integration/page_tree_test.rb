require "test_helper"

# The server side of the page tree's expand and collapse (#463). The
# Stimulus tree controller hides and shows rows in the browser; these check
# what it relies on: the table's settings, the expander, which rows the
# expanded_rows cookie renders, and the children it fetches.
class PageTreeTest < ActionDispatch::IntegrationTest
  setup do
    login_as :existing
  end

  def row(page) = css_select("tr#page_#{pages(page).id}").first

  # The children action answers bare table rows. Rails 8 tests read pages
  # with an HTML5 parser, which drops rows outside a table, so read them
  # inside one.
  def document_root_element
    return super unless response.body.lstrip.start_with?("<tr")

    Rails::Dom::Testing.html_document_fragment.parse("<table>#{response.body}</table>")
  end

  test "the tree is wired to the tree controller" do
    get admin_pages_path
    table = css_select("table#pages").first
    assert_includes table["data-controller"].split, "tree"
    assert_equal "/admin/pages/ID/children.js", table["data-tree-children-url-value"]
    assert_equal "/admin", table["data-tree-cookie-path-value"]
    assert_equal %w[click->tree#toggle keydown->tree#keydown], table["data-action"].split.grep(/->tree#/)
    assert_match %r{/admin/expand.*\.png\z}, table["data-tree-expand-image-value"]
    assert_match %r{/admin/collapse.*\.png\z}, table["data-tree-collapse-image-value"]
  end

  test "the homepage is expanded and its collapsed children have an expander" do
    get admin_pages_path
    assert_includes row(:home)["class"], "children_visible"
    assert_empty css_select("tr#page_#{pages(:home).id} img.expander"), "the homepage has no expander"
    assert_includes row(:parent)["class"], "children_hidden"
    assert_nil row(:child), "a collapsed branch's children aren't rendered"
    expander = css_select("tr#page_#{pages(:parent).id} img.expander").first
    assert_equal ["button", "0", "false"], %w[role tabindex aria-expanded].map { expander[_1] }
    assert_match %r{/admin/expand}, expander["src"]
    assert_includes row(:childless)["class"], "no_children"
    assert_empty css_select("tr#page_#{pages(:childless).id} img.expander")
  end

  test "rows in the expanded_rows cookie are rendered open" do
    cookies[:expanded_rows] = [pages(:parent).id, pages(:child).id].join(",")
    get admin_pages_path
    assert_includes row(:parent)["class"], "children_visible"
    assert_equal "true", css_select("tr#page_#{pages(:parent).id} img.expander").first["aria-expanded"]
    assert_includes row(:child)["class"], "level_2"
    assert_includes row(:grandchild)["class"], "level_3"
    assert_includes row(:grandchild)["class"], "children_hidden"
    assert_nil row(:great_grandchild)
  end

  test "a branch's children are fetched one level down" do
    get admin_page_children_path(pages(:parent), format: :js, level: 1), xhr: true
    assert_response :success
    assert_equal "text/html", response.media_type
    assert_includes row(:child)["class"], "level_2"
    assert_nil css_select("tr#page_#{pages(:home).id}").first
    assert_equal pages(:parent).children.map { "page_#{_1.id}" }, css_select("tr.page.level_2").map { _1["id"] }
  end

  test "fetched children follow the expanded_rows cookie too" do
    cookies[:expanded_rows] = pages(:child).id.to_s
    get admin_page_children_path(pages(:parent), format: :js, level: 1), xhr: true
    assert_includes row(:child)["class"], "children_visible"
    assert_includes row(:grandchild)["class"], "level_3"
  end
end
