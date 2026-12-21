require "test_helper"

class SiblingTagsTest < ActiveSupport::TestCase
  setup do
    Radiant::Config.find_or_initialize_by(key: "defaults.page.child_order").update!(value: "position")
    # Under :parent the orders differ:
    #   position:     child-3, child, child-2
    #   published_at: child-2, child-3, child
    #   title:        child, child-2, child-3
    pages(:child_3).update!(position: :first)
    pages(:child).update!(published_at: Time.utc(2006, 3, 1))
    pages(:child_2).update!(published_at: Time.utc(2006, 1, 1))
    pages(:child_3).update!(published_at: Time.utc(2006, 2, 1))
  end

  # Settings are cached outside the database; rebuild the cache after the
  # test's transaction is rolled back.
  def after_teardown
    super
    Radiant::Config.initialize_cache
  end

  def render_on(fixture, content)
    page = prepare_page_for_render(fixture)
    page.parts.find_or_create_by!(name: "body").update!(content: content)
    page.render_part(:body)
  end

  def neighbours(fixture, attrs = "")
    [render_on(fixture, "<r:previous#{attrs}><r:slug /></r:previous>"),
     render_on(fixture, "<r:next#{attrs}><r:slug /></r:next>")]
  end

  test "next and previous follow position by default" do
    assert_equal ["", "child"], neighbours(:child_3)
    assert_equal ["child-3", "child-2"], neighbours(:child)
    assert_equal ["child", ""], neighbours(:child_2)
  end

  test "next and previous follow the child order setting" do
    Radiant::Config.find_or_initialize_by(key: "defaults.page.child_order").update!(value: "published_at")
    assert_equal ["child-2", "child"], neighbours(:child_3)
  end

  test "by overrides the setting" do
    assert_equal ["child", "child-3"], neighbours(:child_2, ' by="title"')
    assert_equal ["child-3", ""], neighbours(:child, ' by="published_at"')
  end

  test "siblings with the same value are not skipped" do
    # With equal titles, pages are told apart by id.
    kids = %i[child child_2 child_3].map { |name| pages(name) }
    kids.each { |page| page.update!(title: "Same") }
    first, middle, last = kids.sort_by(&:id)
    assert_equal ["", middle.slug], neighbours(first, ' by="title"')
    assert_equal [first.slug, last.slug], neighbours(middle, ' by="title"')
    assert_equal [middle.slug, ""], neighbours(last, ' by="title"')
  end

  test "unpublished and virtual siblings are skipped on the live site" do
    pages(:child).update!(status_id: Status[:draft].id)
    assert_equal ["", "child-2"], neighbours(:child_3)
  end

  test "status attribute works as on children:each" do
    pages(:child).update!(status_id: Status[:draft].id)
    assert_equal ["", "child"], neighbours(:child_3, ' status="all"')
  end

  test "the root page has no siblings" do
    assert_equal ["", ""], neighbours(:home)
  end

  test "an invalid by is rejected instead of reaching the query" do
    error = assert_raises(StandardTags::TagError) do
      render_on(:child, '<r:next by="position; DROP TABLE pages"><r:slug /></r:next>')
    end
    assert_match(/`by' attribute/, error.message)
  end
end
