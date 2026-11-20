require "test_helper"

class SetbackTest < ActiveSupport::TestCase
  setup do
    @character = characters(:ilker_hero)
  end

  test "a setback counts down its rolls and expires" do
    status = @character.setbacks.create! name: "Shaken", modifier: -1, turns_left: 2

    status.tick
    assert_equal 1, status.reload.turns_left

    status.tick
    assert_not Setback.exists?(status.id)
  end

  test "setbacks sum into the character's dice modifier" do
    @character.setbacks.create! name: "Shaken", modifier: -1, turns_left: 2
    @character.setbacks.create! name: "Bruised", modifier: -2, turns_left: 1

    assert_equal(-3, @character.setback_modifier)
    assert_equal "Bruised (-2, 1 turn)", @character.setbacks.last.summary
  end

  test "a setback only ever holds a hero back" do
    assert_raises(ActiveRecord::StatementInvalid) { @character.setbacks.create! name: "Lifted", modifier: 1, turns_left: 2 }
  end
end
