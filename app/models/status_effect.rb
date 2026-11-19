class StatusEffect < ApplicationRecord
  LIMIT = 2

  belongs_to :character

  def positive?
    modifier.positive?
  end

  def duration_label
    I18n.t("status_effect.turns", count: turns_left)
  end

  def summary
    "#{name} (#{format('%+d', modifier)}, #{duration_label})"
  end

  def tick
    turns_left > 1 ? update!(turns_left: turns_left - 1) : destroy!
  end
end
