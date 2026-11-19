class GameSession::ShowdownKind < Data.define(:key)
  extend Catalog

  translates :text

  ALL = %w[ fight chase judgment rescue_against_time bargain stand ].map { new(key: it) }.freeze

  def to_s = key
end
