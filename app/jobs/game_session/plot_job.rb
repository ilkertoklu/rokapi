class GameSession::PlotJob < ApplicationJob
  queue_as :narration
  limits_concurrency to: 1, key: ->(game_session) { game_session }, group: "Narration", duration: 30.minutes

  retry_on(*RubyLLM::Fallback::DEFAULT_ERRORS, ActiveRecord::RecordInvalid, GameSession::Unsolvable, JSON::ParserError, wait: :polynomially_longer, attempts: 3) { |job, error| Rails.logger.info "The plot was left for the narrator: #{error.message}" }
  discard_on ActiveJob::DeserializationError

  def perform(game_session)
    game_session.plot_story
  end
end
