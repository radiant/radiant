require "test_helper"

class PageChildOrderTest < ActiveSupport::TestCase
  setup do
    @parent = prepare_page_for_render(:parent)
    # Manual order differs from both title order and date order:
    #   position:     child-3, child, child-2
    #   published_at: child-2, child-3, child
    #   title:        child, child-2, child-3
    pages(:child_3).update!(position: :first)
    pages(:child).update!(published_at: Time.utc(2006, 3, 1))
    pages(:child_2).update!(published_at: Time.utc(2006, 1, 1))
    pages(:child_3).update!(published_at: Time.utc(2006, 2, 1))
  end

  # Settings are cached outside the database, so a value saved in one test
  # would outlive its rolled-back transaction. Rebuild the cache afterwards.
  def after_teardown
    super
    Radiant::Config.initialize_cache
  end

  def set_child_order(value)
    Radiant::Config.find_or_initialize_by(key: "defaults.page.child_order").update!(value: value)
  end

  def slugs(tag)
    part = @parent.parts.find_or_create_by!(name: "body")
    part.update!(content: tag)
    @parent.render_part(:body).split
  end

  test "child order is position when the setting is missing" do
    Radiant::Config.where(key: "defaults.page.child_order").delete_all
    Radiant::Config.initialize_cache
    assert_equal "position", Page.child_order
  end

  test "child order follows the setting" do
    set_child_order "published_at"
    assert_equal "published_at", Page.child_order
  end

  test "child order falls back to position for an unknown value" do
    set_child_order "title"
    Radiant::Config.where(key: "defaults.page.child_order").update_all(value: "legacy")
    Radiant::Config.initialize_cache
    assert_equal "position", Page.child_order
  end

  test "children:each lists children by position by default" do
    assert_equal %w[child-3 child child-2], slugs("<r:children:each><r:slug /> </r:children:each>")
  end

  test "children:first and children:last follow position by default" do
    assert_equal %w[child-3], slugs("<r:children:first><r:slug /></r:children:first>")
    assert_equal %w[child-2], slugs("<r:children:last><r:slug /></r:children:last>")
  end

  test "children:each follows the child order setting" do
    set_child_order "published_at"
    assert_equal %w[child-2 child-3 child], slugs("<r:children:each><r:slug /> </r:children:each>")
    set_child_order "title"
    assert_equal %w[child child-2 child-3], slugs("<r:children:each><r:slug /> </r:children:each>")
  end

  test "by on the tag overrides the setting" do
    set_child_order "title"
    assert_equal %w[child-2 child-3 child], slugs('<r:children:each by="published_at"><r:slug /> </r:children:each>')
    assert_equal %w[child-3 child child-2], slugs('<r:children:each by="position"><r:slug /> </r:children:each>')
  end

  test "the admin tree lists children in the setting's order" do
    assert_equal %w[child-3 child child-2], @parent.listed_children.map(&:slug)
    set_child_order "title"
    assert_equal %w[child child-2 child-3], @parent.listed_children.map(&:slug)
  end

  test "url lookup order stays by position whatever the setting" do
    set_child_order "title"
    assert_equal %w[child-3 child child-2], @parent.children.map(&:slug)
  end
end
