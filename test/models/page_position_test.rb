require "test_helper"

class PagePositionTest < ActiveSupport::TestCase
  def new_child(parent, slug, **attrs)
    Page.create!(title: slug.titleize, slug: slug, breadcrumb: slug, status_id: 100, parent: parent, **attrs)
  end

  def positions(parent)
    parent.children.reorder(:position).pluck(:slug, :position)
  end

  test "fixture positions follow the existing tree order" do
    home = pages(:home)
    assert_equal home.children.map(&:slug), home.children.reorder(:position).map(&:slug)
  end

  test "a new page goes last among its siblings" do
    parent = pages(:parent)
    page = new_child(parent, "new-child")
    assert_equal 4, page.position
    assert_equal %w[child child-2 child-3 new-child], positions(parent).map(&:first)
  end

  test "a page created at the first position moves its siblings down" do
    parent = pages(:parent)
    new_child(parent, "new-first", position: :first)
    assert_equal [["new-first", 1], ["child", 2], ["child-2", 3], ["child-3", 4]], positions(parent)
  end

  test "a page can be moved before a sibling" do
    parent = pages(:parent)
    pages(:child_3).update!(position: {before: pages(:child)})
    assert_equal [["child-3", 1], ["child", 2], ["child-2", 3]], positions(parent)
  end

  test "moving a page to another parent puts it last there and closes the gap" do
    pages(:child).update!(parent: pages(:news))
    assert_equal [["child-2", 1], ["child-3", 2]], positions(pages(:parent))
    assert_equal [["article", 1], ["article-2", 2], ["child", 3]], positions(pages(:news))
  end

  test "destroying a page closes the gap" do
    pages(:child_2).destroy
    assert_equal [["child", 1], ["child-3", 2]], positions(pages(:parent))
  end

  test "moving a page raises its lock_version by one" do
    page = pages(:child_3)
    assert_difference -> { page.reload.lock_version }, 1 do
      page.update!(position: :first)
    end
  end

  test "moving a page edited elsewhere is still caught as stale" do
    page = pages(:child_3)
    Page.find(page.id).update!(title: "Edited elsewhere")
    assert_raises(ActiveRecord::StaleObjectError) { page.update!(position: :first) }
    assert_equal [["child", 1], ["child-2", 2], ["child-3", 3]], positions(pages(:parent))
  end

  test "positions are unique within a parent" do
    assert_raises(ActiveRecord::RecordNotUnique) do
      Page.where(id: pages(:child_2).id).update_all(position: 1)
    end
  end
end
