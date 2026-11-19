class Character::Sheet < Data.define(:hp, :max_hp, :items, :statuses)
  def self.of(character)
    new(hp: character.hp, max_hp: character.max_hp,
      items: character.items.carried.map { { name: it.name, kind: it.kind, amount: it.hp_effect } },
      statuses: character.status_effects.map { { name: it.name, modifier: it.modifier, rolls: it.turns_left } })
  end

  def carries?(name) = items.any? { it[:name] == name }

  def to_s
    carried = items.map { |item| item[:kind] == "heal" ? "#{item[:name]} (heals #{item[:amount]})" : "#{item[:name]} (+#{item[:amount]} to one roll)" }
    conditions = statuses.map { "#{it[:name]} (#{format('%+d', it[:modifier])}, #{it[:rolls]} #{"roll".pluralize(it[:rolls])})" }

    [ "#{hp}/#{max_hp} health", carried.any? ? "carries #{carried.join(", ")}" : "carries nothing", conditions.any? ? "statuses: #{conditions.join(", ")}" : nil ].compact.join("; ")
  end
end
