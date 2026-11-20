require "test_helper"

class ScenesHelperTest < ActionView::TestCase
  test "the stakes tell what a move may win or cost in plain words, and leave out the health every move risks" do
    assert_empty stakes_lines(Choice.new(reward_kind: "none", risk_kind: "health"))
    assert_equal [ "If it works, you may win an edge" ], stakes_lines(Choice.new(reward_kind: "edge", risk_kind: "health"))
    assert_equal [ "If it goes wrong, Narin may turn against you" ], stakes_lines(Choice.new(risk_kind: "standing", risk_name: "Narin"))
    assert_equal [ "If it works, you may find something useful", "If it goes wrong, you may be off your game for a while" ],
      stakes_lines(Choice.new(reward_kind: "aid", reward_name: "Delivery ledger", risk_kind: "setback", risk_name: "Buried in sums"))
  end
end
