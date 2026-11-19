class Scene::NarrateJob < ApplicationJob
  queue_as :narration
  limits_concurrency to: 1, key: ->(scene) { scene.game_session }, group: "Narration", duration: 30.minutes

  retry_on(*RubyLLM::Fallback::DEFAULT_ERRORS, ActiveRecord::RecordInvalid, GameSession::Unsolvable, JSON::ParserError, wait: :polynomially_longer, attempts: 3)
  retry_on Narrator::Untold, wait: 0, attempts: 3
  discard_on ActiveJob::DeserializationError

  around_perform { |job, perform| I18n.with_locale(I18n.default_locale, &perform) }

  after_discard { |job, error| job.arguments.first&.stall_narration }

  def perform(scene)
    scene.narrate
  end
end
