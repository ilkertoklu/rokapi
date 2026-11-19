require "test_helper"

class JsonPlayFlowTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    sign_in_as users(:sevval)
  end

  test "playing a solo adventure from setup to victory as JSON" do
    get new_game_sessions_solo_path, as: :json
    assert_response :success
    assert_equal 3, response.parsed_body["cards"].size
    assert_equal 7, response.parsed_body["lengths"].find { it["key"] == "short" }["scenes"]
    card = response.parsed_body["cards"].second

    post game_sessions_solo_path, params: { game_session: { card: card["key"], tone: "balanced", length: "short" } }, as: :json
    assert_response :created
    game_session = users(:sevval).game_sessions.sole
    assert_equal game_session_url(game_session), response.location

    get new_game_session_character_path(game_session), as: :json
    assert_response :success
    assert_equal Character::FREE_POINTS, response.parsed_body["free_points"]
    assert_equal 14, response.parsed_body["klasses"].find { it["key"] == "warrior" }["base_stats"]["strength"]

    get game_session_path(game_session), as: :json
    assert_equal card.slice("place", "trouble", "figure"), response.parsed_body["card"]
    assert_nil response.parsed_body["character"]
    assert_not response.parsed_body["started"]
    assert_equal "character", response.parsed_body["step"]

    post game_session_character_path(game_session), params: { character: warrior }, as: :json
    assert_response :created
    assert_equal "writing", step_of(game_session)

    write_plot game_session
    stub_llm(offering(title: "The Mill", choices: moves), PROSE) { perform_enqueued_jobs }

    get game_session_path(game_session), as: :json
    game = response.parsed_body
    assert game["your_turn"]
    assert_equal "choosing", game["step"]
    assert_equal "The Mill Wheel", game["title"]
    assert_equal 31, game["character"]["max_hp"]
    scene = game["scenes"].sole
    assert_equal [ "The Mill", "Mill", "choosing", false ], scene.values_at("title", "location", "state", "showdown")
    assert_equal PROSE, scene["narration"]
    assert_equal [ [ "strength", 13, "hard", "health", "none" ], [ "charisma", 10, "medium", "bane", "none" ] ],
      scene["choices"].map { it.values_at("stat", "target", "difficulty", "risk_kind", "reward_kind") }

    post game_session_choice_selection_path(game_session, scene["choices"].first["id"]), as: :json
    assert_response :no_content
    assert_equal "rolling", step_of(game_session)

    with_die(2) { post game_session_roll_path(game_session), as: :json }
    assert_response :no_content

    get game_session_path(game_session), as: :json
    game = response.parsed_body
    assert_equal "outcome", game["step"]
    roll = game["scenes"].first["roll"]
    assert_equal [ 2, 4, 6, 13, "heavy", false, false ], roll.values_at("value", "modifier", "total", "target", "grade", "success", "acknowledged")
    assert_equal [ { "kind" => "harm", "amount" => 8 }, { "kind" => "clock", "step" => 1 } ], roll["effects"]
    assert_equal 23, game["character"]["hp"]
    assert_equal 2, game["scenes"].size

    game_session.rolls.sole.acknowledge
    assert_equal "writing", step_of(game_session)
    game_session.current_scene.stall_narration
    assert_equal "stalled", step_of(game_session)

    game_session.update! outcome: "victory"
    game_session.finish
    assert_equal "finished", step_of(game_session)
    assert_equal "victory", response.parsed_body["outcome"]
    assert response.parsed_body["cost"].positive?
  end

  test "a move out of turn is a conflict" do
    game_session = play_to_choices

    post game_session_roll_path(game_session), as: :json
    assert_response :conflict
  end

  test "a move after the game is over is a conflict that says so" do
    game_session = play_to_choices
    game_session.finish

    post game_session_roll_path(game_session), as: :json
    assert_response :conflict
    assert_equal "The game is over.", response.parsed_body["error"]
  end

  test "signed out, a request is unauthorized instead of sent to the welcome page" do
    delete session_path

    get game_session_path(game_sessions(:ilker_solo)), as: :json
    assert_response :unauthorized

    get game_session_path(game_sessions(:ilker_solo))
    assert_redirected_to welcome_path
  end

  test "the character catalog suggests how each class spends its free points" do
    post game_sessions_solo_path, params: { game_session: { card: "fishing_village missing_child weather_reader", tone: "balanced", length: "short" } }, as: :json
    game_session = users(:sevval).game_sessions.sole

    get new_game_session_character_path(game_session), as: :json
    warrior = response.parsed_body["klasses"].find { it["key"] == "warrior" }
    assert_equal Character::Klass.fetch("warrior").suggested_stats, warrior["suggested_stats"]

    get game_session_path(game_session), as: :json
    assert_equal "character", response.parsed_body["step"]
  end

  test "an invalid character is rejected with its errors" do
    post game_sessions_solo_path, params: { game_session: { card: "fishing_village missing_child weather_reader", tone: "balanced", length: "short" } }, as: :json
    game_session = users(:sevval).game_sessions.sole

    post game_session_character_path(game_session), params: { character: warrior.merge(stats: { strength: 18 }) }, as: :json
    assert_response :unprocessable_entity
    assert response.parsed_body["stats"].present?
  end

  test "an invalid game is rejected with its errors" do
    post game_sessions_solo_path, params: { game_session: { card: "nowhere", tone: "balanced", length: "short" } }, as: :json
    assert_response :unprocessable_entity
    assert response.parsed_body["place"].present?
  end

  test "someone else's game is not found" do
    get game_session_path(game_sessions(:deniz_solo)), as: :json
    assert_response :not_found
  end

  test "drinking a potion" do
    game_session = play_to_choices
    character = users(:sevval).players.sole.character
    potion = character.items.create! name: "Healing potion", kind: "heal", hp_effect: 7
    character.update! hp: 10

    post game_session_item_use_path(game_session, potion), as: :json
    assert_response :no_content
    assert_equal 17, character.reload.hp

    post game_session_item_use_path(game_session, potion), as: :json
    assert_response :not_found
  end

  private
    def warrior
      { race: "elf", klass: "warrior", background: "traveler", stats: Character::Klass.fetch("warrior").suggested_stats }
    end

    def moves
      [ { label: "Lift the sluice gate", stat: "strength", difficulty: "hard" }, { label: "Ask Bera", stat: "charisma", risk: { kind: "bane", name: "Shaken" } } ]
    end

    def step_of(game_session)
      get game_session_path(game_session), as: :json
      response.parsed_body["step"]
    end

    def play_to_choices
      post game_sessions_solo_path, params: { game_session: { card: "fishing_village missing_child weather_reader", tone: "balanced", length: "short" } }, as: :json
      game_session = users(:sevval).game_sessions.sole

      stub_llm(plot_for(game_session).to_json, offering(choices: moves), PROSE) do
        perform_enqueued_jobs { post game_session_character_path(game_session), params: { character: warrior }, as: :json }
      end

      game_session
    end
end
