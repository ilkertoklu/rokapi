class GameSession::Bond < Data.define(:key)
  extend Catalog

  translates :text, :label

  ALL = %w[ debt loss oath hunted search home chosen ].map { new(key: it) }.freeze

  def to_s = key

  def home? = key == "home"
  def chosen? = key == "chosen"
end
