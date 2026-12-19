require "test_helper"

# A setting's definition limits its value: a menu's choices, not blank, a
# number, or a check of its own. Radiant 1 checked these on save through
# Config#validate, which Rails 2 ran by itself; later Rails only runs a
# validation it's told about.
class ConfigValidationTest < ActiveSupport::TestCase
  setup do
    @saved = Radiant::Config.definitions.dup
    {
      "test.colour" => {select_from: %w[red green], allow_blank: false},
      "test.optional_colour" => {select_from: %w[red green]},
      "test.size" => {type: :integer},
      "test.name" => {allow_blank: false},
      "test.even" => {validate_with: ->(s) { s.errors.add(:value, "must be even") if s.value.to_i.odd? }}
    }.each { |key, options| Radiant::Config.definitions[key] = Radiant::Config::Definition.new(options) }
  end

  teardown { Radiant.config_definitions = @saved }

  test "a value outside a menu's choices is refused" do
    assert_raises(ActiveRecord::RecordInvalid) { Radiant::Config["test.colour"] = "blue" }
    assert_nil Radiant::Config["test.colour"]
    Radiant::Config["test.colour"] = "Green"
    assert_equal "Green", Radiant::Config["test.colour"], "choices aren't case-sensitive, as before"
  end

  test "blank is refused only where the definition says" do
    Radiant::Config["test.name"] = "Radiant"
    assert_raises(ActiveRecord::RecordInvalid) { Radiant::Config["test.name"] = "" }
    assert_equal "Radiant", Radiant::Config["test.name"]
    Radiant::Config["test.optional_colour"] = "red"
    Radiant::Config["test.optional_colour"] = ""
    assert_equal "", Radiant::Config["test.optional_colour"]
  end

  # Built without saving: value= saves at once.
  def unsaved(key, value) = Radiant::Config.new(key: key).tap { _1[:value] = value }

  test "a number, and a check of the definition's own" do
    setting = unsaved("test.size", "ten")
    refute setting.valid?
    assert_equal ["this must be a number"], setting.errors[:value]
    assert unsaved("test.size", "10").valid?
    refute unsaved("test.even", "3").valid?
    assert unsaved("test.even", "4").valid?
  end

  test "a setting without a definition takes anything" do
    Radiant::Config["test.anything"] = "whatever"
    assert_equal "whatever", Radiant::Config["test.anything"]
  end
end
