require "application_system_test_case"

class OutcomeTest < ApplicationSystemTestCase
  setup do
    @game_session = game_sessions(:ilker_solo)
    @game_session.update! started_at: Time.current
    scene = @game_session.scenes.create! position: 1, active_player: players(:ilker_solo_host), state: :played,
      title: "The Old Inn", location: "Whitebend", narration: "Rain hammers the inn's shutters."
    choice = scene.choices.create! label: "Force the cellar door and wake the whole inn with the crack of it", stat: "strength", target: 10, chosen_at: Time.current
    Roll.insert!({ choice_id: choice.id, player_id: players(:ilker_solo_host).id, value: 2, effects: [
      { "kind" => "harm", "amount" => 8 }, { "kind" => "lose_item", "name" => "Inn ledger" }, { "kind" => "setback", "name" => "Shaken", "amount" => -2 },
      { "kind" => "standing", "name" => "Oren", "side" => "against" }, { "kind" => "clock", "step" => 2 } ] })
  end

  teardown do
    page.current_window.resize_to 430, 932
  end

  test "a long outcome on a small phone keeps the die in view" do
    sign_in_as users(:ilker)
    page.current_window.resize_to 375, 667
    visit game_session_path(@game_session)

    assert_roll_result ".outcome__effect", count: 5
    assert_operator evaluate_script("document.querySelector('.d20').getBoundingClientRect().top"), :>=, 0
    assert_button "Continue"
  end
end
