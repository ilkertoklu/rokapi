require "test_helper"

class Scene::CuedTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  test "the opening first tells where the hero is and why, shows the bond without its ask, and a chosen one shows their gift" do
    beat = solo_game.current_scene.beat

    assert_match "open on where Ilker is and why they came", beat
    assert_match "two or three sentences of Ilker's own memory tell plainly what the bond is about", beat
    assert_match "what it asks waits for its own scene", beat
    assert_match "the gift shows itself", solo_game(bond: "chosen").current_scene.beat
  end

  test "a clock scene moves the trouble on and plays its pressure, by how its person stands" do
    game = solo_game
    scene = advance_to(game, 2)

    assert_equal "the trouble moves on: the granary empties; Bera, who stands with the heroes, needs something: asks 1", scene.beat
    assert_equal "[Edge 1 is in reach: only one move goes after it, through what Bera needs.]", scene.edge_line
    assert_equal "[A move may go after winning Oren or Sela over, by what they want or fear.]", scene.win_over_line

    game.update! standings: {}
    assert_equal "the trouble moves on: the granary empties; Bera acts: blocks 1", scene.beat
    assert_equal "[Edge 1 is in reach: only one move goes after it, through what Bera does.]", scene.edge_line
  end

  test "a pressure whose person is lost leaves the clock to press again" do
    game = solo_game
    scene = advance_to(game, 5)
    assert_equal "Sela", scene.pressure["who"]

    game.update! standings: game.standings.merge("Sela" => "lost")
    assert_no_match "Sela", scene.beat
    assert_match "the trouble presses again: the millers leave", scene.beat
  end

  test "the bond scene asks the opening hero what the bond asks, or presses again once they are gone" do
    game = solo_game
    scene = advance_to(game, 3)

    assert_equal "Bera, who stands with the heroes, asks of Ilker what the bond asks: carry the debt to the keep.", scene.beat
    assert_match "through what Bera asks", scene.edge_line

    game.host.update! user: nil
    assert_equal "the trouble presses again: the granary empties", scene.beat
  end

  test "a reversal that takes a friend lets it cost" do
    game = solo_game(turn: { "who" => "Bera", "turn" => "lost" }, tie: "Sela")
    game.update! standings: { "Sela" => "with", "Bera" => "with" }

    assert_equal "the reversal: the reversal 1. The person at the heart of it is in the scene; Bera is lost to the heroes, though they stood with them: let it cost.",
      advance_to(game, 4).beat
  end

  test "a breather takes stock with the person the reversal turned" do
    game = plotted_game(length: "medium", turn: { "who" => "Oren", "turn" => "against" })
    ready_hero game.host

    assert_match "the heroes take stock with Oren, who says what they want or fear now", advance_to(game, 7).beat
  end

  test "the low point plays its card, and falls back when the card cannot be played" do
    game = solo_game
    scene = advance_to(game, 6)

    game.update! low_point: "cost"
    assert_match "the snow comes; and Bera pays for standing with them.", scene.beat
    game.update! standings: {}
    assert_match "two of the things the showdown puts in the balance are set against each other", scene.beat, "with no friend to pay, a dilemma"
    game.update! low_point: "bond", standings: { "Bera" => "with" }
    assert_match "what Ilker's bond asks, promised or refused, through Bera", scene.beat
  end

  test "the showdown weighs what was won and who stands where" do
    game = solo_game
    game.update! edges_won: 1, standings: { "Bera" => "with", "Sela" => "against" }
    scene = advance_to(game, 7)

    assert_match "one move gives up what the bond asks", scene.beat
    assert_equal "[Showdown] Won: edge 1. Never won: edges 2 and 3. With them: Bera. Against them: Sela.", scene.showdown_line
    assert_nil scene.edge_line
    assert_nil scene.win_over_line
  end

  test "a mystery shows each person's doubt the first time they move" do
    game = solo_game(card: "mining_town dry_well indebted_smith")

    assert_match "; Bera is seen seen near the wheel", advance_to(game, 2).beat
    assert_no_match "seen near the wheel", advance_to(game, 3).beat
    assert_match "; Oren is seen seen near the wheel", advance_to(game, 4).beat
  end

  test "the next cue reports the roll, an edge won on a near miss, and the hero's health" do
    game = solo_game
    roll_on advance_to(game, 2), "Lift the gate", die: 4

    scene = game.reload.current_scene
    assert_equal [ "[Roll] Ilker tried \"Lift the gate\": a failure. Ilker loses 5 health.", "[Won] Even so, it wins edge 1." ], scene.report_lines
    assert_equal "Ilker's turn. 26/31 health; carries nothing", scene.turn_line

    cue = scene.cue
    assert cue.start_with?("Scene 3 of 7. The scene's job: Bera, who stands with the heroes, asks of Ilker")
    assert_includes cue, "[Edge 2 is in reach"
  end

  test "a bad failure reports the trouble moving on, and a fallen hero" do
    room = write_plot(game_sessions(:ilker_room))
    room.players.each { ready_hero it }
    room.start
    players(:deniz_room_guest).character.update! hp: 3
    roll_on advance_to(room, 2), "Look around", die: 1

    lines = room.reload.current_scene.report_lines
    assert_includes lines, "[Worse] That failure lets the trouble move on: the millers leave."
    assert_includes lines, "[Fallen] Deniz is down, alive, and misses a turn."
  end

  test "the epilogue tells the outcome, what carried it, and returns to the bond" do
    game = solo_game
    game.update! edges_won: 3
    scene = advance_to(game, 7)
    scene.update! state: :choosing
    scene.offer title: "T", location: "Keep", choices: [ { label: "Fight" }, { label: "Bargain" } ]
    scene.choices.first.choose
    with_die(6) { scene.roll_dice by: game.host }

    lines = scene.reload.epilogue_lines
    assert_equal "[Roll] Ilker tried \"Fight\": a success.", lines.first
    assert_includes lines, "[Showdown] What they had won carried it."
    assert_includes lines, "The story ends in victory."
    assert_includes lines, "Won: edges 1, 2, and 3."
    assert_match "with the opening hero's bond as the story leaves it", lines.last
    assert scene.concluding?
    assert_equal scene.epilogue_lines.join("\n"), scene.cue
  end

  private
    def solo_game(**options)
      plot = options.extract!(:turn, :tie, :card, :bond)
      plotted_game(**plot.slice(:card, :bond), **plot.slice(:turn, :tie)).tap { ready_hero it.host }
    end

    def roll_on(scene, label, die:)
      scene.update! state: :choosing
      scene.offer title: "T", location: "Mill", choices: [
        { label: "Lift the gate", stat: "strength", reward: { kind: "edge" } },
        { label: "Look around", stat: "wisdom", difficulty: "hard" }
      ]
      scene.choices.find_by!(label:).choose
      with_die(die) { scene.roll_dice by: scene.active_player }
    end
end
