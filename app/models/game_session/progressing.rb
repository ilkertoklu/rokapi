module GameSession::Progressing
  extend ActiveSupport::Concern

  EDGE_WEIGHT = 6.0
  VIGOR_WEIGHT = 3.0
  STANDING_LIMIT = 2

  def advance
    transaction do
      position = scenes.maximum(:position).to_i + 1
      events = {}
      active_player = active_player_for(position, events)

      move_clock_for(position, events)
      turn_for(position, events)

      scenes.create!(position:, active_player:, events:)
    end.narrate_later
  end

  def take(effects)
    effects.each do |effect|
      case effect["kind"]
      when "edge" then self.edges_won = [ edges_won + 1, length.edges.size ].min
      when "clock" then self.clock_step = effect["step"]
      when "standing" then stand(effect["name"], effect["side"])
      end
    end

    save!
  end

  def settle(roll)
    scene = roll.scene

    if party_fallen?
      conclude "defeat", scene
    elsif scene.showdown?
      conclude roll.success? ? "victory" : "defeat", scene
    else
      advance
    end
  end

  def conclude(outcome, scene)
    update! outcome: outcome
    scene.narrate_later
  end

  def party_fallen?
    party.none?(&:standing?)
  end

  def planned_clock(position)
    position >= length.low_point ? 3 : length.clock.count { it <= position }
  end

  def edge_in_reach(position)
    k = edges_won + 1
    k if k <= length.edges.size && position >= length.edges[k - 1] && position < length.scenes && length.breathers.exclude?(position)
  end

  def standing_of(name)
    standings.to_h[name]
  end

  def with_them = standings.to_h.select { |_, side| side == "with" }.keys
  def against_them = standings.to_h.select { |_, side| side == "against" }.keys

  def winnable(position)
    pending = reversals.to_a.each_with_index.filter_map do |reversal, index|
      reversal["who"] if %w[against with].include?(reversal["turn"]) && length.reversals[index] > position
    end

    cast_names - [ heart ] - pending - standings.to_h.select { |_, side| %w[with lost].include?(side) }.keys
  end

  def edge_modifier
    (EDGE_WEIGHT * edges_won / length.edges.size).round
  end

  def standing_modifier
    (with_them.size - against_them.size).clamp(-STANDING_LIMIT, STANDING_LIMIT)
  end

  def vigor
    heroes = party.reject(&:departed?).filter_map(&:character)
    most = heroes.sum(&:max_hp)
    most.zero? ? 0 : (VIGOR_WEIGHT * heroes.sum(&:hp) / most).round
  end

  def rules_state(scene)
    Roll::Rules::State.new(tone:, length:, clock_step:, planned_clock: planned_clock(scene.position),
      before_low_point: scene.position < length.low_point, breather: scene.breather?)
  end

  private
    def stand(name, side)
      return if name.blank? || name == heart || standing_of(name) == "lost"

      self.standings = side == "neutral" ? standings.to_h.except(name) : standings.to_h.merge(name => side)
    end

    def active_player_for(position, events)
      chosen_final = position == length.scenes && bond.chosen? && opening_hero.standing?

      case
      when position == 1 then opening_hero
      when position == length.bond && opening_hero.standing? then opening_hero
      when chosen_final then opening_hero
      when position == length.scenes then showdown_owner
      else next_in_rotation(events)
      end
    end

    def showdown_owner
      order = rotation_from(rotation_anchor)
      order.select(&:standing?).min_by { |player| [ player.rolls.count, order.index(player) ] }
    end

    def next_in_rotation(events)
      rotation_from(rotation_anchor).each do |player|
        next if player.departed?
        return player if player.standing?

        player.character.rise
        (events["risen"] ||= []) << player.character.name
      end

      opening_hero
    end

    def rotation_anchor
      scenes.chronological.where.not(position: length.bond).last&.active_player || opening_hero
    end

    def rotation_from(anchor)
      order = players.in_join_order.includes(:user, :character).to_a
      order.rotate(order.index(anchor).to_i + 1)
    end

    def move_clock_for(position, events)
      planned = planned_clock(position)

      if (length.clock.include?(position) || position == length.low_point) && clock_step < planned
        events["clock"] = planned
        update! clock_step: planned
      end
    end

    def turn_for(position, events)
      return unless (index = length.reversals.index(position))

      reversal = reversals.to_a[index].to_h
      who, turn = reversal["who"], reversal["turn"]
      who = tie_who if index.zero? && twist == "friend_opposed" && who.blank?
      turn = "against" if index.zero? && twist == "friend_opposed" && who == tie_who
      return if who.blank? || turn.blank? || who == heart

      events["turn"] = { "who" => who, "turn" => turn, "was" => standing_of(who) }
      update! standings: standings.to_h.merge(who => turn)
    end
end
