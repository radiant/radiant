require "test_helper"

class Admin::ConfigurationControllerTest < ActionDispatch::IntegrationTest
  setup do
    login_as :admin
  end

  test "show renders successfully" do
    get admin_configuration_path
    assert_response :success
  end

  test "show requires login" do
    assert_requires_login admin_configuration_path
  end

  test "edit renders successfully for admin" do
    get edit_admin_configuration_path
    assert_response :success
  end

  test "edit denied for non-admin" do
    logout
    login_as :existing
    get edit_admin_configuration_path
    assert_redirected_to admin_configuration_path
  end

  test "update changes config values" do
    patch admin_configuration_path, params: {config: {"admin.title" => "New Title"}}
    assert_redirected_to admin_configuration_path
    assert_equal "New Title", Radiant::Config["admin.title"]
  end

  test "update refuses a value the setting's definition doesn't allow, and shows why" do
    saved = Radiant::Config.definitions.dup
    Radiant::Config.definitions["test.colour"] = Radiant::Config::Definition.new(select_from: %w[red green])
    patch admin_configuration_path, params: {config: {"admin.title" => "New Title", "test.colour" => "blue"}}
    assert_response :success
    assert_equal "Configuration error: please check the form", flash[:error]
    assert_nil Radiant::Config["test.colour"]
    refute_equal "New Title", Radiant::Config["admin.title"], "nothing is saved"
  ensure
    Radiant.config_definitions = saved
  end

  test "update denied for non-admin" do
    original_title = Radiant::Config["admin.title"]
    logout
    login_as :existing
    patch admin_configuration_path, params: {config: {"admin.title" => "Hacked"}}
    assert_redirected_to admin_configuration_path
    # Value should not have changed
    assert_equal original_title, Radiant::Config["admin.title"]
  end

  test "non-admin can view configuration" do
    logout
    login_as :existing
    get admin_configuration_path
    assert_response :success
  end
end
