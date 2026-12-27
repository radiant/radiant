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

  test "edit offers the child page order as a choice" do
    get edit_admin_configuration_path
    assert_select "select[name='config[defaults.page.child_order]']" do
      assert_select "option", 3
      assert_select "option[value=position]"
      assert_select "option[value=published_at]"
      assert_select "option[value=title]"
    end
  end

  test "the Admin section has the admin's own settings" do
    patch admin_configuration_path, params: {config: {"admin.title" => "Growers", "admin.subtitle" => "Our site", "admin.pagination.per_page" => "20"}}
    follow_redirect!
    assert_select "span#admin_title", "Growers"
    assert_select "span#admin_subtitle", "Our site"
    assert_select "span#admin_pagination_per_page", "20"
    get edit_admin_configuration_path
    assert_select "input[name='config[admin.title]'][value=Growers]"
    assert_select "input[name='config[admin.subtitle]'][value='Our site']"
    assert_select "input[name='config[admin.pagination.per_page]'][value='20']"
    assert_select "title", /Growers - Our site/
  end

  test "an extension's setting is shown and edited in the Admin section" do
    settings = Radiant.config.admin_settings.dup
    Radiant.config.admin_settings << "sample.colour"
    get edit_admin_configuration_path
    assert_select "fieldset", text: /Admin/ do
      assert_select "input[name='config[sample.colour]']"
    end
    patch admin_configuration_path, params: {config: {"sample.colour" => "green"}}
    follow_redirect!
    assert_select "span#sample_colour", "green"
  ensure
    Radiant.config.admin_settings.replace(settings)
  end

  test "blank titles leave Radiant's own" do
    patch admin_configuration_path, params: {config: {"admin.title" => "", "admin.subtitle" => ""}}
    get admin_configuration_path
    assert_select "title", /Radiant CMS - Publishing for Small Teams/
  end

  test "items per page must be a number, 1 or more, or blank" do
    {"0" => "this must be 1 or more", "-5" => "this must be 1 or more", "lots" => "this must be a number"}.each do |value, message|
      patch admin_configuration_path, params: {config: {"admin.pagination.per_page" => value}}
      assert_response :unprocessable_entity
      assert_select "span.error-with-field span.error", message
    end
    patch admin_configuration_path, params: {config: {"admin.pagination.per_page" => ""}}
    assert_redirected_to admin_configuration_path
    get admin_layouts_path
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
