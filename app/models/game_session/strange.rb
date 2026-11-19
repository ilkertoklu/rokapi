class GameSession::Strange < Data.define(:key)
  extend Catalog

  translates :text

  ALL = %w[ none old_magic ].map { new(key: it) }.freeze

  def to_s = key
end
