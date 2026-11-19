require "test_helper"

class FinishedGameFlowTest < ActionDispatch::IntegrationTest
  setup do
    @room = game_sessions(:ilker_room)
    [ players(:ilker_room_host), players(:deniz_room_guest) ].each do |player|
      player.create_character! race: "human", klass: "warrior", background: "soldier",
        stats: Character::Klass.fetch("warrior").base_stats.merge("strength" => 16, "constitution" => 15, "charisma" => 14)
    end
    @room.update! started_at: 1.hour.ago

    climax = @room.scenes.create! position: 1, active_player: players(:ilker_room_host), state: :choosing, title: "The Bridge"
    @choice = climax.choices.create! label: "Cross the bridge", stat: "agility", target: 12
    @room.scenes.create! position: 2, active_player: players(:ilker_room_host), state: :played,
      title: "The Return", narration: "Snow settles over the square.", epilogue: "The bells fall silent."
    @room.update! outcome: "defeat"
    @room.finish

    @hero = players(:ilker_room_host).character
    @hero.update! hp: 20
    @potion = @hero.items.create! name: "Healing potion", kind: "heal", hp_effect: 8
  end

  test "the player whose turn the finale was cannot move any more" do
    sign_in_as users(:ilker)

    post game_session_item_use_path(@room, @potion), as: :json
    assert_response :conflict
    assert_equal 20, @hero.reload.hp
    assert @potion.reload.usable?

    post game_session_choice_selection_path(@room, @choice), as: :json
    assert_response :conflict
    assert_nil @choice.reload.chosen_at

    [ game_session_roll_path(@room), game_session_narration_path(@room) ].each do |path|
      post path, as: :json
      assert_response :conflict, path
    end
    assert_equal 2, @room.scenes.count
  end

  test "the deciding roll can still be read once the story is over" do
    sign_in_as users(:ilker)
    Roll.insert!({ choice_id: @choice.id, player_id: players(:ilker_room_host).id, value: 4, effects: [] })

    post game_session_acknowledgement_path(@room), as: :json
    assert_response :no_content
    assert @choice.reload.roll.acknowledged?
  end

  test "everyone else is told the game is over, not that it is not their turn" do
    sign_in_as users(:deniz)

    potion = players(:deniz_room_guest).character.items.create! name: "Healing potion", kind: "heal", hp_effect: 6
    post game_session_item_use_path(@room, potion), as: :json
    assert_response :conflict
  end

  test "a move on a finished game in the browser returns to the closing screen" do
    sign_in_as users(:ilker)

    post game_session_item_use_path(@room, @potion), headers: { "Accept" => "text/vnd.turbo-stream.html, text/html" }
    assert_redirected_to game_session_path(@room)
    assert_equal 20, @hero.reload.hp
  end
end
