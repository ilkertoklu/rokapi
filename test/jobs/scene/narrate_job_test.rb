require "test_helper"

class Scene::NarrateJobTest < ActiveJob::TestCase
  setup do
    @game_session = write_plot(game_sessions(:ilker_solo))
    @scene = @game_session.scenes.create! position: 1, active_player: players(:ilker_solo_host)
  end

  test "an untold scene is tried again at once, and stalls once the tries run out" do
    job = Scene::NarrateJob.new(@scene)

    stub_llm(PROSE, PROSE, PROSE) do
      assert_enqueued_with(job: Scene::NarrateJob) { job.perform_now }
      job.perform_now
      assert_raises(Narrator::Untold) { job.perform_now }
    end

    assert @scene.reload.stalled?
  end

  test "a provider error is retried" do
    stub_llm(nil) do
      assert_enqueued_with(job: Scene::NarrateJob) { Scene::NarrateJob.new(@scene).perform_now }
    end

    assert_not @scene.reload.stalled?
  end

  test "a stalled scene retried once the narrator is back is no longer stalled" do
    @scene.stall_narration

    stub_llm(offering(choices: [ { label: "Lift", stat: "strength" }, { label: "Look", stat: "wisdom" } ]), PROSE) do
      Scene::NarrateJob.new(@scene).perform_now
    end

    assert @scene.reload.choosing?
    assert_not @scene.stalled?
    assert_nil @game_session.stalled_narration
  end

  test "a narration queued for a game its host deleted is dropped quietly" do
    @scene.narrate_later
    users(:ilker).destroy!

    assert_nothing_raised { perform_enqueued_jobs only: Scene::NarrateJob }
    assert_no_enqueued_jobs only: Scene::NarrateJob
  end

  test "the narrator speaks the game's language whatever the page that woke it" do
    I18n.with_locale(:tr) { @scene.narrate_later }
    request = stub_llm(offering(choices: [ { label: "Lift", stat: "strength" }, { label: "Look", stat: "wisdom" } ]), PROSE) { perform_enqueued_jobs }.first

    assert_includes request["instructions"], "- Ilker: human warrior (background: soldier)"
  end
end
