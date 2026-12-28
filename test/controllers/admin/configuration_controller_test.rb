require "test_helper"

class Admin::ConfigurationControllerTest < ActionDispatch::IntegrationTest
  setup do
    login_as :admin
  end

  test "show renders successfully" do
    get admin_configuration_path
    assert_response :success
  end

  test "remember me is 14 days unless set, with a note about 0" do
    get edit_admin_configuration_path
    assert_select "input[name='config[user.remember_me_days]'][value='14']"
    assert_select ".note", /Type 0 to turn this off/
    get admin_configuration_path
    assert_select "#user_remember_me_days", "14"

    ["0", "365", "30"].each do |days|
      patch admin_configuration_path, params: {config: {"user.remember_me_days" => days}}
      assert_redirected_to admin_configuration_path
      assert_equal days.to_i, User.remember_me_days
    end
    ["366", "-1", "2.5", "a week"].each do |days|
      patch admin_configuration_path, params: {config: {"user.remember_me_days" => days}}
      assert_response :unprocessable_entity
      assert_select ".error", /number of days from 0 to 365/
    end
    assert_equal 30, User.remember_me_days
    patch admin_configuration_path, params: {config: {"user.remember_me_days" => ""}}
    assert_equal 14, User.remember_me_days
  end

  test "show requires login" do
    assert_requires_login admin_configuration_path
  end

  test "edit renders successfully for admin" do
    get edit_admin_configuration_path
    assert_response :success
  end

  test "edit offers the child page order as a choice" do
    get edit_admin_configuration_path
    assert_select "select[name='config[defaults.page.child_order]']" do
      assert_select "option", 3
      assert_select "option[value=position]"
      assert_select "option[value=published_at]"
      assert_select "option[value=title]"
    end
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
    Radiant::Config.definitions["site.host"] = Radiant::Config::Definition.new(select_from: %w[a.example b.example])
    patch admin_configuration_path, params: {config: {"admin.title" => "New Title", "site.host" => "c.example"}}
    assert_response :unprocessable_entity
    assert_equal "Configuration error: please check the form", flash[:error]
    refute_equal "c.example", Radiant::Config["site.host"]
    refute_equal "New Title", Radiant::Config["admin.title"], "nothing is saved"
    # The field, not its HTML as text, with the reason.
    assert_select "span.error-with-field select[name='config[site.host]'] option", 3, "blank and the two choices"
    assert_select "span.error-with-field span.error", "this must be one of the permitted values"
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
