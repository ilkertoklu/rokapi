require "test_helper"

class CharacterTest < ActiveSupport::TestCase
  setup do
    @player = players(:ilker_without_character_host)
    @base = Character::Klass.fetch("warrior").base_stats
  end

  test "class base stats are balanced and complete" do
    sums = Character::Klass.all.map { |klass| klass.base_stats.values.sum }
    assert_equal 1, sums.uniq.size

    Character::Klass.all.each do |klass|
      assert_equal Character::Stat.keys.sort, klass.base_stats.keys.sort
    end
  end

  test "valid character derives hp from class and constitution" do
    character = @player.create_character!(
      race: "human", klass: "warrior", background: "soldier",
      stats: @base.merge("strength" => 16, "constitution" => 15, "charisma" => 14)
    )

    assert_equal 26 + (15 - 10), character.max_hp
    assert_equal character.max_hp, character.hp
  end

  test "rejects allocations that do not spend exactly the free points" do
    assert_not build_character(@base).valid?
    assert_not build_character(@base.merge("strength" => 18, "agility" => 15)).valid?
  end

  test "rejects stats below class base or above the cap" do
    assert_not build_character(@base.merge("strength" => 13, "agility" => 18)).valid?
    assert_not build_character(@base.merge("strength" => 20)).valid?
  end

  test "every class suggests spending its free points on its strongest stats, up to the cap" do
    assert_equal @base.merge("strength" => 18, "constitution" => 15), Character::Klass.fetch("warrior").suggested_stats

    Character::Klass.all.each do |klass|
      assert build_character(klass.suggested_stats).tap { it.klass = klass.key }.valid?, klass.key
    end
  end

  test "bonus_for follows the modifier formula" do
    character = characters(:ilker_hero)

    assert_equal 3, character.bonus_for("strength")
    assert_equal(-1, character.bonus_for("intelligence"))
    assert_equal 1, character.bonus_for("wisdom")
  end

  test "only a healer starts with an item: a potion" do
    healer = @player.create_character! race: "human", klass: "healer", background: "soldier", stats: Character::Klass.fetch("healer").suggested_stats
    assert_equal [ [ "Healing potion", "heal", 6 ] ], healer.items.pluck(:name, :kind, :hp_effect)

    warrior = players(:deniz_room_guest).create_character! race: "human", klass: "warrior", background: "soldier", stats: @base.merge("strength" => 18, "constitution" => 15)
    assert_empty warrior.items
  end

  test "the starting gear and the identity speak the language of the game, not of the page" do
    @player.game_session.update! locale: "tr"

    character = I18n.with_locale(:en) do
      @player.create_character! race: "human", klass: "healer", background: "soldier", stats: Character::Klass.fetch("healer").suggested_stats
    end

    assert_equal [ "Şifa iksiri" ], character.items.pluck(:name)
    assert_equal I18n.t("character.gear.healing_potion.name", locale: :tr), character.items.first.name
    assert_equal "insan şifacı (background: asker)", character.identity
  end

  test "a hero is named after their player" do
    character = @player.create_character! race: "human", klass: "warrior", background: "soldier", stats: @base.merge("strength" => 18, "constitution" => 15)
    assert_equal "Ilker", character.name
  end

  test "a setback from a roll lasts two rolls, renews its namesake, and keeps at most two" do
    character = characters(:ilker_hero)
    character.apply [ { "kind" => "setback", "name" => "Shaken", "amount" => -1 } ]
    character.apply [ { "kind" => "setback", "name" => "Shaken", "amount" => -2 } ]

    assert_equal [ [ "Shaken", -2, 2 ] ], character.setbacks.pluck(:name, :modifier, :turns_left)

    character.apply [ { "kind" => "setback", "name" => "Bruised", "amount" => -1 }, { "kind" => "setback", "name" => "Soaked", "amount" => -1 } ]
    assert_equal %w[Bruised Soaked], character.setbacks.reload.pluck(:name), "the oldest gives way"
  end

  test "a roll's effects land on the sheet" do
    character = characters(:ilker_hero)
    character.apply [ { "kind" => "harm", "amount" => 5 }, { "kind" => "lose_item", "name" => "Inn ledger" },
                      { "kind" => "gain_item", "name" => "Tonic", "item" => "heal", "amount" => 6 } ]

    assert_equal 26, character.hp
    assert_equal [ "Longsword", "Healing potion", "Tonic" ], character.items.carried.pluck(:name)
    assert_equal "26/31 health; carries Longsword (+2 to one roll), Healing potion (heals 7), Tonic (heals 6)", character.sheet.to_s
  end

  test "losing takes a carried item, never a spent one" do
    character = characters(:ilker_hero)
    items(:healing_potion).use

    character.lose_item "Healing potion"

    assert character.items.exists?(name: "Healing potion"), "a spent item is history, not inventory"
    assert_not character.sheet.carries?("Healing potion")
  end

  test "damage and healing stay within 0 and max hp" do
    character = characters(:ilker_hero)

    character.adjust_hp(-99)
    assert_equal 0, character.hp
    assert character.fallen?

    character.adjust_hp(99)
    assert_equal character.max_hp, character.hp
  end

  test "a fallen hero rises with a quarter of their health" do
    character = characters(:ilker_hero)
    character.update! hp: 0

    character.rise
    assert_equal 8, character.hp
  end

  test "the best stat leads the showdown" do
    assert_equal "strength", characters(:ilker_hero).best_stat
    assert_equal "wisdom", characters(:deniz_hero).best_stat
  end

  test "race and class name the character in short" do
    assert_equal "Human · Warrior", characters(:ilker_hero).race_and_klass
  end

  test "rejects unknown options" do
    character = build_character(@base.merge("strength" => 20), race: "orc")
    assert_not character.valid?
    assert character.errors[:race].any?
  end

  private
    def build_character(stats, race: "human")
      @player.build_character(race: race, klass: "warrior", background: "soldier", stats: stats)
    end
end
