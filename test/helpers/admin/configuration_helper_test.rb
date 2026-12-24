require "test_helper"

# The settings page's fields. Each helper builds its HTML by adding to a
# string, which must be one it may change: a string literal is frozen in
# a file that asks for it, and Ruby 3.4 warns on changing one in any file,
# as later Rubies will freeze them.
class Admin::ConfigurationHelperTest < ActionView::TestCase
  include Admin::ConfigurationHelper

  setup do
    @saved = Radiant::Config.definitions.dup
    {
      "test.name" => {},
      "test.colour" => {select_from: %w[red green]},
      "test.shown?" => {type: :boolean},
      "test.size" => {type: :integer, units: "pixels"}
    }.each { |key, options| Radiant::Config.definitions[key] = Radiant::Config::Definition.new(options) }
    Radiant::Config["test.name"] = "Radiant"
    Radiant::Config["test.size"] = "4"
    @deprecated = Warning[:deprecated]
    Warning[:deprecated] = true
  end

  teardown do
    Warning[:deprecated] = @deprecated
    Radiant.config_definitions = @saved
  end

  def params = ActionController::Parameters.new

  test "each kind of setting is shown, and its field drawn, without a warning" do
    %w[test.name test.colour test.shown? test.size].each do |key|
      assert_output(nil, "") { show_config(key) }
      assert_output(nil, "") { edit_config(key) }
    end
    assert_includes show_config("test.name"), '<span id="test_name">Radiant</span>'
    assert_includes edit_config("test.name"), 'value="Radiant"'
  end
  test "a setting's units are part of its label, and its name is escaped" do
    I18n.backend.store_translations(I18n.locale, config: {test: {size: "<i>size</i>"}}, units: {pixels: "pixels"})
    label = Nokogiri::HTML5.fragment(edit_config("test.size")).at_css("label[for=test_size]")
    assert_equal " (pixels)", label.at_css("span.units")&.text
    assert_nil label.at_css("i")
    assert_equal "<i>size</i> (pixels)", label.text.downcase
  ensure
    I18n.backend.reload!
  end
end
