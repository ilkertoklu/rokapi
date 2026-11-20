class Choice < ApplicationRecord
  TARGETS = { "easy" => 7, "medium" => 10, "hard" => 13 }.freeze
  RISKS = %w[health setback lose_item standing].freeze
  REWARDS = %w[aid heal edge standing none].freeze

  belongs_to :scene

  has_one :roll, dependent: :delete

  scope :chosen, -> { where.not(chosen_at: nil) }

  def difficulty
    TARGETS.key(target) || "showdown"
  end

  def difficulty_label
    I18n.t(difficulty, scope: "choice.difficulties")
  end

  def stat_label
    Character::Stat.fetch(stat).label
  end

  def stat_value
    scene.active_player.character.stats.fetch(stat)
  end

  def modifier
    scene.active_player.character.bonus_for(stat)
  end

  def edge? = reward_kind == "edge"
  def showdown? = scene.showdown?
  def accused = reward_name
  def chosen? = chosen_at.present?

  def as_offered
    if showdown?
      { label: }
    else
      { label:, stat:, difficulty:, risk: { kind: risk_kind, name: risk_name }.compact, reward: { kind: reward_kind, name: reward_name }.compact }
    end
  end

  def choose
    transaction do
      raise Scene::OutOfTurn unless scene.choosing?

      update! chosen_at: Time.current

      if scene.accusing? && accused != scene.game_session.heart
        scene.accuse_wrongly
      else
        scene.rolling!
      end
    end
  end

  def roll_dice(by:)
    create_roll! player: by, value: rand(1..Roll::Rules::DIE)
  end
end
