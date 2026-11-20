require "test_helper"

class Scene::OfferingTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @game = plotted_game
    ready_hero @game.host
  end

  test "blank difficulty, risk and reward become medium, health and nothing, and names nothing needs are dropped" do
    scene = @game.current_scene
    scene.offer title: " The  Mill ", location: "Mill", choices: [
      { label: "Lift the gate", stat: "strength" },
      { label: "Read the ledger", stat: "intelligence", difficulty: "hard", risk: { kind: "health", name: "Arm" }, reward: { kind: "none", name: "x" } }
    ]

    lift, read = scene.reload.choices
    assert_equal "The Mill", scene.title
    assert_equal [ 10, "health", nil, "none", nil ], [ lift.target, lift.risk_kind, lift.risk_name, lift.reward_kind, lift.reward_name ]
    assert_equal [ 13, nil, nil ], [ read.target, read.risk_name, read.reward_name ]
  end

  test "a rewarded move is never easy" do
    scene = @game.current_scene
    scene.offer title: "T", location: "Mill", choices: [
      { label: "Grab the rope", stat: "strength", difficulty: "easy", reward: { kind: "aid", name: "Rope" } },
      { label: "Walk", stat: "agility", difficulty: "easy" }
    ]

    assert_equal [ "medium", "easy" ], scene.choices.map(&:difficulty)
  end

  test "a standing goes only to someone who can still move, matched by whole name, else the move risks health or wins nothing" do
    scene = @game.current_scene
    scene.offer title: "T", location: "Mill", choices: [
      { label: "Court Sela", stat: "charisma", risk: { kind: "standing", name: "Nobody" }, reward: { kind: "standing", name: "Sela the miller" } },
      { label: "Court Bera", stat: "wisdom", risk: { kind: "standing", name: "Oren" }, reward: { kind: "standing", name: "Bera" } },
      { label: "Court Tamsin", stat: "strength", risk: { kind: "standing", name: "Tamsin" }, reward: { kind: "standing", name: "Tamsin" } }
    ]

    sela, bera, tamsin = scene.choices
    assert_equal [ "health", nil, "standing", "Sela" ], [ sela.risk_kind, sela.risk_name, sela.reward_kind, sela.reward_name ]
    assert_equal [ "standing", "Oren", "none", nil ], [ bera.risk_kind, bera.risk_name, bera.reward_kind, bera.reward_name ], "Bera already stands with them"
    assert_equal [ "health", "none" ], [ tamsin.risk_kind, tamsin.reward_kind ], "the heart of it never changes sides"
  end

  test "losing an item the hero does not carry risks health instead" do
    scene = @game.current_scene
    scene.offer title: "T", location: "Mill", choices: [
      { label: "Swing", stat: "strength", risk: { kind: "lose_item", name: "Lantern" } },
      { label: "Dodge", stat: "agility", risk: { kind: "setback", name: "" } }
    ]

    assert_equal [ "health", "health" ], scene.choices.map(&:risk_kind)
  end

  test "an edge in reach takes exactly one move after it" do
    scene = advance_to(@game, 2)
    assert_equal 1, scene.edge_in_reach

    assert_offer_refused scene, /Exactly one move goes after the edge/, [ move("Lift", "strength"), move("Look", "wisdom") ]
    assert_offer_refused scene, /Exactly one move/, [ move("Lift", "strength", reward: { kind: "edge" }), move("Look", "wisdom", reward: { kind: "edge" }) ]

    scene.offer title: "T", location: "Mill", choices: [ move("Lift", "strength", reward: { kind: "edge" }), move("Look", "wisdom") ]
    assert_equal [ true, false ], scene.choices.map(&:edge?)
  end

  test "no move goes after an edge out of reach" do
    assert_offer_refused @game.current_scene, /No edge is in reach/, [ move("Lift", "strength", reward: { kind: "edge" }), move("Look", "wisdom") ]
  end

  test "an offer needs two or three moves on different abilities, and a refusal keeps nothing" do
    scene = @game.current_scene
    assert_offer_refused scene, /two or three moves/, [ move("Lift", "strength") ]
    assert_offer_refused scene, /different ability/, [ move("Lift", "strength"), move("Push", "strength") ]
    assert_offer_refused scene, /"Think" needs one of the abilities/, [ move("Lift", "strength"), move("Think", nil) ]
    assert_nil scene.reload.title
  end

  test "a scene keeps the first offer it took" do
    scene = @game.current_scene
    scene.offer title: "T", location: "Mill", choices: [ move("Lift", "strength"), move("Look", "wisdom") ]
    scene.offer title: "Other", location: "Ford", choices: [ move("Run", "agility"), move("Hide", "wisdom") ]

    assert_equal [ "Lift", "Look" ], scene.reload.choices.map(&:label)
    assert_equal "T", scene.title
  end

  test "a breather offers no edge or reward beyond a standing, and risks only a standing or a condition" do
    game = plotted_game(length: "medium")
    ready_hero game.host
    scene = advance_to(game, 7)
    assert scene.breather?
    assert_nil scene.edge_in_reach

    scene.offer title: "T", location: "Mill", choices: [
      move("Rest", "constitution", reward: { kind: "aid", name: "Rope" }),
      move("Talk to Sela", "charisma", risk: { kind: "standing", name: "Bera" }, reward: { kind: "standing", name: "Sela" })
    ]

    rest, talk = scene.choices
    assert_equal [ "setback", "Shock", "none" ], [ rest.risk_kind, rest.risk_name, rest.reward_kind ]
    assert_equal [ "standing", "Bera", "standing", "Sela" ], [ talk.risk_kind, talk.risk_name, talk.reward_kind, talk.reward_name ]
  end

  test "the showdown move takes the hero's best ability against nineteen, whatever the narrator set" do
    scene = advance_to(@game, 7)
    scene.offer title: "T", location: "Keep", choices: [ move("Fight", "charisma", difficulty: "easy", reward: { kind: "aid", name: "Rope" }), { label: "Bargain" } ]

    assert_equal [ [ "strength", 19, nil, nil ] ] * 2, scene.choices.map { [ it.stat, it.target, it.risk_kind, it.reward_kind ] }
    assert_equal [ { label: "Fight" }, { label: "Bargain" } ], scene.choices.map(&:as_offered)
  end

  test "a mystery ends on three accusations of different people in the cast, one of them the heart of it" do
    game = plotted_game(card: "mining_town dry_well indebted_smith")
    ready_hero game.host
    scene = advance_to(game, 7)
    assert scene.accusing?

    assert_offer_refused scene, /Offer three moves/, [ { label: "Accuse Tamsin" }, { label: "Accuse Oren" } ]
    assert_offer_refused scene, /must name exactly one person/, [ { label: "Accuse Tamsin and Oren" }, { label: "Accuse Sela" }, { label: "Accuse Bera" } ]
    assert_offer_refused scene, /Each move names a different person/, [ { label: "Accuse Oren" }, { label: "Accuse Sela" }, { label: "Accuse Bera" } ]
    assert_offer_refused scene, /Each move names a different person/, [ { label: "Accuse Tamsin" }, { label: "Blame Tamsin" }, { label: "Accuse Bera" } ]

    scene.offer title: "T", location: "Mill", choices: [ { label: "Accuse Tamsin" }, { label: "Accuse Oren" }, { label: "Accuse Sela" } ]
    assert_equal %w[Oren Sela Tamsin], scene.choices.map(&:accused).sort
  end

  test "the tool hands back the offer as kept, or why it was refused" do
    scene = @game.current_scene
    tool = Narrator::OfferChoices.new(scene)

    refused = tool.execute(title: "T", location: "Mill", choices: [ move("Lift", "strength") ])
    assert_match "Offer two or three moves", refused[:error]

    offered = tool.execute(title: "T", location: "Mill", choices: [ move("Lift", "strength", difficulty: "easy", reward: { kind: "heal", name: "Tonic" }), move("Look", "wisdom") ])
    assert_equal({ label: "Lift", stat: "strength", difficulty: "medium", risk: { kind: "health" }, reward: { kind: "heal", name: "Tonic" } }, offered[:offered].first)
  end

  private
    def move(label, stat, **parts)
      { label:, stat: }.merge(parts)
    end

    def assert_offer_refused(scene, message, choices)
      error = assert_raises(ActiveRecord::RecordInvalid) { scene.offer(title: "Refused", location: "Mill", choices:) }
      assert_match message, error.message
      assert_empty scene.choices
      assert_empty scene.reload.choices
    end
end
