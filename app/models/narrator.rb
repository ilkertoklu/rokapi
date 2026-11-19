class Narrator < RubyLLM::Agent
  class Untold < StandardError; end

  STEPS = 7
  FEWEST_WORDS = 80

  def self.table_name_prefix = "narrator_"

  chat_model Conversation
  model "gpt-6.1-sol", protocol: :responses
  inputs :scene
  instructions persist: false, game: -> { chat.game_session }
  tools { [ OfferChoices.new(scene) ] }
  tool_options calls: :one
  thinking effort: :low
  provider_options service_tier: "priority"
  caching { { key: "game-#{chat.game_session_id}" } }
end
