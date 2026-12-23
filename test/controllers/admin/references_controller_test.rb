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
end
