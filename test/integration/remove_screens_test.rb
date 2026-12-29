require "test_helper"

class RemoveScreensTest < ActionDispatch::IntegrationTest
  setup { login_as :admin }

  test "the warning's emphasis is shown as emphasis, not as text" do
    [remove_admin_page_path(pages(:first)), remove_admin_layout_path(layouts(:main)), remove_admin_user_path(users(:another))].each do |path|
      get path
      assert_response :success
      assert_select "p > strong.warning", { text: "permanently remove", count: 1 }, path
      assert_select "p", { text: /<strong/, count: 0 }, path
    end
  end
end
