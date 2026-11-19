class GameSession::Card < Data.define(:place, :trouble, :figure)
  HAND = 3

  class << self
    def deal(count = HAND, to:, except: [])
      latest = to.created_game_sessions.latest
      latest_places, latest_troubles = latest.pluck(:place), latest.pluck(:trouble)
      genres = (GameSession::Genre.keys - except).shuffle

      genres.cycle.first(count).each_with_object([]) do |genre, hand|
        taken = hand.map { it.place.key }
        troubles = fresh(GameSession::Trouble.of(genre).map(&:key) - hand.map { it.trouble.key }, latest_troubles)
        trouble = troubles.find { |key| places_for(key, taken).any? } || troubles.first
        place = GameSession::Place.fetch(fresh(places_for(trouble, taken), latest_places).first || fresh(places_for(trouble, []), latest_places).first)
        figure = fresh(place.figures, hand.map { it.figure.key }).first

        hand << new(place: place, trouble: GameSession::Trouble.fetch(trouble), figure: GameSession::Figure.fetch(figure))
      end
    end

    private
      def places_for(trouble, taken)
        GameSession::Place.all.select { it.troubles.include?(trouble) }.map(&:key) - taken
      end

      def fresh(keys, used)
        keys.shuffle.partition { used.exclude?(it) }.flatten
      end
  end

  def keys = [ place, trouble, figure ].map(&:key)
  def key = keys.join(" ")
end
