class Character < ApplicationRecord
  FREE_POINTS = 6
  STAT_CAP = 18

  belongs_to :player

  has_many :items, -> { order(:id) }, dependent: :delete_all
  has_many :status_effects, -> { order(:id) }, dependent: :delete_all

  delegate :game_session, :user, :initial, to: :player

  attribute :race, default: "human"
  attribute :klass, default: "warrior"
  attribute :background, default: "soldier"
  attribute :stats, default: -> { Klass.fetch("warrior").base_stats }

  normalizes :stats, with: ->(stats) { stats.to_h.transform_values(&:to_i) }

  validates :race, inclusion: { in: Race.keys }
  validates :klass, inclusion: { in: Klass.keys }
  validates :background, inclusion: { in: Background.keys }
  validate :stats_match_allocation

  before_validation :derive_hp, on: :create
  before_validation -> { self.name ||= player.name }, on: :create
  after_create :grant_starting_gear
  after_create_commit -> { broadcast_refresh_to game_session }

  def summary
    traits.map(&:label).join(" · ")
  end

  def race_and_klass
    [ Race.fetch(race), Klass.fetch(klass) ].map(&:label).join(" · ")
  end

  def traits
    [ Race.fetch(race), Klass.fetch(klass), Background.fetch(background) ]
  end

  def identity
    race, klass, background = traits.map { it.label(locale: game_session.locale).downcase(*(:turkic if game_session.locale == "tr")) }
    "#{race} #{klass} (background: #{background})"
  end

  def starting_gear
    Klass.fetch(klass).starting_items(locale: game_session.locale).map { |item| Item.new(item) }
  end

  def sheet
    Sheet.of(self)
  end

  def fallen?
    !hp.positive?
  end

  def rise
    update! hp: (max_hp / 4.0).ceil
  end

  def apply(effects)
    effects.each do |effect|
      case effect["kind"]
      when "harm" then adjust_hp(-effect["amount"])
      when "lose_item" then lose_item effect["name"]
      when "gain_item" then items.create! name: effect["name"], kind: effect["item"], hp_effect: effect["amount"]
      when "bane" then gain_status name: effect["name"], modifier: effect["amount"], turns_left: Roll::Rules::STATUS_ROLLS
      end
    end
  end

  def tick_statuses
    status_effects.each(&:tick)
  end

  def best_stat
    stats.max_by { |_, value| value }.first
  end

  def bonus_for(stat_key)
    (stats.fetch(stat_key) - 10) / 2
  end

  def hp_percentage(points = hp)
    (points * 100.0 / max_hp).round
  end

  def adjust_hp(delta)
    before = hp
    update! hp: (hp + delta).clamp(0, max_hp) unless delta.zero?
    hp - before
  end

  def usable_item_count
    items.usable.count
  end

  def status_modifier
    status_effects.sum(:modifier)
  end

  def lose_item(name)
    items.carried.find_by(name: name)&.delete
  end

  def gain_status(name:, **attributes)
    status_effects.where(name: name).delete_all
    status_effects.first.destroy! if status_effects.reload.size >= StatusEffect::LIMIT
    status_effects.create! name: name, **attributes
  end

  def lose_status(name)
    status_effects.where(name: name).delete_all
  end

  private
    def stats_match_allocation
      return unless (base = Klass[klass]&.base_stats)

      values = Stat.keys.index_with { |key| stats.to_h[key].to_i }
      out_of_range = values.any? { |key, value| value < base[key] || value > STAT_CAP }
      misallocated = values.values.sum != base.values.sum + FREE_POINTS

      errors.add :stats, :invalid if out_of_range || misallocated
    end

    def derive_hp
      return unless stats.present? && (chosen = Klass[klass])

      self.max_hp = chosen.base_hp + (stats["constitution"].to_i - 10)
      self.hp = max_hp
    end

    def grant_starting_gear
      items << starting_gear
    end
end
