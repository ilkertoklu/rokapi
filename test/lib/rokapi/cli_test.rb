require "test_helper"
require Rails.root.join("lib/rokapi/cli")

class Rokapi::CLITest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  class Transport
    attr_accessor :game_id

    def initialize(test)
      @test = test
    end

    def logged_in? = true

    def get(path) = deliver(:get, path)
    def post(path, params = {}) = deliver(:post, path, params)

    private
      def deliver(verb, path, params = nil)
        @test.public_send verb, path, params: params, as: :json
        response = @test.response

        Rokapi::Client::Response.new(status: response.status, location: response.location, content_type: response.content_type, body: response.body)
      end
  end

  setup do
    @game_session = game_sessions(:ilker_solo)
    @scene = @game_session.scenes.create!(position: 1, active_player: players(:ilker_solo_host), state: :choosing, title: "The Old Inn", narration: "Rain hammers the roof.")
    @scene.choices.create! label: "Force the drawer open", stat: "strength", target: 13, risk_kind: "health", reward_kind: "aid", reward_name: "Iron key"
    @scene.choices.create! label: "Read the dusty ledger", stat: "intelligence", target: 10, risk_kind: "bane", risk_name: "Shaken", reward_kind: "none"

    sign_in_as users(:ilker)
  end

  test "show lays out the scene, its choices and the next step" do
    output = play(:show)

    assert_match "=== SCENE 1/7 — The Old Inn", output
    assert_match "1) [strength +3 | hard, target 13] Force the drawer open (risk: health; reward: aid Iron key)", output
    assert_match "2) [intelligence -1 | medium, target 10] Read the dusty ledger (risk: bane Shaken)", output
    assert_match "Next: bin/rokapi choose 1|2 (or use ITEM)", output
  end

  test "rolling shows the grade and what came of it at once" do
    @scene.choices.first.choose

    output = with_die(15) { play(:roll) }

    assert_match "ROLL: d20=15 +3 = 18 vs 13 → SUCCESS", output
    assert_match "EFFECTS: Added to inventory: Iron key (aid +2)", output
    assert_match "Next: bin/rokapi continue", output
  end

  test "a failed roll lists the harm it did" do
    @scene.choices.second.choose

    output = with_die(3) { play(:roll) }

    assert_match "ROLL: d20=3 -1 = 2 vs 10 → HEAVY", output
    assert_match "EFFECTS: Status: Shaken (-2)", output
  end

  test "an aid is only used once a choice is made" do
    error = assert_raises(Thor::Error) { play(:use, "Longsword") }
    assert_match "use it after choosing", error.message

    @scene.choices.first.choose
    assert_match "Longsword used: +2 to this roll.", play(:use, "Longsword")
  end

  test "the story ends with the epilogue" do
    @scene.update! state: :played, epilogue: "The lighthouse stands dark ever after."
    @game_session.update! outcome: "victory"
    @game_session.finish

    output = play(:story)

    assert_match "The lighthouse stands dark ever after.", output
    assert_match "*** GAME OVER: VICTORY ***", output
  end

  test "a new game takes its bond" do
    cli = Rokapi::CLI.new([], { "bond" => "oath", "card" => "surprise", "tone" => "balanced", "length" => "short" })
    cli.instance_variable_set :@client, Transport.new(self)

    assert_difference -> { GameSession.count } do
      capture_io { cli.new }
    end
    assert_equal "oath", GameSession.last.bond.key
  end

  test "a move after the game is over is refused with why" do
    @game_session.finish

    error = assert_raises(Thor::Error) { play(:roll) }
    assert_equal "The game is over. Run: bin/rokapi show", error.message
  end

  test "in a room, show reports the other hero's turn until it is yours" do
    room = game_sessions(:ilker_room)
    room.players.each { ready_warrior it }
    room.start
    room.current_scene.update! state: :choosing, narration: "The tide turns."
    sign_in_as users(:deniz)

    assert_output(/>>> Ilker’s turn/) do
      error = assert_raises(Thor::Error) { cli(game: room, wait: 0).show }
      assert_equal "Still not your turn after 0s. Run: bin/rokapi show", error.message
    end
  end

  private
    def play(command, *arguments)
      capture_io { cli.public_send(command, *arguments) }.first
    end

    def cli(game: @game_session, wait: 1)
      Rokapi::CLI.new([], [ "--game", game.id.to_s, "--wait", wait.to_s ]).tap do
        it.instance_variable_set :@client, Transport.new(self)
      end
    end
end
