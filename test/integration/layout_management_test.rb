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

  # Turbo draws a form submission's answer only if it redirects or has an
  # error status, so a failed save answers 422, and a save over someone
  # else's 409; with 200 the form stayed as it was, showing nothing.
  test "a layout that doesn't save shows its form again, with an error status" do
    assert_no_difference("Layout.count") do
      post admin_layouts_path, params: { layout: { name: "", content: "<r:content />" } }
    end
    assert_response :unprocessable_entity
    assert_select "form#new_layout"
    assert_select "#error"
  end

  test "a layout that doesn't save from Turbo's form gets the form as HTML" do
    turbo = { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }
    post admin_layouts_path, params: { layout: { name: "", content: "<r:content />" } }, headers: turbo
    assert_response :unprocessable_entity
    assert_equal "text/html", response.media_type
    assert_select "form#new_layout"
    layout = layouts(:main)
    stale = layout.lock_version
    layout.update!(content: "changed meanwhile")
    patch admin_layout_path(layout), params: { layout: { content: "mine", lock_version: stale } }, headers: turbo
    assert_response :conflict
    assert_equal "text/html", response.media_type
  end

  test "a JSON request for a layout that doesn't save gets its errors" do
    post admin_layouts_path(format: :json), params: { layout: { name: "", content: "<r:content />" } }
    assert_response :unprocessable_entity
    assert_includes response.parsed_body.keys, "name"
  end

  test "an XML request for a layout that doesn't save gets its errors" do
    post admin_layouts_path, params: { layout: { name: "", content: "<r:content />" } },
      headers: { "Accept" => "application/xml" }
    assert_response :unprocessable_entity
    assert_equal "application/xml", response.media_type
    errors = Nokogiri::XML(response.body).xpath("/errors/error").map(&:text)
    assert_includes errors, Layout.new.tap(&:valid?).errors.full_messages_for(:name).first
  end

  test "a save over someone else's changes shows the form again, with a conflict status" do
    layout = layouts(:main)
    stale = layout.lock_version
    layout.update!(content: "changed meanwhile")
    patch admin_layout_path(layout), params: { layout: { content: "mine", lock_version: stale } }
    assert_response :conflict
    assert_select "form#edit_layout_#{layout.id}"
    assert_equal "changed meanwhile", layout.reload.content
  end
end
