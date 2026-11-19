require "test_helper"

class RollTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @game = plotted_game
    ready_hero @game.host, klass: "healer"
    @hero = @game.host.character
    @scene = advance_to(@game, 2)
    @scene.update! state: :choosing
    @scene.offer title: "T", location: "Mill", choices: [
      { label: "Wade the ford", stat: "wisdom", reward: { kind: "edge" } },
      { label: "Court Sela", stat: "charisma", difficulty: "hard", risk: { kind: "bane", name: "Shaken" }, reward: { kind: "standing", name: "Sela" } }
    ]
  end

  test "a roll adds the ability, the statuses and an aid used on it" do
    @hero.status_effects.create! name: "Bruised", modifier: -1, turns_left: 1
    @hero.items.create! name: "Rope", kind: "aid", hp_effect: 2
    choose "Wade the ford"
    @hero.items.find_by!(name: "Rope").use

    roll = roll_with(9)

    assert_equal [ 9, 4, -1, 2, 0, 0, 0 ], [ roll.value, roll.modifier, roll.status_modifier, roll.item_modifier, roll.edge_modifier, roll.standing_modifier, roll.vigor ]
    assert_equal 14, roll.total
    assert_equal "success", roll.grade
    assert_empty @hero.status_effects.reload, "a status spends a roll"
  end

  test "a won edge is counted, and the story moves to its next scene" do
    choose "Wade the ford"
    roll = nil
    assert_enqueued_with(job: Scene::NarrateJob) { roll = roll_with(12) }

    assert roll.edge_won?
    assert_equal 1, @game.reload.edges_won
    assert @scene.reload.played?
    assert_equal 3, @game.current_scene.position
    assert roll.unseen?

    roll.acknowledge
    assert roll.reload.acknowledged?
  end

  test "winning someone over stands them with the heroes; a failure pays the risk on the sheet" do
    choose "Court Sela"
    roll_with(20)
    assert_equal "with", @game.reload.standing_of("Sela")
    assert roll_with_scene_reset

    assert_equal [ [ "Shaken", -2, 2 ] ], @hero.status_effects.pluck(:name, :modifier, :turns_left)
  end

  test "the grade is named in the page language" do
    choose "Wade the ford"
    roll = roll_with(20)

    assert_equal "critical", roll.grade
    assert roll.critical?
    assert_equal I18n.t("roll.grades.critical"), roll.grade_label
  end

  private
    def choose(label)
      @scene.choices.find_by!(label:).choose
    end

    def roll_with(value)
      with_die(value) { @scene.roll_dice by: @game.host }
      @scene.reload.roll
    end

    def roll_with_scene_reset
      @scene = @game.reload.current_scene
      @scene.update! state: :choosing
      @scene.offer title: "T", location: "Mill", choices: [
        { label: "Lift", stat: "strength", reward: { kind: "edge" } },
        { label: "Court Oren", stat: "charisma", difficulty: "hard", risk: { kind: "bane", name: "Shaken" } }
      ]
      choose "Court Oren"
      roll_with(2)
    end
end
