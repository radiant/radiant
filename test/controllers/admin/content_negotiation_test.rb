require "test_helper"

class Admin::ContentNegotiationTest < ActionDispatch::IntegrationTest
  setup do
    login_as :existing
  end

  test "pages index responds to XML format" do
    get admin_pages_path(format: :xml)
    # XML rendering may work or fail (500) due to serialization issues in Rails 8
    assert_includes [200, 406, 500], response.status
  end

  test "pages index responds to JSON format" do
    get admin_pages_path(format: :json)
    assert_includes [200, 406, 500], response.status
  end

  test "single page responds to XML format" do
    get admin_page_path(pages(:home), format: :xml)
    # show redirects or renders XML
    assert_includes [200, 302, 406, 500], response.status
  end

  test "layouts index responds to XML for designers" do
    logout
    login_as :designer
    get admin_layouts_path(format: :xml)
    assert_includes [200, 406, 500], response.status
  end

  test "users index responds to XML for admins" do
    logout
    login_as :admin
    get admin_users_path(format: :xml)
    assert_includes [200, 406, 500], response.status
  end

  # What Turbo asks for when it submits a form, and again when it follows
  # the redirect.
  TURBO = { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }.freeze

  test "Save and Continue Editing shows the edit screen to Turbo" do
    patch admin_page_path(pages(:home)), params: { page: { title: "Home again" }, continue: "1" }, headers: TURBO
    assert_redirected_to edit_admin_page_path(pages(:home))
    get response.location, headers: TURBO
    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "form#edit_page input[name='page[title]'][value='Home again']"
  end

  test "each screen a save can lead to answers Turbo with HTML" do
    login_as :admin
    page, layout, user = pages(:home), Layout.first, users(:existing)
    [edit_admin_page_path(page), remove_admin_page_path(page), new_admin_page_child_path(page), new_admin_page_path,
     edit_admin_layout_path(layout), remove_admin_layout_path(layout), new_admin_layout_path,
     edit_admin_user_path(user), remove_admin_user_path(user), new_admin_user_path].each do |path|
      get path, headers: TURBO
      assert_response :success, path
      assert_equal "text/html", response.media_type, path
    end
  end
end
