class GameSession::LowPoint < Data.define(:key)
  extend Catalog

  translates :text

  ALL = %w[ bond dilemma cost ].map { new(key: it) }.freeze

  def to_s = key
end
