class AddEventsToScenes < ActiveRecord::Migration[8.1]
  def change
    add_column :scenes, :events, :json, null: false, default: {}
  end
end
