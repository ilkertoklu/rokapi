require "test_helper"

class StatusEffectTest < ActiveSupport::TestCase
  setup do
    @character = characters(:ilker_hero)
  end

  test "a status counts down its rolls and expires" do
    status = @character.status_effects.create! name: "Shaken", modifier: -1, turns_left: 2

    status.tick
    assert_equal 1, status.reload.turns_left

    status.tick
    assert_not StatusEffect.exists?(status.id)
  end

  test "statuses sum into the character's dice modifier" do
    @character.status_effects.create! name: "Shaken", modifier: -1, turns_left: 2
    @character.status_effects.create! name: "Bruised", modifier: -2, turns_left: 1

    assert_equal(-3, @character.status_modifier)
    assert_equal "Bruised (-2, 1 turn)", @character.status_effects.last.summary
  end
end
