require "test_helper"

class Radiant::ExtensionTest < ActiveSupport::TestCase
  # Define a test extension for use in tests
  class TestExtension < Rails::Engine
    include Radiant::Extension

    extension_name "Test"
    description    "A test extension"
    version        "1.0.0"
    url            "https://example.com"

    nav "Content" do |tab|
      tab.add_item "Test Items", "/admin/test_items"
    end
  end

  class MinimalExtension < Rails::Engine
    include Radiant::Extension
    # No metadata set — tests defaults
  end

  # Simulates the Radiant::MyFeature::Engine naming convention from the generator
  module SampleFeature
    class Engine < Rails::Engine
      include Radiant::Extension
      description "Sample feature for testing"
    end
  end

  test "extension_name returns configured name" do
    assert_equal "Test", TestExtension.extension_name
  end

  test "description returns configured value" do
    assert_equal "A test extension", TestExtension.description
  end

  test "version returns configured value" do
    assert_equal "1.0.0", TestExtension.version
  end

  test "url returns configured value" do
    assert_equal "https://example.com", TestExtension.url
  end

  test "extension_name defaults to class name when not set" do
    assert_equal "Minimal", MinimalExtension.extension_name
  end

  test "extension_name defaults correctly for Engine naming convention" do
    assert_equal "Sample Feature", SampleFeature::Engine.extension_name
  end

  test "description returns nil when not set" do
    assert_nil MinimalExtension.description
  end

  test "extensions lists the engines that include it" do
    extensions = Radiant::Extension.extensions
    assert_includes extensions, TestExtension
    assert_includes extensions, MinimalExtension
    assert_includes extensions, SampleFeature::Engine
  end

  test "nav_registrations stores navigation configuration" do
    registrations = TestExtension.nav_registrations
    assert_equal 1, registrations.size
    assert_equal "Content", registrations.first[:tab_name]
  end

  test "activate_navigation adds items to admin UI" do
    admin = Radiant::AdminUI.instance
    admin.initialize_nav # reset nav

    TestExtension.activate_navigation

    content_tab = admin.nav["Content"]
    assert content_tab, "Content tab should exist"
    test_item = content_tab["Test Items"]
    assert test_item, "Test Items should be added to Content tab"
    assert_equal "/admin/test_items", test_item.url
  end

  test "activate_extensions activates all extensions" do
    admin = Radiant::AdminUI.instance
    admin.initialize_nav

    Radiant::Extension.activate_extensions

    content_tab = admin.nav["Content"]
    assert content_tab["Test Items"], "Test Items should exist after activate_extensions"
  end

  test "inherits from Rails::Engine" do
    assert TestExtension < Rails::Engine
  end

  test "only a Rails engine can be an extension" do
    error = assert_raises(ArgumentError) do
      Class.new { include Radiant::Extension }
    end
    assert_match "must inherit from Rails::Engine", error.message

    # Not even a subclass of another engine: Rails wouldn't load it.
    assert_raises(ArgumentError) do
      Class.new(Class.new(Rails::Engine)) { include Radiant::Extension }
    end
  end
end
