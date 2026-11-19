require "test_helper"
require "turbo/broadcastable/test_helper"

class GameSession::PlottedTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper, Turbo::Broadcastable::TestHelper

  test "a new game plots its story in the background" do
    game = nil
    assert_enqueued_with(job: GameSession::PlotJob) { game = unplotted_game }
    assert_not game.plot?
  end

  test "the plotter writes the plot once, and the bond's person starts with the heroes" do
    game = unplotted_game
    ready_hero game.host

    requests = stub_llm(plot_for(game).to_json) { game.plot_story }

    assert_equal "Tamsin", game.reload.heart
    assert_equal({ "Bera" => "with" }, game.standings)
    assert_equal "The Mill Wheel", game.title
    assert_match "Use none of these names: Ilker", requests.sole["instructions"]
    assert requests.sole.dig("text", "format", "schema").present?
    assert_equal 1, game.usages.count

    assert_empty stub_llm { game.plot_story }
  end

  test "while the plot is written, the opening scene shows what the narrator is doing" do
    game = unplotted_game
    ready_hero game.host

    broadcasts = capture_turbo_stream_broadcasts(game) { stub_llm(plot_for(game).to_json) { game.plot_story } }
    steps = broadcasts.select { it["target"] == "narration_scene_#{game.current_scene.id}" }.map { it.at_css(".narration__progress").text }

    assert_equal [ "Thinking the story through", "Preparing the final reckoning", "Reading the story over" ], steps
  end

  test "a name the plotter shortens or titles is read as the cast member it means" do
    game = unplotted_game
    ready_hero game.host

    stub_llm(plot_for(game, heart: "Old Tamsin", pressures: [ { "who" => "Sela the Smith", "does" => "d", "needs" => "n" } ] * 2).to_json) { game.plot_story }

    assert_equal "Tamsin", game.reload.heart
    assert_equal [ "Sela" ] * 2, game.pressures.pluck("who")
  end

  test "a plot that does not hold together is refused and not kept" do
    game = unplotted_game

    assert_raises(ActiveRecord::RecordInvalid) { stub_llm(plot_for(game, heart: "Bera").to_json) { game.plot_story } }
    assert_not game.reload.plot?
  end

  test "a plot holds its fields, its sizes and its names together" do
    game = unplotted_game
    ready_hero game.host

    assert_plot_valid game
    assert_plot_invalid game, "fields missing", title: ""
    assert_plot_invalid game, "wrong sizes", edges: [ "only one" ]
    assert_plot_invalid game, "wrong sizes", clock: [ "one", "two" ]
    assert_plot_invalid game, "names repeat", cast: %w[Bera Oren Sela Tamsin Sela]
    assert_plot_invalid game, "a hero's name in the cast", cast: %w[Bera Oren Ilker Tamsin]
    assert_plot_invalid game, "unknown names", tie: { "who" => "Nobody", "asks" => "x" }
    assert_plot_invalid game, "unknown names", pressures: [ { "who" => "Nobody", "does" => "d", "needs" => "n" } ] * 2
    assert_plot_invalid game, "the heart is tied or turned", tie: "Tamsin"
    assert_plot_invalid game, "the heart is tied or turned", turn: { "who" => "Tamsin", "turn" => "against" }
    assert_plot_invalid game, "a turn without a side", turn: { "who" => "Oren" }
    assert_plot_valid game, turn: {}
  end

  test "a mystery keeps its secrets and a doubt for everyone but the heart of it" do
    game = unplotted_game(card: "mining_town dry_well indebted_smith")

    assert_plot_valid game
    assert_plot_invalid game, "secrets missing", truth: ""
    assert_plot_invalid game, "doubts", doubts: [ { "who" => "Bera", "seen" => "x" } ]
  end

  test "a road has a place for each leg and one for the end, or ends at home" do
    place = GameSession::Place.all.find { it.troubles.include?("fever") }
    game = unplotted_game(card: "#{place.key} fever #{place.figures.first}")
    stops = [ { "name" => "Mill", "feature" => "x" }, { "name" => "Ford", "feature" => "y" }, { "name" => "Keep", "feature" => "z" } ]

    assert_plot_valid game, places: stops.first(3)
    assert_plot_invalid game, "the road's places", places: stops.first(2)
    game.bond = "home"
    assert_plot_valid game, places: stops.first(2)
  end

  test "the cast stays within the length's range" do
    game = unplotted_game
    assert_plot_invalid game, "cast size", cast: %w[Bera Oren Tamsin Sela Ulla Wren], doubts: []
  end

  test "no one lost in a reversal presses the heroes after it" do
    game = unplotted_game
    assert_plot_invalid game, "the lost press on", pressures: [ { "who" => "Sela", "does" => "d", "needs" => "n" }, { "who" => "Oren", "does" => "d", "needs" => "n" } ]
  end

  test "a mystery is kept only when the edges find its heart and nothing else does" do
    game = unplotted_game(card: "mining_town dry_well indebted_smith")

    calls = judging_heart("Tamsin", "Sela") { stub_llm(plot_for(game).to_json) { game.plot_story } }

    assert game.reload.plot?
    assert_equal [ %w[Sela Tamsin] ] * 2, calls.map { it[:names] }, "the bond's person and the turned are never suspects"
    with_edges, without = calls.pluck(:seen)
    assert_equal [ "edge 1", "edge 2", "edge 3" ], with_edges[:edges]
    assert_not without.key?(:edges)
    assert_not with_edges.key?(:truth)
    assert_equal({ "name" => "Bera", "role" => "a miller", "manner" => "curt" }, with_edges[:cast].first, "players learn who people are, so the judge does too")
  end

  test "a mystery solved without its edges is refused" do
    game = unplotted_game(card: "mining_town dry_well indebted_smith")

    assert_raises(GameSession::Unsolvable) do
      judging_heart("Tamsin", "Tamsin") { stub_llm(plot_for(game).to_json) { game.plot_story } }
    end
    assert_not game.reload.plot?
  end

  test "narrating the first scene plots the story first when the plot job gave up" do
    game = unplotted_game
    ready_hero game.host

    stub_llm(plot_for(game).to_json, offering(choices: [ { label: "Lift", stat: "strength" }, { label: "Look", stat: "wisdom" } ]), PROSE) do
      game.current_scene.narrate
    end

    assert game.reload.plot?
    assert game.current_scene.choosing?
  end

  private
    def unplotted_game(card: "fishing_village missing_child weather_reader")
      GameSession.create!(creator: users(:ilker), length: "short", card:, bond: "debt")
    end

    def assert_plot_valid(game, **options)
      game.plot = plot_for(game, **options)
      assert game.valid?(:plot), game.errors.full_messages.to_sentence
    end

    def assert_plot_invalid(game, message, **options)
      game.plot = plot_for(game, **options)
      assert_not game.valid?(:plot)
      assert_match message, game.errors.full_messages.to_sentence
    end
end
