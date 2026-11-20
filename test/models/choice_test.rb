require "test_helper"

class ChoiceTest < ActiveSupport::TestCase
  setup do
    @game = write_plot(game_sessions(:ilker_solo))
    @scene = @game.scenes.create! position: 1, active_player: players(:ilker_solo_host), state: :choosing
    @choice = @scene.choices.create! label: "Force the drawer open", stat: "strength", target: 13, risk_kind: "setback", risk_name: "Shaken", reward_kind: "none"
  end

  test "the stat is named in the page language" do
    assert_equal "Strength", @choice.stat_label
    I18n.with_locale(:tr) { assert_equal "Güç", @choice.stat_label }
  end

  test "the difficulty is read back from the target" do
    assert_equal %w[easy medium hard showdown], [ 7, 10, 13, 19 ].map { Choice.new(target: it).difficulty }
  end

  test "the narrator is handed back the move as kept" do
    assert_equal({ label: "Force the drawer open", stat: "strength", difficulty: "hard", risk: { kind: "setback", name: "Shaken" }, reward: { kind: "none" } }, @choice.as_offered)
  end

  test "choosing marks the move and readies the dice, once a scene" do
    other = @scene.choices.create! label: "Read the ledger", stat: "intelligence", target: 10
    @choice.choose

    assert @choice.reload.chosen?
    assert @scene.reload.rolling?
    assert_raises(Scene::OutOfTurn) { other.choose }
  end

  test "the dice are rolled once, on the chosen move of a rolling scene" do
    assert_raises(Scene::OutOfTurn) { @scene.roll_dice(by: players(:ilker_solo_host)) }

    @choice.choose
    roll = @scene.roll_dice(by: players(:ilker_solo_host))

    assert_includes 1..Roll::Rules::DIE, roll.value
    assert_equal 3, roll.modifier
    assert_equal 13, roll.target
    assert_raises(Scene::OutOfTurn) { @scene.reload.roll_dice(by: players(:ilker_solo_host)) }
  end
end
