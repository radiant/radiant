require "test_helper"
require Rails.root.join("db/migrate/20261220000000_add_position_to_pages")

class PagePositionMigrationTest < ActiveSupport::TestCase
  setup do
    @migration = AddPositionToPages.new
    @rows = AddPositionToPages::MigrationPage
  end

  test "backfills an unpositioned tree in the old virtual and title order" do
    home = pages(:home)
    expected = home.children.reorder(virtual: :desc, title: :asc, id: :asc).ids
    @migration.suppress_messages do
      @migration.down
      @migration.up
    end

    assert_equal expected, @rows.where(parent_id: home.id).order(:position).ids
    assert_equal (1..expected.size).to_a, @rows.where(parent_id: home.id).order(:position).pluck(:position)
  end

  test "keeps existing positions and fills blank ones after the last position" do
    with_legacy_positions do
      @rows.where(id: pages(:child).id).update_all(position: 19)
      @rows.where(id: pages(:child_2).id).update_all(position: 7)
      @rows.where(id: pages(:child_3).id).update_all(position: nil)
    end

    assert_equal [["child-2", 7], ["child", 19], ["child-3", 20]], sibling_positions
  end

  test "renumbers reserved and duplicate legacy positions in their old order" do
    with_legacy_positions do
      @rows.where(id: pages(:child_3).id).update_all(position: 0)
      @rows.where(id: [pages(:child).id, pages(:child_2).id]).update_all(position: 3)
    end

    assert_equal [["child-3", 1], ["child", 2], ["child-2", 3]], sibling_positions
  end

  private

  def with_legacy_positions
    @migration.suppress_messages do
      @migration.remove_index :pages, [:parent_id, :position]
      @migration.change_column_null :pages, :position, true
      @rows.reset_column_information
      yield
      @migration.up
    end
  end

  def sibling_positions
    @rows.where(parent_id: pages(:parent).id).order(:position).pluck(:slug, :position)
  end
end
