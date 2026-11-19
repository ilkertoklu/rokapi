require "test_helper"

class SoloPlayFlowTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    sign_in_as users(:sevval)
  end

  test "playing a solo adventure from setup to victory" do
    game_session = start_playing(bond: "oath")
    assert_equal "oath", game_session.bond.to_s

    stub_llm(plot_for(game_session).to_json, offering(title: "The Mill", choices: moves), PROSE) { perform_enqueued_jobs }

    get game_session_path(game_session)
    assert_response :success
    assert_select ".location h1", text: "The Mill"
    assert_select ".location p", text: "Mill · Stop 1/7"
    assert_select ".narration", text: /The rain hammers the roof tiles/
    assert_select ".action-panel__prompt", text: "Your turn"
    assert_select ".choice__label", text: "Lift the sluice gate"

    choice = game_session.current_scene.choices.find_by!(stat: "strength")
    post game_session_choice_selection_path(game_session, choice)

    get game_session_path(game_session)
    assert_select "h1.dice__prompt", text: "Lift the sluice gate"
    assert_select ".dice__target", text: /13/

    with_die(20) { post game_session_roll_path(game_session) }

    get game_session_path(game_session)
    assert_select ".outcome__verdict", text: /CRITICAL SUCCESS!/
    assert_equal 2, game_session.scenes.count, "the next scene is set while the hero reads the roll"

    read_outcome game_session
    (2..6).each { play_scene game_session, die: 15 }

    showdown = game_session.reload.current_scene
    assert_equal 7, showdown.position
    narrate showdown, choices: [ { label: "Break the wheel" }, { label: "Bargain with Tamsin" } ]

    get game_session_path(game_session)
    assert_select ".choice__label", text: "Break the wheel"
    assert_select ".stat-chip", count: 0, message: "the showdown shows no ability, risk or reward"

    post game_session_choice_selection_path(game_session, showdown.choices.first)
    get game_session_path(game_session)
    assert_select ".dice__target", text: /19/

    with_die(20) { post game_session_roll_path(game_session) }
    assert game_session.reload.outcome_victory?
    assert_not game_session.finished?

    request = stub_llm(PROSE) { perform_enqueued_jobs }.sole
    assert_match "The story ends in victory.", request["input"].last["content"]
    assert game_session.reload.finished?

    read_outcome game_session
    get game_session_path(game_session)
    assert_select ".finale__outcome", text: "Victory"
    assert_select ".finale__move", text: /Break the wheel\s+CRITICAL SUCCESS!/
    assert_select ".finale__closing", text: /The rain hammers/
    assert_select ".highlights", text: /Dice rolled\s+7/
  end

  test "naming the wrong person in a mystery ends the story with no roll" do
    game_session = start_playing(card: "mining_town dry_well indebted_smith")
    write_plot game_session
    stub_llm(offering(choices: moves), PROSE) { perform_enqueued_jobs }
    choose_and_roll game_session, die: 15
    read_outcome game_session
    (2..6).each { play_scene game_session, die: 15 }

    accusation = game_session.reload.current_scene
    narrate accusation, choices: [ { label: "Accuse Tamsin" }, { label: "Accuse Oren" }, { label: "Accuse Sela" } ]
    post game_session_choice_selection_path(game_session, accusation.choices.find_by!(reward_name: "Oren"))

    assert game_session.reload.outcome_defeat?
    assert_empty accusation.reload.choices.filter_map(&:roll)

    get game_session_path(game_session)
    assert_select ".writing", text: /ending/i

    stub_llm(PROSE) { perform_enqueued_jobs }
    read_outcome game_session
    get game_session_path(game_session)
    assert_select ".finale__outcome", text: "Defeat"
    assert_select ".finale__move--failure", text: /Accuse Oren/
  end

  test "the scene keeps its layout when the narrator stops writing" do
    game_session = start_playing
    scene = game_session.current_scene
    scene.update! title: "The Old Inn", narration: "Rain."

    get game_session_path(game_session)
    assert_select ".writing", 1
    while_writing = above_the_narration

    scene.update! state: :choosing

    get game_session_path(game_session)
    assert_equal while_writing, above_the_narration,
      "nothing may appear above the text when writing ends, or the reader loses their place"
    assert_select "details.action-panel:not([open])", 1,
      "the panel must arrive collapsed so the reader keeps their place"
  end

  test "the next scene is shown only once the outcome is acknowledged" do
    game_session = play_to_choices
    choose_and_roll game_session, die: 2

    get game_session_path(game_session)
    assert_select ".outcome__effect--harm"
    assert_select ".action-panel", count: 0

    post game_session_acknowledgement_path(game_session)
    get game_session_path(game_session)
    assert_select ".outcome", count: 0
    assert_select ".writing"

    stub_llm(offering(title: "The Ford", choices: moves(edge: true)), PROSE) { perform_enqueued_jobs }

    get game_session_path(game_session)
    assert_select ".location p", text: /Stop 2/
    assert_select ".action-panel__prompt", text: "Your turn"
  end

  test "after the last roll the hero reads the outcome, then the finale" do
    game_session = play_to_choices
    game_session.current_scene.update! position: 7
    narrate_showdown = game_session.current_scene
    narrate_showdown.choices.delete_all
    narrate_showdown.update! state: :choosing
    narrate_showdown.offer title: "T", location: "Keep", choices: [ { label: "Fight" }, { label: "Bargain" } ]
    choose_and_roll game_session, die: 20
    stub_llm(PROSE) { perform_enqueued_jobs }

    post game_session_acknowledgement_path(game_session)
    get game_session_path(game_session)
    assert_select ".finale__outcome", text: "Victory"
  end

  test "a stalled narrator can be sent back to work" do
    game_session = start_playing
    write_plot game_session
    clear_enqueued_jobs
    game_session.current_scene.stall_narration

    get game_session_path(game_session)
    assert_select ".stalled"

    stub_llm(offering(choices: moves), PROSE) do
      perform_enqueued_jobs { post game_session_narration_path(game_session) }
    end

    assert game_session.current_scene.choosing?
    assert_equal 1, game_session.scenes.count
  end

  test "rolling out of turn does not blow up" do
    game_session = play_to_choices

    post game_session_roll_path(game_session)
    assert_redirected_to game_session_path(game_session)
    assert_empty game_session.rolls
  end

  test "the same choice cannot be taken twice" do
    game_session = play_to_choices
    choice = game_session.current_scene.choices.first

    post game_session_choice_selection_path(game_session, choice)
    post game_session_choice_selection_path(game_session, choice)
    assert_redirected_to game_session_path(game_session)

    assert_equal 1, game_session.current_scene.choices.chosen.count
  end

  test "players cannot act on a foreign session" do
    game_session = game_sessions(:ilker_solo)
    scene = game_session.scenes.create! position: 1, active_player: players(:ilker_solo_host), state: :choosing
    choice = scene.choices.create! label: "Read the ledger", stat: "intelligence", target: 10

    post game_session_choice_selection_path(game_session, choice)
    assert_response :not_found

    post game_session_roll_path(game_session)
    assert_response :not_found
  end

  private
    def moves(edge: false)
      [ { label: "Lift the sluice gate", stat: "strength", difficulty: "hard", reward: { kind: edge ? "edge" : "none" } },
        { label: "Ask Bera about the wheel", stat: "charisma", risk: { kind: "bane", name: "Shaken" } } ]
    end

    def start_playing(card: "fishing_village missing_child weather_reader", bond: "debt")
      post game_sessions_solo_path, params: { game_session: { card:, tone: "balanced", length: "short", bond: } }
      game_session = users(:sevval).game_sessions.sole

      post game_session_character_path(game_session), params: {
        character: { race: "elf", klass: "warrior", background: "traveler", stats: Character::Klass.fetch("warrior").suggested_stats }
      }

      game_session
    end

    def play_to_choices
      start_playing.tap do |game_session|
        stub_llm(plot_for(game_session).to_json, offering(choices: moves), PROSE) { perform_enqueued_jobs }
        assert game_session.current_scene.choosing?
      end
    end

    def narrate(scene, choices:)
      stub_llm(offering(choices:), PROSE) { perform_enqueued_jobs }
      assert scene.reload.choosing?, "scene #{scene.position} untold"
    end

    def play_scene(game_session, die:)
      scene = game_session.reload.current_scene
      narrate scene, choices: moves(edge: scene.edge_in_reach.present?)
      choose_and_roll(game_session, die:)
      read_outcome game_session
    end

    def read_outcome(game_session)
      post game_session_acknowledgement_path(game_session)
      assert game_session.rolls.order(:id).last.acknowledged?
    end

    def choose_and_roll(game_session, die:)
      scene = game_session.reload.current_scene
      post game_session_choice_selection_path(game_session, scene.choices.first)
      with_die(die) { post game_session_roll_path(game_session) }
    end

    def above_the_narration
      Nokogiri::HTML5(response.body).at("#game_stage").element_children
        .take_while { |element| element["class"].to_s.exclude?("narration") }
        .map { |element| element["class"] }
    end
end
