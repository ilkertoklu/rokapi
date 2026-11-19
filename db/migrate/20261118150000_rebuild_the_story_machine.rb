class RebuildTheStoryMachine < ActiveRecord::Migration[8.1]
  def up
    execute "DELETE FROM ruby_llm_tool_calls"
    execute "DELETE FROM ruby_llm_usages"
    %w[narrator_messages narrator_conversations status_effects items rolls choices scenes characters players game_sessions].each do |table|
      execute "DELETE FROM #{table}"
    end

    change_table :game_sessions do |t|
      t.remove :plan, :title, :max_players
      t.json :plot
      t.string :motive, :showdown_kind, :strange, :low_point, :bond
      t.integer :clock_step, null: false, default: 0
      t.json :standings, null: false, default: {}
      t.integer :edges_won, null: false, default: 0
      t.check_constraint "clock_step BETWEEN 0 AND 3", name: "game_sessions_clock_step_within_steps"
    end

    change_table :scenes do |t|
      t.remove :effects, :finale
      t.text :epilogue
    end

    change_table :choices do |t|
      t.remove :modifier, :clue
      t.string :risk_kind, :risk_name, :reward_kind, :reward_name
    end

    change_table :rolls do |t|
      t.remove :success, :resolution, :stalled_at
      t.integer :modifier, :item_modifier, :edge_modifier, :standing_modifier, :vigor, null: false, default: 0
    end

    change_table :characters do |t|
      t.string :name
    end

    change_table :items do |t|
      t.remove :description, :uses_left
    end

    remove_check_constraint :status_effects, name: "status_effects_have_a_duration"
    change_table :status_effects do |t|
      t.remove :expires_when
      t.change_null :turns_left, false
    end

    remove_index :narrator_conversations, name: "index_narrator_conversations_on_game_session_id_narration"
    remove_index :narrator_conversations, name: "index_narrator_conversations_on_game_session_id"
    change_table :narrator_conversations do |t|
      t.remove :purpose
      t.index :game_session_id, unique: true
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
