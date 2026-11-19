class Item < ApplicationRecord
  class Unusable < StandardError; end

  belongs_to :character

  enum :kind, %w[heal aid].index_by(&:itself)

  scope :carried, -> { where(used_at: nil) }
  scope :usable, -> { carried }
  scope :used_since, ->(time) { where(used_at: time..) }

  def usable?
    used_at.nil?
  end

  def use
    transaction do
      raise Unusable if character.fallen?
      raise Unusable if aid? && !character.game_session.current_scene&.rolling?
      raise Unusable if self.class.carried.where(id: id).update_all(used_at: Time.current).zero?

      reload
      heal? ? character.adjust_hp(hp_effect) : 0
    end
  end

  def summary
    heal? ? "#{name} (+#{hp_effect} ❤)" : "#{name} (+#{hp_effect})"
  end
end
