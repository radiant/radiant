require "test_helper"

# :dated was created 2006-01-10, published 2006-01-11 and updated
# 2006-01-12 (all UTC).
class IfDateTagsTest < ActiveSupport::TestCase
  def render_tag(content, fixture = :dated)
    page = prepare_page_for_render(fixture)
    page.parts.find_or_create_by!(name: "body").update!(content: content)
    page.reload.render_part(:body)
  end

  def yes?(tag_name, attrs, fixture = :dated)
    render_tag(%(<r:#{tag_name} #{attrs}>yes</r:#{tag_name}>), fixture) == "yes"
  end

  test "if_date_earlier compares the published date by default" do
    assert yes?("if_date_earlier", 'than="2006-01-12"')
    assert_not yes?("if_date_earlier", 'than="2006-01-11"')
    assert_not yes?("if_date_earlier", 'than="2006-01-10"')
  end

  test "if_date_later compares the published date by default" do
    assert yes?("if_date_later", 'than="2006-01-10"')
    assert_not yes?("if_date_later", 'than="2006-01-11"')
    assert_not yes?("if_date_later", 'than="2006-01-12"')
  end

  test "or_equal includes the same day" do
    assert yes?("if_date_earlier", 'than="2006-01-11" or_equal="true"')
    assert yes?("if_date_later", 'than="2006-01-11" or_equal="true"')
  end

  test "unless_ tags are the opposite" do
    assert_not yes?("unless_date_earlier", 'than="2006-01-12"')
    assert yes?("unless_date_earlier", 'than="2006-01-11"')
    assert_not yes?("unless_date_later", 'than="2006-01-10"')
    assert yes?("unless_date_later", 'than="2006-01-11"')
  end

  test "date and for choose the page's date" do
    assert yes?("if_date_earlier", 'than="2006-01-11" date="created_at"')
    assert yes?("if_date_later", 'than="2006-01-11" date="updated_at"')
    assert yes?("if_date_later", 'than="2006-01-11" for="updated_at"')
  end

  test "than understands other date formats" do
    assert yes?("if_date_earlier", 'than="January 12 2006"')
    assert yes?("if_date_later", 'than="10 Jan 2006"')
  end

  test "now and today mean the current day in the site's time zone" do
    travel_to Time.utc(2006, 1, 11, 12) do
      assert yes?("if_date_earlier", 'than="today" or_equal="true"')
      assert_not yes?("if_date_earlier", 'than="now"')
    end
  end

  test "an unpublished page falls back to when it was created" do
    pages(:draft).update_columns(published_at: nil, created_at: Time.utc(2005, 6, 1))
    assert yes?("if_date_earlier", 'than="2006-01-01"', :draft)
  end

  test "a page with no such date renders if_ tags empty and unless_ tags in full" do
    pages(:draft).update_columns(published_at: nil, created_at: nil)
    assert_not yes?("if_date_earlier", 'than="today"', :draft)
    assert_not yes?("if_date_later", 'than="2000-01-01"', :draft)
    assert yes?("unless_date_earlier", 'than="today"', :draft)
  end

  test "dates are compared in the site's time zone" do
    # 2006-01-11 22:00 UTC is already 2006-01-12 in Auckland.
    pages(:dated).update_columns(published_at: Time.utc(2006, 1, 11, 22))
    Time.use_zone("Auckland") do
      assert yes?("if_date_later", 'than="2006-01-11"')
    end
    Time.use_zone("UTC") do
      assert_not yes?("if_date_later", 'than="2006-01-11"')
    end
  end

  test "than is required and must be a date" do
    ["", 'than=""', 'than="not a date"', 'than="2006-13-45"'].each do |attrs|
      error = assert_raises(StandardTags::TagError, attrs) { render_tag("<r:if_date_earlier #{attrs}>yes</r:if_date_earlier>") }
      assert_match(/than/, error.message)
    end
  end

  test "date must be one of the page's date columns" do
    error = assert_raises(StandardTags::TagError) { render_tag('<r:if_date_later than="today" date="title">yes</r:if_date_later>') }
    assert_match(/published_at/, error.message)
  end
end
