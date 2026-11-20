require "test_helper"

class PartyPlayFlowTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @room = write_plot(game_sessions(:ilker_room))
  end

  test "two players take turns, each watching the other's scene" do
    first_scene = start_with(offering(choices: moves), PROSE).first

    assert_includes first_scene["instructions"], "The party, who take turns:\n- Ilker: human warrior (background: soldier)\n- Deniz: "
    assert_includes first_scene["input"].last["content"], "Ilker's turn."
    assert_includes first_scene["input"].last["content"], "[Also up: Deniz.]"

    sign_in_as users(:ilker)
    get game_session_path(@room), as: :json
    game = response.parsed_body
    assert game["multiplayer"]
    assert game["your_turn"]
    assert_equal [ [ "Ilker", true ], [ "Deniz", false ] ], game["party"].map { it.values_at("name", "you") }

    sign_in_as users(:deniz)
    get game_session_path(@room), as: :json
    assert_not response.parsed_body["your_turn"]
    assert_equal "watching", response.parsed_body["step"]

    choice = @room.current_scene.choices.find_by!(stat: "strength")
    post game_session_choice_selection_path(@room, choice), as: :json
    assert_response :forbidden

    get game_session_path(@room)
    assert_select ".choice", count: 0

    sign_in_as users(:ilker)
    get game_session_path(@room)
    assert_select ".choice", count: 2

    post game_session_choice_selection_path(@room, choice), as: :json
    assert_response :no_content
    with_die(15) { post game_session_roll_path(@room), as: :json }
    assert_response :no_content

    second_scene = @room.reload.current_scene
    assert_equal players(:deniz_room_guest), second_scene.active_player

    cue = stub_llm(offering(choices: moves(edge: true)), PROSE) { perform_enqueued_jobs }.first["input"].last["content"]
    assert_includes cue, "[Roll] Ilker tried \"Lift the sluice gate\": a success."
    assert_includes cue, "Deniz's turn."

    sign_in_as users(:deniz)
    get game_session_path(@room), as: :json
    assert response.parsed_body["your_turn"]
    assert_equal "choosing", response.parsed_body["step"]

    post game_session_choice_selection_path(@room, second_scene.choices.find_by!(stat: "charisma")), as: :json
    assert_response :no_content
  end

  test "a fallen hero misses turns, rises when the turns come back, and the finale shows who fell" do
    start_with(offering(choices: moves), PROSE)
    players(:ilker_room_host).character.update! hp: 3

    sign_in_as users(:ilker)
    post game_session_choice_selection_path(@room, @room.current_scene.choices.first), as: :json
    with_die(1) { post game_session_roll_path(@room), as: :json }

    get game_session_path(@room), as: :json
    game = response.parsed_body
    assert_nil game["outcome"]
    assert_equal [ [ "Ilker", false ], [ "Deniz", true ] ], game["party"].map { it.values_at("name", "alive") }
    assert_equal players(:deniz_room_guest), @room.reload.current_scene.active_player

    @room.current_scene.update! state: :played
    third = advance_to(@room, 3)
    assert_equal players(:deniz_room_guest), third.active_player, "a fallen opening hero leaves the bond scene to the turns"
    assert_equal [ "Ilker" ], third.events["risen"]
    assert players(:ilker_room_host).character.reload.hp.positive?

    @room.update! outcome: "defeat", ended_at: Time.current
    players(:ilker_room_host).character.update! hp: 0
    @room.rolls.each(&:acknowledge)
    get game_session_path(@room)
    assert_select ".finale__outcome", text: "Defeat"
    assert_select ".highlights div", text: /Alive\s*1/
    assert_select ".roster__member--fallen", text: /Ilker/
  end

  test "solo play shows no party" do
    game_session = write_plot(game_sessions(:ilker_solo))
    sign_in_as users(:ilker)
    game_session.advance
    game_session.current_scene.update! state: :choosing, title: "The Old Inn"

    get game_session_path(game_session)
    assert_select ".party", count: 0
    assert_select ".action-panel"
  end

  private
    def moves(edge: false)
      [ { label: "Lift the sluice gate", stat: "strength", reward: { kind: edge ? "edge" : "none" } },
        { label: "Ask Bera about the wheel", stat: "charisma", risk: { kind: "setback", name: "Shaken" } } ]
    end

    def start_with(*replies)
      [ users(:ilker), users(:deniz) ].each do |user|
        sign_in_as user
        post game_session_character_path(@room), params: { character: { race: "human", klass: "warrior", background: "soldier", stats: Character::Klass.fetch("warrior").suggested_stats } }, as: :json
        assert_response :created
      end

      stub_llm(*replies) { perform_enqueued_jobs { @room.start } }
    end
end
