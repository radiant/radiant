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
    unless index_exists?(:pages, [:parent_id, :position])
      add_index :pages, [:parent_id, :position], unique: true
    end
  end

  def down
    remove_index :pages, [:parent_id, :position] if index_exists?(:pages, [:parent_id, :position])
    remove_column :pages, :position
  end

  private

  # Number each page's children 1, 2, 3... Pages that already have a
  # position keep their relative order; the rest follow in the order the
  # tree has used until now (virtual pages first, then by title).
  def backfill_positions
    MigrationPage.distinct.pluck(:parent_id).each do |parent_id|
      MigrationPage.where(parent_id: parent_id)
        .order(Arel.sql("CASE WHEN position IS NULL THEN 1 ELSE 0 END, position, virtual DESC, title, id"))
        .pluck(:id)
        .each_with_index do |id, index|
          MigrationPage.where(id: id).update_all(position: index + 1)
        end
    end
  end
end
