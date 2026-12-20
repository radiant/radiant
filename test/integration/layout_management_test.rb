require "test_helper"

class LayoutManagementTest < ActionDispatch::IntegrationTest
  setup do
    login_as :designer
  end

  test "view layouts list" do
    get admin_layouts_path
    assert_response :success
  end

  test "view new layout form" do
    get new_admin_layout_path
    assert_response :success
  end

  # As Radiant 1 showed them: the field in span.error-with-field with its
  # first message beside it, the label left alone, so the admin
  # stylesheet's rules apply and the form's paragraphs stay whole.
  test "a field with errors is marked as before, with its message" do
    post admin_layouts_path, params: { layout: { name: "", content: "<r:content />" } }
    message = Layout.new.tap(&:valid?).errors[:name].first
    assert_select "span.error-with-field > input[name='layout[name]'] + span.error", message
    assert_select "label[for=layout_name]" do |label|
      assert_not_equal "span", label.first.parent.name, "the label isn't wrapped"
    end
    assert_select ".field_with_errors", 0
  end

  test "a field's error message is escaped" do
    layout = Layout.new(name: "x")
    layout.errors.add(:name, "<b>bad</b>")
    html = ActionController::Base.new.view_context.text_field(:layout, :name, object: layout)
    assert_includes html, %(<span class="error">&lt;b&gt;bad&lt;/b&gt;</span>)
  end

  test "edit existing layout" do
    get edit_admin_layout_path(layouts(:main))
    assert_response :success
  end
end
