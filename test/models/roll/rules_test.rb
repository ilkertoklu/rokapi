require "test_helper"

class Roll::RulesTest < ActiveSupport::TestCase
  test "grades follow the natural die first, then the margin" do
    assert_equal "critical", grade(d20: 20, total: 3)
    assert_equal "catastrophe", grade(d20: 1, total: 25)
    assert_equal "success", grade(d20: 8, total: 10)
    assert_equal "failure", grade(d20: 8, total: 6)
    assert_equal "heavy", grade(d20: 4, total: 5)
    assert Roll::Rules.success?("critical")
    assert_not Roll::Rules.success?("heavy")
  end

  test "harm is a share of the hero's health, weighed by tone and length, and never more than half of it" do
    assert_equal 5, harm("failure")
    assert_equal 8, harm("heavy")
    assert_equal 12, harm("catastrophe")
    assert_equal 3, harm("failure", tone: "fun")
    assert_equal 15, harm("catastrophe", tone: "dark"), "the cap keeps a hero at full health standing"
    assert_equal 2, harm("catastrophe", max_hp: 5, tone: "dark")
  end

  test "a success earns the move's reward and costs nothing" do
    assert_equal [ { "kind" => "gain_item", "name" => "Rope", "item" => "aid", "amount" => 2 } ], effects(move(reward_kind: "aid", reward_name: "Rope"), d20: 12)
    assert_equal [ { "kind" => "gain_item", "name" => "Tonic", "item" => "heal", "amount" => 6 } ], effects(move(reward_kind: "heal", reward_name: "Tonic"), d20: 12)
    assert_equal 8, effects(move(reward_kind: "heal", reward_name: "Tonic"), d20: 20).sole["amount"], "a critical heals more"
    assert_equal [ { "kind" => "edge" } ], effects(move(reward_kind: "edge"), d20: 12)
    assert_equal [ { "kind" => "standing", "name" => "Oren", "side" => "with" } ], effects(move(reward_kind: "standing", reward_name: "Oren"), d20: 12)
    assert_empty effects(move, d20: 12)
  end

  test "an edge move that misses by one or two still wins the edge, and pays its risk" do
    assert_equal [ { "kind" => "edge", "near" => true }, { "kind" => "harm", "amount" => 5 } ], effects(move(reward_kind: "edge"), d20: 8)
    assert_equal [ { "kind" => "harm", "amount" => 5 } ], effects(move(reward_kind: "edge"), d20: 7)
    assert_empty effects(move(reward_kind: "edge", target: 2), d20: 1).select { it["kind"] == "edge" }, "a catastrophe never wins"
  end

  test "a failure pays the move's risk" do
    assert_equal [ { "kind" => "setback", "name" => "Shaken", "amount" => -1 } ], effects(move(risk_kind: "setback", risk_name: "Shaken"), d20: 7)
    assert_equal -2, effects(move(risk_kind: "setback", risk_name: "Shaken"), d20: 3).first["amount"]
    assert_equal [ { "kind" => "lose_item", "name" => "Rope" } ], effects(move(risk_kind: "lose_item", risk_name: "Rope"), d20: 7)
    assert_equal [ { "kind" => "harm", "amount" => 5 } ], effects(move(risk_kind: "lose_item", risk_name: "Lantern"), d20: 7), "an item not carried costs health instead"
    assert_equal [ { "kind" => "standing", "name" => "Oren", "side" => "against" } ], effects(move(risk_kind: "standing", risk_name: "Oren"), d20: 7)
    assert_equal "neutral", effects(move(risk_kind: "standing", risk_name: "Oren"), d20: 7, breather: true).sole["side"], "a breather only loses a friend"
  end

  test "a bad failure moves the clock one step past the plan at most, and no further than two before the low point" do
    assert_equal({ "kind" => "clock", "step" => 2 }, effects(move, d20: 3, clock_step: 1, planned_clock: 1).last)
    assert_equal({ "kind" => "clock", "step" => 1 }, effects(move, d20: 1, clock_step: 0, planned_clock: 0).last)
    assert_no_clock effects(move, d20: 7, clock_step: 1, planned_clock: 1)
    assert_no_clock effects(move, d20: 3, clock_step: 1, planned_clock: 0)
    assert_no_clock effects(move, d20: 3, clock_step: 2, planned_clock: 2)
    assert_equal({ "kind" => "clock", "step" => 3 }, effects(move, d20: 3, clock_step: 2, planned_clock: 2, before_low_point: false).last)
  end

  private
    def grade(d20:, total:, target: 10) = Roll::Rules.grade(d20:, total:, target:)

    def harm(grade, max_hp: 30, tone: "balanced", length: "short")
      Roll::Rules.harm(max_hp:, grade:, tone: GameSession::Tone.fetch(tone), length: GameSession::Length.fetch(length))
    end

    def move(target: 10, risk_kind: "health", risk_name: nil, reward_kind: "none", reward_name: nil)
      Choice.new(label: "Go", stat: "strength", target:, risk_kind:, risk_name:, reward_kind:, reward_name:)
    end

    def effects(move, d20:, clock_step: 0, planned_clock: 1, before_low_point: true, breather: false)
      sheet = Character::Sheet.new(hp: 30, max_hp: 30, items: [ { name: "Rope", kind: "aid", amount: 2 } ], setbacks: [])
      state = Roll::Rules::State.new(tone: GameSession::Tone.fetch("balanced"), length: GameSession::Length.fetch("short"),
        clock_step:, planned_clock:, before_low_point:, breather:)
      Roll::Rules.effects(move:, sheet:, d20:, total: d20, state:)
    end

    def assert_no_clock(effects)
      assert_empty effects.select { it["kind"] == "clock" }
    end
end
