require "test_helper"

# Reordering pages among their siblings from the admin page tree (#471):
# the position endpoint the Move Up and Move Down buttons and drag and drop
# use, and the rows that offer them. The reorder Stimulus controller moves
# the rows in the browser.
class PageReorderTest < ActionDispatch::IntegrationTest
  setup do
    login_as :existing
    @parent = pages(:parent)
  end

  teardown do
    Radiant::Config.where(key: "defaults.page.child_order").delete_all
    Radiant::Config.initialize_cache
  end

  def order = @parent.children.reorder(:position).pluck(:slug)

  def move(page, xhr: true, **params)
    patch position_admin_page_path(pages(page)), params:, xhr:
  end

  def set_child_order(value)
    Radiant::Config.find_or_initialize_by(key: "defaults.page.child_order").update!(value: value)
    Radiant::Config.initialize_cache
  end

  test "moving a page up and down among its siblings" do
    assert_equal %w[child child-2 child-3], order
    move :child_2, position: "up"
    assert_response :no_content
    assert_equal %w[child-2 child child-3], order
    move :child_2, position: "down"
    assert_equal %w[child child-2 child-3], order
    move :child, position: "last"
    assert_equal %w[child-2 child-3 child], order
    move :child, position: "first"
    assert_equal %w[child child-2 child-3], order
  end

  test "moving the first page up or the last down changes nothing" do
    move :child, position: "up"
    assert_response :no_content
    move :child_3, position: "down"
    assert_response :no_content
    assert_equal %w[child child-2 child-3], order
  end

  test "dropping a page before or after a sibling" do
    move :child, after: pages(:child_3).id
    assert_equal %w[child-2 child-3 child], order
    move :child, before: pages(:child_2).id
    assert_equal %w[child child-2 child-3], order
  end

  test "a page can't be put next to a page with another parent" do
    move :child, before: pages(:first).id
    assert_response :unprocessable_entity
    assert_equal "That page can't be moved there.", response.body
    assert_equal pages(:parent).id, pages(:child).reload.parent_id
    assert_equal %w[child child-2 child-3], order
  end

  test "a page can't be put next to itself, and the homepage doesn't move" do
    move :child, before: pages(:child).id
    assert_response :unprocessable_entity
    move :home, position: "down"
    assert_response :unprocessable_entity
    move :child, position: "sideways"
    assert_response :unprocessable_entity
  end

  test "pages aren't reordered while the tree is listed by another order" do
    set_child_order "title"
    move :child_2, position: "up"
    assert_response :unprocessable_entity
    assert_equal %w[child child-2 child-3], order
  end

  test "without JavaScript the buttons go back to the tree" do
    move :child_2, xhr: false, position: "up"
    assert_redirected_to admin_pages_path
    assert_equal 303, response.status
    assert_equal %w[child-2 child child-3], order
    move :child, xhr: false, before: pages(:first).id
    assert_redirected_to admin_pages_path
    assert_equal "That page can't be moved there.", flash[:error]
  end

  test "the rows offer reordering, with the end buttons disabled" do
    cookies[:expanded_rows] = @parent.id.to_s
    get admin_pages_path
    assert_equal "/admin/pages/ID/position", css_select("table#pages").first["data-reorder-url-value"]
    assert_includes css_select("table#pages").first["data-controller"], "reorder"
    assert_equal "true", css_select("table#pages").first["data-reorder-ordered-value"]
    assert_empty css_select("tr#page_#{pages(:home).id} .page-drag-handle"), "the homepage doesn't move"
    assert_includes css_select("#page-drag-instructions").first.text, "edge of a sibling"
    assert_empty css_select("tr#page_#{pages(:home).id} button.move")
    rows = %i[child child_2 child_3].map { css_select("tr#page_#{pages(_1).id}").first }
    assert_equal ["true"] * 3, rows.map { _1.at_css(".page-drag-handle")["draggable"] }
    rows.each do |row|
      assert row.at_css("td.name .page-drag-handle + a img")
      assert_empty row.css("td.actions button.move")
    end
    assert_equal [@parent.id.to_s] * 3, rows.map { _1["data-parent-id"] }
    disabled = %i[child child_2 child_3].map do |page|
      %w[up down].map { css_select("tr#page_#{pages(page).id} form.move_#{_1} button").first.key?("disabled") }
    end
    assert_equal [[true, false], [false, false], [false, true]], disabled
    button = css_select("tr#page_#{pages(:child_2).id} form.move_up button").first
    assert_equal "Move Up: Child 2", button["aria-label"]
    assert_equal "up", css_select("tr#page_#{pages(:child_2).id} form.move_up input[name=position]").first["value"]
  end

  test "fetched children get the same drag handles and buttons" do
    get admin_page_children_path(@parent, format: :js, level: 1), xhr: true
    rows = Rails::Dom::Testing.html_document_fragment.parse("<table>#{response.body}</table>")
    assert_equal 3, rows.css(".page-drag-handle[draggable=true]").size
    assert_equal [true, false], %w[up down].map { rows.at_css("tr#page_#{pages(:child).id} form.move_#{_1} button").key?("disabled") }
    assert_equal [false, true], %w[up down].map { rows.at_css("tr#page_#{pages(:child_3).id} form.move_#{_1} button").key?("disabled") }
  end

  test "no reordering is offered while the tree is listed by another order" do
    set_child_order "title"
    cookies[:expanded_rows] = @parent.id.to_s
    get admin_pages_path
    assert_equal "false", css_select("table#pages").first["data-reorder-ordered-value"]
    assert_empty css_select("button.move")
    assert_includes css_select("#page-drag-instructions").first.text, "Sibling reordering is unavailable"
    assert_equal 1, css_select("tr#page_#{pages(:child).id} .page-drag-handle[draggable=true]").size, "pages can still be moved to another parent"
  end

  test "the admin layout carries the CSRF token" do
    ActionController::Base.allow_forgery_protection = true
    get admin_pages_path
    assert_equal 1, css_select("meta[name=csrf-token]").size
  ensure
    ActionController::Base.allow_forgery_protection = false
  end
end
