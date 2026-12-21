require "test_helper"

# Moving pages to another parent from the admin page tree (#471): the
# position endpoint with parent_id, which dropping a page on or beside a page
# under another parent uses, the Move page that does it without dragging,
# and the rows that offer it. The reorder Stimulus controller does the
# dragging in the browser.
class PageMoveTest < ActionDispatch::IntegrationTest
  setup do
    login_as :existing
  end

  teardown do
    Radiant::Config.where(key: "defaults.page.child_order").delete_all
    Radiant::Config.initialize_cache
  end

  def children(page) = pages(page).children.reorder(:position).pluck(:slug)

  def move(page, xhr: true, **params)
    patch position_admin_page_path(pages(page)), params:, xhr:
  end

  def set_child_order(value)
    Radiant::Config.find_or_initialize_by(key: "defaults.page.child_order").update!(value: value)
    Radiant::Config.initialize_cache
  end

  test "moving a page under another page puts it last there, with its branch" do
    old_url = pages(:child).url
    get old_url
    assert_response :ok

    move :child, parent_id: pages(:news).id
    assert_response :ok
    assert_equal "Child was moved. Its address is now /news/child/", response.body
    assert_equal "Child was moved. Its address is now /news/child/", flash[:notice]
    assert_equal %w[article article-2 child], children(:news)
    assert_equal %w[child-2 child-3], children(:parent)
    assert_equal pages(:child).id, pages(:grandchild).reload.parent_id
    assert_equal "/news/child/grandchild/great-grandchild/", pages(:great_grandchild).reload.url
    get old_url
    assert_response :not_found
    get "/news/child/"
    assert_response :ok
  end

  test "the new parent and the pages above it are opened in the tree" do
    cookies[:expanded_rows] = pages(:parent).id.to_s
    move :great_grandchild, parent_id: pages(:article).id
    cookie = Array(response.headers["Set-Cookie"]).join("\n")[/^expanded_rows=.*$/]
    assert_includes cookie, "path=/admin"
    expanded = CGI.unescape(cookie[/\Aexpanded_rows=([^;]*)/, 1]).split(",").map(&:to_i)
    assert_equal [pages(:parent), pages(:article), pages(:news), pages(:home)].map(&:id).sort, expanded.sort
  end

  test "a page can be dropped before or after a page under another parent" do
    move :child_2, parent_id: pages(:news).id, before: pages(:article_2).id
    assert_response :ok
    assert_equal %w[article child-2 article-2], children(:news)
    move :child_3, parent_id: pages(:news).id, after: pages(:article).id
    assert_equal %w[article child-3 child-2 article-2], children(:news)
    move :child, parent_id: pages(:news).id, position: "first"
    assert_equal %w[child article child-3 child-2 article-2], children(:news)
  end

  test "the page it's placed beside must be under the new parent" do
    move :child, parent_id: pages(:news).id, before: pages(:child_2).id
    assert_response :unprocessable_entity
    assert_equal "That page can't be moved there.", response.body
    move :child, parent_id: pages(:news).id, position: "up"
    assert_response :unprocessable_entity
    assert_equal pages(:parent).id, pages(:child).reload.parent_id
  end

  test "a page can't be moved into itself or a page below it" do
    move :child, parent_id: pages(:child).id
    assert_response :unprocessable_entity
    assert_equal "A page can't be moved into itself or a page below it.", response.body
    move :parent, parent_id: pages(:great_grandchild).id
    assert_equal "A page can't be moved into itself or a page below it.", response.body
    assert_equal pages(:home).id, pages(:parent).reload.parent_id
  end

  test "a page whose slug is taken under the new parent isn't moved" do
    pages(:news).children.create!(title: "Child", slug: "child", breadcrumb: "Child", status_id: 1)
    move :child, parent_id: pages(:news).id
    assert_response :unprocessable_entity
    assert_equal "News already has a page with the slug “child”. Change this page's slug first.", response.body
    assert_equal pages(:parent).id, pages(:child).reload.parent_id
  end

  test "a page type that limits its children is respected" do
    pages(:news).update_column(:allowed_children_cache, "ArchivePage")
    move :child, parent_id: pages(:news).id
    assert_response :unprocessable_entity
    assert_equal "News can't have a page of this type below it.", response.body
    pages(:news).update_column(:allowed_children_cache, "Page,ArchivePage")
    move :child, parent_id: pages(:news).id
    assert_response :ok
  end

  test "the homepage doesn't move, and the new parent must exist" do
    move :home, parent_id: pages(:news).id
    assert_response :unprocessable_entity
    move :child, parent_id: 0
    assert_response :unprocessable_entity
    assert_equal "That page can't be moved there.", response.body
  end

  test "choosing the page's own parent changes nothing" do
    move :child_2, parent_id: pages(:parent).id
    assert_response :no_content
    assert_equal %w[child child-2 child-3], children(:parent)
  end

  test "while the tree is listed by another order, pages move under a parent but aren't placed" do
    set_child_order "title"
    move :child, parent_id: pages(:news).id
    assert_response :ok
    assert_equal pages(:news).id, pages(:child).reload.parent_id
    move :child_2, parent_id: pages(:news).id, before: pages(:article).id
    assert_response :unprocessable_entity
    assert_equal pages(:parent).id, pages(:child_2).reload.parent_id
  end

  test "without JavaScript the move goes back to the tree with the new address" do
    move :child, xhr: false, parent_id: pages(:news).id
    assert_redirected_to admin_pages_path
    assert_equal 303, response.status
    assert_equal "Child was moved. Its address is now /news/child/", flash[:notice]
    move :news, xhr: false, parent_id: pages(:article).id
    assert_equal "A page can't be moved into itself or a page below it.", flash[:error]
  end

  test "the Move page lists every page but the page and those below it" do
    get move_admin_page_path(pages(:child))
    assert_response :success
    form = css_select("form#move_page").first
    assert_equal position_admin_page_path(pages(:child)), form["action"]
    assert_equal "patch", css_select("form#move_page input[name=_method]").first["value"]
    options = css_select("select[name=parent_id] option")
    ids = options.map { _1["value"].to_i }
    assert_includes ids, pages(:news).id
    assert_includes ids, pages(:child_2).id
    assert_not_includes ids, pages(:child).id
    assert_not_includes ids, pages(:grandchild).id
    assert_equal pages(:home).id, ids.first
    assert_equal pages(:parent).id.to_s, css_select("select[name=parent_id] option[selected]").first["value"]
    assert_equal "    Child 2", options.find { _1["value"] == pages(:child_2).id.to_s }.text
    assert_equal "Move to", css_select("label[for=parent_id]").first.text
  end

  test "the homepage has no Move page" do
    get move_admin_page_path(pages(:home))
    assert_redirected_to admin_pages_path
  end

  test "every page but the homepage has a Move link" do
    cookies[:expanded_rows] = pages(:parent).id.to_s
    get admin_pages_path
    assert_empty css_select("tr#page_#{pages(:home).id} a.move_to")
    link = css_select("tr#page_#{pages(:child).id} a.move_to").first
    assert_equal move_admin_page_path(pages(:child)), link["href"]
    assert_equal "Move: Child", link["aria-label"]
    set_child_order "title"
    get admin_pages_path
    assert_equal 1, css_select("tr#page_#{pages(:child).id} a.move_to").size
  end
end
