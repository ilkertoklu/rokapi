module GameSession::Dealt
  extend ActiveSupport::Concern

  included do
    validates :place, inclusion: { in: GameSession::Place.keys }, on: :create
    validates :trouble, inclusion: { in: GameSession::Trouble.keys }, on: :create
    validates :figure, inclusion: { in: GameSession::Figure.keys }, on: :create

    before_validation :deal_card, on: :create, unless: :place?
    before_validation :deal_bond, on: :create, unless: :bond?
    before_validation :steer_clear_of_mystery, on: :create, if: -> { bond&.chosen? }
    before_validation :draw_cards, on: :create
  end

  def title
    plot_title.presence || (surprise? ? I18n.t("game_session.surprise_title") : card.place.text)
  end

  def card
    GameSession::Card.new(place: GameSession::Place.fetch(place), trouble: GameSession::Trouble.fetch(trouble), figure: GameSession::Figure.fetch(figure))
  end

  def card=(key)
    self.surprise = key.blank?
    self.place, self.trouble, self.figure = key.to_s.split
  end

  def genre
    GameSession::Genre.fetch(GameSession::Trouble.fetch(trouble).genre)
  end

  def new_place_for?(user)
    finished? && user.game_sessions.finished.where(place: place, ended_at: ...ended_at).none?
  end

  private
    def deal_card
      self.place, self.trouble, self.figure = GameSession::Card.deal(1, to: creator, except: bond&.chosen? ? %w[mystery] : []).first.keys
    end

    def deal_bond
      self.bond = GameSession::Bond.keys.reject { it == "chosen" && GameSession::Trouble[trouble]&.genre == "mystery" }.sample
    end

    def steer_clear_of_mystery
      return unless GameSession::Trouble[trouble]&.genre == "mystery"

      self.trouble = GameSession::Place.fetch(place).troubles.reject { GameSession::Trouble.fetch(it).genre == "mystery" }.sample || trouble
    end

    def draw_cards
      mystery = genre.mystery?
      magic = GameSession::Trouble.fetch(trouble).magical || bond.chosen?

      self.twist = GameSession::Trouble.fetch(trouble).twists.reject { !mystery && GameSession::Twist.fetch(it).secret }.sample
      self.motive = GameSession::Motive.keys.sample
      self.strange = magic || rand < 0.5 ? "old_magic" : "none"
      self.showdown_kind = GameSession::ShowdownKind.keys.reject { |kind|
        (kind == "judgment" && !mystery) || (kind == "bargain" && (strange == "none" || bond.chosen?))
      }.sample
      self.low_point = GameSession::LowPoint.keys.reject { mystery && it == "dilemma" }.sample
    rescue KeyError
      nil
    end
end
