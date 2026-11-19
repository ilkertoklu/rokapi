require "test_helper"

class GameSession::PlotJobTest < ActiveJob::TestCase
  setup do
    @game_session = GameSession.create!(creator: users(:ilker), length: "short", card: "fishing_village missing_child weather_reader")
  end

  test "the plot is written ahead of the first scene" do
    stub_llm(plot_for(@game_session).to_json) { GameSession::PlotJob.perform_now @game_session }

    assert @game_session.reload.plot?
  end

  test "a plot that keeps failing is left for the narrator to write" do
    job = GameSession::PlotJob.new(@game_session)
    broken = plot_for(@game_session, heart: "Bera").to_json

    stub_llm(broken, broken, broken) do
      2.times { job.perform_now }
      assert_nothing_raised { job.perform_now }
    end

    assert_not @game_session.reload.plot?
  end
end
