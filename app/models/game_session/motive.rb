class GameSession::Motive < Data.define(:key)
  extend Catalog

  translates :text

  ALL = %w[ love pride grief loyalty faith shame revenge greed ].map { new(key: it) }.freeze

  def to_s = key
end
