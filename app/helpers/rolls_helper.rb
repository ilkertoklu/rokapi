module RollsHelper
  REEL_CELLS = 17

  def outcome_verdict(roll)
    roll.grade.in?(%w[ critical catastrophe ]) ? "#{roll.grade_label}!" : roll.grade_label
  end

  def effect_line(effect)
    case effect["kind"]
    when "harm" then t("rolls.effects.harm", amount: effect["amount"])
    when "lose_item" then t("rolls.effects.lose_item", name: effect["name"])
    when "gain_item" then t("rolls.effects.gain_item", name: effect["name"])
    when "setback" then t("rolls.effects.setback", name: effect["name"], modifier: signed_number(effect["amount"]))
    when "edge" then t("rolls.effects.edge")
    when "clock" then t("rolls.effects.clock")
    when "standing" then t("rolls.effects.standing_#{effect["side"]}", name: effect["name"])
    end
  end

  def roll_terms(roll)
    {
      lowercase(roll.choice.stat_label) => roll.modifier,
      t("rolls.terms.setbacks") => roll.setback_modifier,
      t("rolls.terms.aid") => roll.item_modifier,
      t("rolls.terms.edges") => roll.edge_modifier,
      t("rolls.terms.standings") => roll.standing_modifier,
      t("rolls.terms.vigor") => roll.vigor
    }.select { |_, value| value.nonzero? }
  end

  def die_reel_faces(roll)
    others = (1..Roll::Rules::DIE).to_a - [ roll.value ]
    others.shuffle(random: Random.new(roll.id)).first(REEL_CELLS - 1) << roll.value
  end
end
