require "test_helper"

class GameSession::ProgressingTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  test "each length sets its scenes' jobs by position" do
    assert_equal %w[hook clock bond reversal clock low_point showdown], kinds("short")
    assert_equal %w[hook bond clock complication complication reversal breather clock complication complication low_point showdown], kinds("medium")
    assert_equal %w[hook bond complication clock complication complication reversal breather complication clock complication complication
                    reversal breather complication complication low_point showdown], kinds("long")
  end

  test "turns pass in join order, the bond scene goes to the opening hero, and the turns then carry on" do
    room = ready_room
    7.times { room.advance }

    assert_equal %w[Ilker Deniz Ilker Ilker Deniz Ilker], room.scenes.chronological.first(6).map { it.active_player.character.name }
  end

  test "a fallen hero rises when the turns reach them, and the scene goes to the next one standing" do
    room = ready_room
    advance_to room, 4
    guest = players(:deniz_room_guest)
    guest.character.update! hp: 0

    scene = advance_to(room, 5)

    assert_equal players(:ilker_room_host), scene.active_player
    assert_equal({ "risen" => [ "Deniz" ] }, scene.events.slice("risen"))
    assert_equal (guest.character.max_hp / 4.0).ceil, guest.character.reload.hp
    assert_match "[Risen] Deniz is back up, at #{guest.character.hp} health.", scene.report_lines.join
  end

  test "a fallen opening hero leaves the bond scene to the turns" do
    room = ready_room
    advance_to room, 2
    players(:ilker_room_host).character.update! hp: 0

    assert_equal players(:deniz_room_guest), advance_to(room, 3).active_player
  end

  test "the showdown goes to the standing hero who rolled least, the earlier in the turns on a tie" do
    room = ready_room
    advance_to room, 6
    host, guest = players(:ilker_room_host), players(:deniz_room_guest)
    2.times { record_roll room, host }
    record_roll room, guest

    assert_equal guest, advance_to(room, 7).active_player
  end

  test "a chosen hero's showdown is theirs while they stand" do
    room = ready_room(bond: "chosen")
    advance_to room, 6
    record_roll room, players(:ilker_room_host)

    assert_equal players(:ilker_room_host), advance_to(room, 7).active_player
  end

  test "the clock steps up at its scenes and at the low point, unless a failure brought it there already" do
    game = solo_game

    assert_equal({ "clock" => 1 }, advance_to(game, 2).events.slice("clock"))
    assert_equal 1, game.reload.clock_step
    game.update! clock_step: 2
    assert_nil advance_to(game, 5).events["clock"]
    assert_equal({ "clock" => 3 }, advance_to(game, 6).events.slice("clock"))
    assert_equal 3, game.reload.clock_step
  end

  test "a reversal turns its person to the side the plot says" do
    game = solo_game
    scene = advance_to(game, 4)

    assert_equal({ "who" => "Oren", "turn" => "lost", "was" => nil }, scene.events["turn"])
    assert_equal "lost", game.reload.standing_of("Oren")
    assert_match "Oren is lost to them", scene.report_lines.join
  end

  test "a friend opposed turns the bond's person against the heroes at the first reversal" do
    game = solo_game(turn: {})
    game.update! twist: "friend_opposed"

    advance_to game, 4
    assert_equal "against", game.reload.standing_of("Bera")
    assert_equal({ "who" => "Bera", "turn" => "against", "was" => "with" }, game.current_scene.events["turn"])
  end

  test "edges come into reach one by one from their scenes, never in a breather or the showdown" do
    game = solo_game
    assert_nil game.edge_in_reach(1)
    assert_equal 1, game.edge_in_reach(2)
    game.update! edges_won: 1
    assert_nil game.edge_in_reach(2)
    assert_equal 2, game.edge_in_reach(3)
    game.update! edges_won: 2
    assert_equal 3, game.edge_in_reach(6)
    assert_nil game.edge_in_reach(7)
    game.update! edges_won: 3
    assert_nil game.edge_in_reach(6)

    medium = plotted_game(length: "medium")
    medium.update! edges_won: 2
    assert_nil medium.edge_in_reach(7)
    assert_equal 3, medium.edge_in_reach(9)
  end

  test "anyone can be won over but the heart of it, those already with them or lost, and those a later reversal turns" do
    game = solo_game(turn: { "who" => "Oren", "turn" => "against" })

    assert_equal %w[Sela], game.winnable(3)
    game.update! standings: game.standings.merge("Oren" => "against")
    assert_equal %w[Oren Sela], game.winnable(5)
    game.update! standings: game.standings.merge("Sela" => "lost")
    assert_equal %w[Oren], game.winnable(5)
  end

  test "a roll's standing never moves the heart of it or someone lost" do
    game = solo_game
    game.take [ { "kind" => "standing", "name" => "Tamsin", "side" => "with" }, { "kind" => "standing", "name" => "Sela", "side" => "with" } ]
    game.update! standings: game.standings.merge("Oren" => "lost")
    game.take [ { "kind" => "standing", "name" => "Oren", "side" => "with" }, { "kind" => "standing", "name" => "Bera", "side" => "neutral" }, { "kind" => "edge" } ]

    assert_equal({ "Sela" => "with", "Oren" => "lost" }, game.standings)
    assert_equal 1, game.edges_won
  end

  test "the showdown leans on the edges won, who stands where, and the party's health" do
    game = solo_game
    hero = game.host.character

    game.update! edges_won: 2
    assert_equal 4, game.edge_modifier
    game.update! edges_won: 1
    assert_equal 2, game.edge_modifier

    game.update! standings: { "Bera" => "with", "Sela" => "with", "Oren" => "with", "Tamsin" => "lost" }
    assert_equal 2, game.standing_modifier
    game.update! standings: { "Bera" => "against", "Sela" => "lost" }
    assert_equal(-1, game.standing_modifier)

    assert_equal 3, game.vigor
    hero.update! hp: hero.max_hp / 2
    assert_equal 1, game.vigor
    hero.update! hp: 0
    assert_equal 0, game.vigor
  end

  test "the showdown roll carries its terms and decides the story" do
    game = solo_game
    game.update! edges_won: 3
    scene = advance_to(game, 7)
    scene.update! state: :choosing
    scene.offer title: "T", location: "Keep", choices: [ { label: "Fight" }, { label: "Bargain" } ]
    scene.choices.first.choose

    with_die(4) { assert_enqueued_with(job: Scene::NarrateJob, args: [ scene ]) { scene.roll_dice by: game.host } }

    roll = scene.reload.roll
    assert_equal [ 6, 1, 3 ], [ roll.edge_modifier, roll.standing_modifier, roll.vigor ]
    assert_equal 4 + 4 + 6 + 1 + 3, roll.total
    assert_empty roll.effects
    assert game.reload.outcome_defeat?, "#{roll.total} misses nineteen"
    assert_equal 7, game.scenes.count
  end

  test "naming the wrong person in a mystery is a defeat with no roll" do
    game = solo_game(card: "mining_town dry_well indebted_smith")
    scene = advance_to(game, 7)
    scene.update! state: :choosing
    scene.offer title: "T", location: "Mill", choices: [ { label: "Accuse Tamsin" }, { label: "Accuse Oren" }, { label: "Accuse Sela" } ]

    scene.choices.find_by!(reward_name: "Oren").choose

    assert scene.reload.played?
    assert_nil scene.roll
    assert game.reload.outcome_defeat?
    assert_match "[Wrong accusation] Ilker named Oren, and it was not them.", scene.epilogue_lines.first
  end

  test "naming the heart of it still takes a roll" do
    game = solo_game(card: "mining_town dry_well indebted_smith")
    scene = advance_to(game, 7)
    scene.update! state: :choosing
    scene.offer title: "T", location: "Mill", choices: [ { label: "Accuse Tamsin" }, { label: "Accuse Oren" }, { label: "Accuse Sela" } ]

    scene.choices.find_by!(reward_name: "Tamsin").choose
    assert scene.reload.rolling?
    with_die(20) { scene.roll_dice by: game.host }
    assert game.reload.outcome_victory?
  end

  test "the story ends in defeat once no hero is left standing" do
    game = solo_game
    scene = advance_to(game, 2)
    game.host.character.update! hp: 1
    scene.update! state: :choosing
    scene.offer title: "T", location: "Mill", choices: [ { label: "Lift", stat: "strength", reward: { kind: "edge" } }, { label: "Look", stat: "wisdom" } ]
    scene.choices.second.choose

    with_die(1) { scene.roll_dice by: game.host }

    assert game.reload.outcome_defeat?
    assert_equal 2, game.scenes.count
    assert_includes scene.epilogue_lines, "Ilker falls, and no hero is left standing."
  end

  private
    def kinds(length)
      game = GameSession.new(length:, card: "fishing_village missing_child weather_reader")
      (1..game.length.scenes).map { Scene.new(game_session: game, position: it).kind }
    end

    def solo_game(**plot)
      plotted_game(**plot).tap { ready_hero it.host }
    end

    def ready_room(bond: "debt")
      room = write_plot(game_sessions(:ilker_room))
      room.update! bond: bond
      room.players.each { ready_hero it }
      room.start
      room
    end

    def record_roll(game, player)
      scene = game.current_scene
      choice = scene.choices.create! label: "Go #{scene.choices.count}", stat: "strength", target: 10
      Roll.insert!({ choice_id: choice.id, player_id: player.id, value: 10, effects: [] })
    end
end
