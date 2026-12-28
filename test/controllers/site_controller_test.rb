require "test_helper"

class SiteControllerTest < ActionDispatch::IntegrationTest
  test "serves root page" do
    get root_path
    assert_response :success
    assert_includes response.body, "Hello world!"
  end

  test "serves child page" do
    get "/first"
    assert_response :success
    assert_includes response.body, "First"
  end

  test "serves nested page" do
    get "/parent/child"
    assert_response :success
  end

  test "returns 404 for missing pages" do
    get "/nonexistent"
    assert_response :not_found
  end

  test "a scheduled page appears on its date, at its own address and in lists" do
    page = Page.create!(title: "Later", slug: "later", breadcrumb: "Later", parent: pages(:home), status_id: Status[:published].id, published_at: 2.days.from_now)
    pages(:first).part(:body).update!(content: '<r:find path="/"><r:children:each><r:slug />;</r:children:each></r:find>')
    assert page.scheduled?
    get "/later"
    assert_response :not_found
    get "/first"
    assert_not_includes response.body, "later;"
    assert page.reload.scheduled?

    travel 3.days do
      get "/first"
      assert_includes response.body, "later;"
    end
    page.update_columns(status_id: Status[:scheduled].id)
    travel 3.days do
      get "/later"
      assert_response :success
      assert_match(/max-age=\d+/, response.headers["Cache-Control"])
      assert page.reload.published?
    end
  end

  test "does not require login" do
    get root_path
    assert_response :success
  end

  test "renders page with layout" do
    get "/page-with-layout"
    assert_response :success
    assert_includes response.body, "<html>"
    assert_includes response.body, "Page With Layout"
  end

  test "sets content type from layout" do
    page = pages(:page_with_layout)
    page.update_columns(layout_id: layouts(:utf8).id)
    get "/page-with-layout"
    assert_includes response.headers["Content-Type"], "utf8"
  end
end
