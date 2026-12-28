require "test_helper"

class Admin::ExtensionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    login_as :admin
  end

  test "index renders successfully" do
    get admin_extensions_path
    assert_response :success
  end

  test "Radiant's version is here, for administrators, and not on the login page" do
    get admin_extensions_path
    assert_select "p.version", "Radiant CMS Version #{Radiant::Version}"

    logout
    get login_path
    assert_response :success
    assert_select "#single_form"
    assert_select ".version", 0
    assert_select "title", "Please Login"
    assert_no_match(/radiant/i, css_select("title, #page").text)
    assert_not_includes response.body, Radiant::Version.to_s

    Radiant::Config["site.title"] = "Kauri Club"
    get login_path
    assert_select "title", "Please Login - Kauri Club"
  end

  test "index requires admin role" do
    logout
    login_as :existing
    get admin_extensions_path
    assert_redirected_to admin_pages_path
  end

  test "index requires login" do
    assert_requires_login admin_extensions_path
  end
end
