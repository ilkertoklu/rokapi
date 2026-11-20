class Roll < ApplicationRecord
  belongs_to :choice
  belongs_to :player

  has_one :scene, through: :choice

  delegate :target, :stat, to: :choice
  delegate :game_session, to: :scene

  before_create :total_up
  after_create :settle
  after_create_commit -> { broadcast_refresh_to game_session }
  after_update_commit -> { broadcast_refresh_to game_session }

  def total
    value + modifier + setback_modifier + item_modifier + edge_modifier + standing_modifier + vigor
  end

  def margin = total - target
  def grade = Rules.grade(d20: value, total:, target:)
  def success? = Rules.success?(grade)
  def critical? = grade == "critical"

  def grade_label
    I18n.t(grade, scope: "roll.grades")
  end

  def acknowledged? = acknowledged_at.present?
  def unseen? = !acknowledged?

  def acknowledge
    update! acknowledged_at: Time.current if unseen?
  end

  def edge_won? = effects.to_a.any? { it["kind"] == "edge" }
  def clock_step = effects.to_a.find { it["kind"] == "clock" }&.dig("step")
  def harm = effects.to_a.select { it["kind"] == "harm" }.sum { it["amount"] }

  def effects_of(kind)
    effects.to_a.select { it["kind"] == kind }
  end

  private
    def total_up
      character = player.character
      self.modifier = character.bonus_for(stat)
      self.setback_modifier = character.setback_modifier
      self.item_modifier = character.items.aid.used_since(choice.chosen_at).exists? ? Rules::AID : 0

      if choice.showdown?
        self.edge_modifier = game_session.edge_modifier
        self.standing_modifier = game_session.standing_modifier
        self.vigor = game_session.vigor
        self.effects = []
      else
        self.effects = Rules.effects(move: choice, sheet: character.sheet, d20: value, total:, state: game_session.rules_state(scene))
      end
    end

    def settle
      character = player.character

      unless choice.showdown?
        character.tick_setbacks
        character.apply effects
      end

      game_session.take effects
      scene.played!
      game_session.settle self
    end
end
