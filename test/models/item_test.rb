require "test_helper"

class ItemTest < ActiveSupport::TestCase
  setup do
    @potion = items(:healing_potion)
    @character = @potion.character
  end

  test "drinking a potion heals up to max health and spends it" do
    @character.update! hp: 20

    assert_equal 7, @potion.use
    assert_equal 27, @character.reload.hp
    assert_not @potion.usable?
  end

  test "healing never exceeds max health" do
    @character.update! hp: @character.max_hp - 2

    assert_equal 2, @potion.use
    assert_equal @character.max_hp, @character.reload.hp
  end

  test "a spent item cannot be used again, even from a stale copy" do
    @character.update! hp: 10
    stale = Item.find(@potion.id)
    @potion.use

    assert_raises(Item::Unusable) { stale.use }
    assert_equal 17, @character.reload.hp
  end

  test "a fallen hero cannot drink their way back up" do
    @character.update! hp: 0

    assert_raises(Item::Unusable) { @potion.use }
    assert @potion.reload.usable?
  end

  test "an aid is used only on the roll at hand" do
    aid = items(:inn_ledger)
    assert_not aid.ready?
    assert_raises(Item::Unusable) { aid.use }

    game = write_plot(game_sessions(:ilker_solo))
    game.scenes.create! position: 1, active_player: players(:ilker_solo_host), state: :rolling
    assert aid.reload.ready?
    assert_equal 0, aid.use
    assert_not aid.usable?
  end

  test "spent items drop out of the carried inventory but stay on record" do
    @potion.use

    assert_not_includes @character.items.carried, @potion
    assert_includes @character.items, @potion
    assert_includes Item.used_since(1.minute.ago), @potion
  end

  test "the summary tells what the item gives" do
    assert_equal "Healing potion (+7 ❤)", @potion.summary
    assert_equal "Inn ledger (+2)", items(:inn_ledger).summary
  end
end
