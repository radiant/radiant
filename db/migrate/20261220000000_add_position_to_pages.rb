class AddPositionToPages < ActiveRecord::Migration[8.0]
  # A bare model, so the migration doesn't depend on Page's callbacks or
  # single-table inheritance.
  class MigrationPage < ActiveRecord::Base
    self.table_name = "pages"
    self.inheritance_column = nil
  end

  def up
    # Sites that used the reorder_children extension already have this
    # column; keep their values.
    add_column :pages, :position, :integer unless column_exists?(:pages, :position)
    MigrationPage.reset_column_information

    backfill_positions

    change_column_null :pages, :position, false
    return if index_exists?(:pages, [:parent_id, :position], unique: true)

    remove_index :pages, [:parent_id, :position] if index_exists?(:pages, [:parent_id, :position])
    add_index :pages, [:parent_id, :position], unique: true
  end

  def down
    remove_index :pages, [:parent_id, :position] if index_exists?(:pages, [:parent_id, :position])
    remove_column :pages, :position
  end

  private

  def backfill_positions
    MigrationPage.distinct.pluck(:parent_id).each do |parent_id|
      siblings = MigrationPage.where(parent_id: parent_id)
      rows = siblings.order(virtual: :desc, title: :asc, id: :asc).pluck(:id, :position)
      positioned, missing = rows.partition { |_, position| position.present? }
      positions = positioned.map(&:last)

      if positions.all?(&:positive?) && positions.uniq.size == positions.size
        assign_positions(siblings, missing, positions.max.to_i + 1)
      else
        # Positioning reserves zero and negative numbers during moves. Keep
        # legacy order when those numbers or duplicates need renumbering.
        ordered = positioned.sort_by.with_index { |(_, position), index| [position, index] } + missing
        assign_positions(siblings, ordered, [positions.min, -rows.size].min - rows.size)
        assign_positions(siblings, ordered, 1)
      end
    end
  end

  def assign_positions(scope, rows, start)
    rows.each_with_index do |(id, _), index|
      scope.where(id: id).update_all(["position = ?", start + index])
    end
  end
end
