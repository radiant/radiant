require "test_helper"

class Admin::ReferencesControllerTest < ActionDispatch::IntegrationTest
  setup do
    login_as :existing
  end

  class NotesFilter < TextFilter
    filter_name "Notes"
    description "Notes on the filter."
  end

  test "show renders tags reference" do
    get admin_reference_path(type: "tags", class_name: "Page"), xhr: true
    assert_response :success
    assert_includes response.body, "r:title"
  end

  test "show renders filters reference" do
    get admin_reference_path(type: "filters", filter_name: "Notes"), xhr: true
    assert_response :success
    assert_includes response.body, "Notes on the filter."
  end

  test "show renders filters reference for no filter" do
    get admin_reference_path(type: "filters", filter_name: "Missing"), xhr: true
    assert_response :success
    assert_includes response.body, "There is no filter on the current page part."
  end

  # The popup is added at the end of the page, outside the form's controller.
  # Without its own, Close Help is a link that loads the page again.
  test "the popups' Close Help link is within a reference controller" do
    [{ type: "tags", class_name: "Page" }, { type: "filters", filter_name: "Notes" }].each do |params|
      get admin_reference_path(params), xhr: true
      assert_select ".popup[data-controller=reference] a[data-action='reference#closePopup']", 1, params[:type]
    end
  end
end
