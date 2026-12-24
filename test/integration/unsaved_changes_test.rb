require "test_helper"

# The page and layout forms ask before they're left with unsaved changes. The
# asking is in unsaved_changes_controller.js.
class UnsavedChangesTest < ActionDispatch::IntegrationTest
  setup { login_as :designer }

  def assert_asks(form, unsaved:)
    assert_select "form#{form}[data-controller~=unsaved-changes]", 1 do |found|
      assert_equal "You have unsaved changes. Leave without saving them?", found.first["data-unsaved-changes-message-value"]
      assert_equal unsaved.to_s, found.first["data-unsaved-changes-unsaved-value"]
    end
    # Cancel, which doesn't ask, is the only link there that leaves the form.
    assert_equal ["Cancel"], css_select("form#{form} .buttons a").map(&:text)
  end

  test "the page forms" do
    get new_admin_page_child_path(pages(:home))
    assert_asks "#new_page", unsaved: false
    get edit_admin_page_path(pages(:home))
    assert_asks "#edit_page", unsaved: false
  end

  test "the layout forms" do
    get new_admin_layout_path
    assert_asks ".new_layout", unsaved: false
    get edit_admin_layout_path(layouts(:main))
    assert_asks ".edit_layout", unsaved: false
  end

  test "a form back from a refused save has unsaved changes" do
    patch admin_page_path(pages(:home)), params: { page: { title: "" } }
    assert_response :unprocessable_entity
    assert_asks "#edit_page", unsaved: true
    patch admin_layout_path(layouts(:main)), params: { layout: { content: "mine", lock_version: layouts(:main).lock_version - 1 } }
    assert_response :conflict
    assert_asks ".edit_layout", unsaved: true
  end

  test "the script is one the admin loads" do
    get edit_admin_page_path(pages(:home))
    assert_includes JSON.parse(css_select("script[type=importmap]").text)["imports"].keys, "controllers/unsaved_changes_controller"
  end
end
