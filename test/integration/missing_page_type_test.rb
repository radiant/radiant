require "test_helper"

# Pages whose type comes from an extension that isn't installed.
class MissingPageTypeTest < ActionDispatch::IntegrationTest
  setup do
    @page = Page.create!(title: "Search", slug: "search", breadcrumb: "Search", status_id: Status[:published].id, parent: pages(:home))
    @page.parts.create!(name: "body", content: "Search for <r:title />")
    @page.update_columns(class_name: "UninstalledSearchPage")
  end

  test "an address that isn't found is still not found" do
    get "/no-such-page"
    assert_response :not_found
  end

  test "the page is shown as an ordinary page" do
    page = Page.find(@page.id)
    assert_kind_of Page, page
    assert page.class.missing?
    assert_match(/Uninstalled Search - not installed\z/, page.class.display_name)
    assert_not Object.const_defined?(:UninstalledSearchPage)
    get "/search"
    assert_response :success
    assert_includes response.body, "Search for Search"
  end

  test "the page tree has it" do
    login_as :designer
    get admin_pages_path
    assert_response :success
    get admin_page_children_path(pages(:home))
    assert_response :success
    assert_includes response.body, "Search"
  end

  test "it can be edited, and keeps its type" do
    login_as :designer
    get edit_admin_page_path(@page)
    assert_response :success
    assert_select "select#page_class_name option[selected][value=UninstalledSearchPage]", /not installed/
    patch admin_page_path(@page), params: { page: { title: "Find", class_name: "UninstalledSearchPage" } }
    assert_response :redirect
    assert_equal %w[Find UninstalledSearchPage], Page.find(@page.id).values_at(:title, :class_name)
  end

  test "it can be made an ordinary page" do
    login_as :designer
    patch admin_page_path(@page), params: { page: { class_name: "" } }
    assert_response :redirect
    assert_instance_of Page, Page.find(@page.id)
  end

  test "the type isn't offered for other pages" do
    Page.find(@page.id)
    login_as :designer
    get edit_admin_page_path(pages(:first))
    assert_select "option[value=UninstalledSearchPage]", false
    assert_not_includes pages(:first).allowed_children_lookup.map(&:name), "UninstalledSearchPage"
  end

  test "a type that no page has is still refused" do
    assert_raises(ActiveRecord::SubclassNotFound) { Page.new(class_name: "NoSuchPage") }
    assert_raises(ActiveRecord::SubclassNotFound) { Page.new(class_name: "User") }
  end
end
