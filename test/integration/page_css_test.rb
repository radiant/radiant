require "test_helper"

# Admin views can add styles of their own to the page's head with
# content_for :page_css, as the Extensions page does.
class PageCssTest < ActionDispatch::IntegrationTest
  setup do
    login_as :admin
  end

  test "a view's page_css goes in the head" do
    get admin_extensions_path
    assert_response :success
    assert_select "head style", text: /table\.index h4/
  end
end
