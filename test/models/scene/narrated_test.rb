require "test_helper"

class Scene::NarratedTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @game = plotted_game
    ready_hero @game.host
    @scene = @game.current_scene
  end

  test "a scene is told by offering its moves through the tool, then telling it" do
    requests = stub_llm(offering(choices: moves), PROSE) { @scene.narrate }

    assert @scene.reload.choosing?
    assert_equal PROSE, @scene.narration
    assert_equal [ "The Mill", "Mill" ], [ @scene.title, @scene.location ]
    assert_equal [ "Lift the sluice gate", "Ask Bera about the wheel" ], @scene.choices.map(&:label)

    offer, telling = requests
    assert_equal [ "offer_choices" ], offer["tools"].pluck("name")
    assert_equal "offer_choices", offer["tool_choice"]["name"].to_s
    assert_equal "none", telling["tool_choice"].to_s
    assert_equal offer["instructions"], telling["instructions"], "the prefix stays the same for the cache"
    assert_match "At the heart of it: Tamsin", offer["instructions"]
    assert_match "It runs through Bera: they shared a cell in the keep", offer["instructions"]
    assert_match "only when a scene's job says so: carry the debt to the keep", offer["instructions"]
    assert_match "Ilker's turn. 31/31 health", offer["input"].last["content"]
    assert_equal %w[user assistant tool assistant], @game.reload.conversation.messages.order(:id).pluck(:role)
    assert_equal 2, @game.usages.count
  end

  test "a refused offer goes back to the narrator, who offers again" do
    requests = stub_llm(offering(choices: moves.first(1)), offering(choices: moves), PROSE) { @scene.narrate }

    assert @scene.reload.choosing?
    assert_equal 2, @scene.choices.count
    assert_match "Offer two or three moves", requests.second["input"].last["output"].to_s
  end

  test "prose with no moves offered is forgotten and the scene stays untold" do
    assert_raises(Narrator::Untold) { stub_llm(PROSE) { @scene.narrate } }

    assert @scene.reload.narrating?
    assert_nil @scene.narration
    assert_equal %w[user], @game.reload.conversation.messages.pluck(:role)
  end

  test "a telling too short is forgotten, and the retry tells from the moves already offered" do
    assert_raises(Narrator::Untold) { stub_llm(offering(choices: moves), "The wheel stops.") { @scene.narrate } }
    assert_equal 2, @scene.choices.count
    assert_equal %w[user assistant tool], @game.reload.conversation.messages.order(:id).pluck(:role)

    requests = stub_llm(PROSE) { @scene.reload.narrate }

    assert_equal "none", requests.sole["tool_choice"].to_s
    assert_equal PROSE, @scene.reload.narration
    assert_equal 1, @game.reload.conversation.messages.where(role: "user").count, "the cue is asked once"
  end

  test "a told scene is not told again" do
    stub_llm(offering(choices: moves), PROSE) { @scene.narrate }

    assert_empty stub_llm { @scene.narrate }
  end

  test "the epilogue is told without moves and finishes the game" do
    stub_llm(offering(choices: moves), PROSE) { @scene.narrate }
    @scene.choices.first.choose
    @scene.update! state: :played
    @game.conclude "defeat", @scene

    requests = stub_llm(PROSE) { @scene.reload.narrate }

    assert_equal "none", requests.sole["tool_choice"].to_s
    assert_match "The story ends in defeat.", requests.sole["input"].last["content"]
    assert_equal PROSE, @scene.reload.epilogue
    assert_equal PROSE, @scene.closing
    assert @game.reload.finished?
  end

  test "forgetting a reply keeps the offer and its answer" do
    stub_llm(offering(choices: moves), PROSE) { @scene.narrate }
    conversation = @game.conversation

    conversation.forget_reply
    assert_equal %w[user assistant tool], conversation.messages.order(:id).pluck(:role)
    conversation.forget_reply
    assert_equal %w[user assistant tool], conversation.messages.order(:id).pluck(:role)
  end

  private
    def moves
      [ { label: "Lift the sluice gate", stat: "strength", difficulty: "hard", risk: { kind: "health" }, reward: { kind: "none" } },
        { label: "Ask Bera about the wheel", stat: "charisma", risk: { kind: "setback", name: "Shaken" }, reward: { kind: "none" } } ]
    end
end
