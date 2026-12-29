# MySQL refuses text longer than its column, where SQLite takes it.
class MakeRoomForLongerSettingsAndPageTypes < ActiveRecord::Migration[8.0]
  def up
    change_column :config, :key, :string, limit: 100, default: "", null: false
    # MySQL allows no default on a text column: Radiant::Config has it.
    change_column :config, :value, :text, default: nil
    change_column :pages, :class_name, :string, limit: 100
  end

  def down
    change_column :pages, :class_name, :string, limit: 25
    change_column :config, :value, :string, default: ""
    change_column :config, :key, :string, limit: 40, default: "", null: false
  end
end
