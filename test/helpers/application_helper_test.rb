require "test_helper"

# The "Last Updated by" line on the page, layout and user edit pages.
class ApplicationHelperTest < ActionView::TestCase
  include ApplicationHelper

  setup do
    @time = Time.utc(2026, 12, 22, 9, 30)
    @user = users(:existing)
  end

  def stamp(updated_by:, updated_at: @time)
    Layout.new(name: "Main").tap do |layout|
      layout.define_singleton_method(:new_record?) { false }
      layout.updated_by = updated_by
      layout.updated_at = updated_at
    end
  end

  test "names who last updated it and when" do
    html = updated_stamp(stamp(updated_by: @user))
    assert_dom_equal %(<p class="updated_line">Last Updated by <strong>#{ERB::Util.html_escape(@user.name)}</strong> at 09:30 AM on December 22, 2026</p>), html
  end

  test "escapes the user's name, which they choose themselves" do
    @user.name = %q{"><img src=x onerror=alert(23)><script>alert('XSS')</script>}
    html = updated_stamp(stamp(updated_by: @user))
    assert_not_includes html, "<script>"
    assert_not_includes html, "<img"
    assert_includes html, "&lt;script&gt;alert(&#39;XSS&#39;)&lt;/script&gt;"
  end

  test "without a user, only when" do
    assert_dom_equal %(<p class="updated_line">Last Updated at 09:30 AM on December 22, 2026</p>), updated_stamp(stamp(updated_by: nil))
  end

  test "nothing for a new record" do
    assert_nil updated_stamp(Layout.new)
  end
end
