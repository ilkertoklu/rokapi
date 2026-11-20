module Scene::Cued
  extend ActiveSupport::Concern

  GRADES = { "critical" => "a critical success", "success" => "a success", "failure" => "a failure",
             "heavy" => "a heavy failure", "catastrophe" => "a catastrophe" }.freeze

  def beat
    case kind
    when "hook" then hook_beat
    when "bond" then bond_beat
    when "reversal" then reversal_beat
    when "breather" then breather_beat
    when "low_point" then low_point_beat
    when "showdown" then showdown_beat
    when "clock"
      [ ("the trouble moves on: #{clock_text(events["clock"])}" if events["clock"]), pressure_beat ].compact.join("; ")
    else pressure_beat
    end.then { doubts_beat.empty? ? it : "#{it.delete_suffix(".")}#{doubts_beat}." }
  end

  def report_lines
    lines = []
    lines << "[Used] #{used.map { "#{it.character.name} used #{it.name}" }.to_sentence}." if used.any?

    if (wrong = wrong_accusation)
      lines << "[Wrong accusation] #{wrong.scene.active_player.character.name} named #{wrong.accused}, and it was not them. #{wrong.accused} pays for it."
    elsif (roll = reported_roll)
      hero = roll.player.character.name
      facts = roll.effects.filter_map { effect_fact(it, hero) }
      lines << "[Roll] #{hero} tried \"#{roll.choice.label}\": #{GRADES.fetch(roll.grade)}.#{" #{facts.join(". ")}." if facts.any?}"
      lines << "[Won] #{roll.success? ? "It" : "Even so, it"} wins edge #{won_edge_number(roll)}." if roll.edge_won?
      lines << "[Worse] That failure lets the trouble move on: #{clock_text(roll.clock_step)}." if roll.clock_step
      lines << "[Fallen] #{hero} is down, alive, and misses a turn." if roll.player.character.fallen? && !concluding?
    end

    events.fetch("risen", []).each do |name|
      hero = game_session.party.filter_map(&:character).find { it.name == name }
      lines << "[Risen] #{name} is back up, at #{hero&.hp} health."
    end

    lines << "[Standing: #{standing_changes.join("; ")}.]" if standing_changes.any?
    lines
  end

  def turn_line
    character = active_player.character
    "#{character.name}'s turn. #{character.sheet}"
  end

  def also_up
    companions.filter_map { it.character&.name }
  end

  def edge_line
    return if showdown? || !(n = edge_in_reach)

    through = case kind
    when "bond" then game_session.tie_who
    when "clock", "complication" then pressure&.dig("who")
    end

    "[Edge #{n} is in reach: only one move goes after it#{", through what #{through} #{through_what}" if through}.]"
  end

  def win_over_line
    names = winnable
    "[A move may go after winning #{names.to_sentence(two_words_connector: " or ", last_word_connector: ", or ")} over, by what they want or fear.]" if names.any? && !showdown?
  end

  def showdown_line
    return unless showdown?

    game = game_session
    won, never = (1..length.edges.size).partition { it <= game.edges_won }
    parts = []
    parts << "Won: #{edges_words(won)}." if won.any?
    parts << "Never won: #{edges_words(never)}." if never.any?
    parts << "With them: #{game.with_them.to_sentence}." if game.with_them.any?
    parts << "Against them: #{game.against_them.to_sentence}." if game.against_them.any?
    "[Showdown] #{parts.join(" ")}"
  end

  def epilogue_lines
    game = game_session
    roll = self.roll
    lines = report_lines
    party_fell = game.party_fallen?

    if roll && showdown?
      carried = [ edges_carried(roll), stood_carried(roll) ].compact
      lines << "[Showdown] #{carried.join(" ")}" if carried.any?
    end
    lines << "#{roll.player.character.name} falls, and no hero is left standing." if party_fell && roll

    won, never = (1..length.edges.size).partition { it <= game.edges_won }
    lines << "The story ends in #{game.outcome}."
    lines << [ ("Won: #{edges_words(won)}." if won.any?), ("Never won: #{edges_words(never)}." if never.any?) ].compact.join(" ")
    lines << "Tell what came of the move as it happens, in about two hundred words: it is the scene's last beat and the story's biggest. Then the ending, in about two hundred and fifty, where no one is \"you\" and everyone is by name."
    lines << (party_fell && game.genre.fallen ? game.genre.fallen : game.genre.ending)
    lines << "End by answering how the story opened, with the opening hero's bond as the story leaves it, kept or broken, and what that made of them." if game.opening_hero_present?
    lines.compact_blank
  end

  private
    def previous_scene
      game_session.scenes.find_by(position: position - 1)
    end

    def reported_roll
      concluding? ? roll : previous_scene&.roll
    end

    def edges_carried(roll)
      without_edges = roll.total - roll.edge_modifier
      with_all_edges = without_edges + GameSession::Progressing::EDGE_WEIGHT.to_i

      if roll.success? && roll.edge_modifier.positive? && without_edges < roll.target
        "What they had won carried it."
      elsif !roll.success? && with_all_edges >= roll.target
        "What they never won would have carried it."
      end
    end

    def stood_carried(roll)
      if roll.success? && roll.standing_modifier.positive? && roll.total - roll.standing_modifier < roll.target
        "Those who stood with them carried it."
      elsif !roll.success? && roll.standing_modifier.negative? && roll.total - roll.standing_modifier >= roll.target
        "Those who stood against them cost it."
      end
    end

    def wrong_accusation
      chosen_choice if accusing? && concluding? && chosen_choice && chosen_choice.roll.nil?
    end

    def used
      since = previous_scene&.created_at || created_at
      Item.joins(character: :player).where(players: { game_session_id: game_session_id }).used_since(since).includes(:character)
    end

    def standing_changes
      changes = []
      if (roll = reported_roll)
        roll.effects_of("standing").each do |effect|
          changes << case effect["side"]
          when "with" then "#{effect["name"]} stands with the heroes"
          when "against" then "#{effect["name"]} stands against them"
          else "#{effect["name"]} no longer stands with them"
          end
        end
      end
      if (turn = events["turn"])
        changes << { "lost" => "#{turn["who"]} is lost to them", "against" => "#{turn["who"]} stands against them", "with" => "#{turn["who"]} stands with the heroes" }.fetch(turn["turn"])
      end
      changes
    end

    def effect_fact(effect, hero)
      case effect["kind"]
      when "harm" then "#{hero} loses #{effect["amount"]} health"
      when "lose_item" then "#{hero} loses #{effect["name"]}"
      when "gain_item" then "#{hero} gains #{effect["name"]}"
      when "setback" then "#{hero} suffers a setback, #{effect["name"]} (#{effect["amount"]}, two rolls)"
      end
    end

    def won_edge_number(roll)
      won_before = game_session.rolls.where(id: ...roll.id).count { it.edge_won? }
      [ won_before + 1, length.edges.size ].min
    end

    def edges_words(numbers)
      "#{numbers.one? ? "edge" : "edges"} #{numbers.to_sentence}"
    end

    def clock_text(step)
      game_session.clock.to_a[step.to_i - 1].to_s
    end

    def current_clock_text
      clock_text([ game_session.clock_step, 1 ].max)
    end

    def opening_name
      game_session.opening_hero.character&.name || game_session.opening_hero.name
    end

    def hook_beat
      text = format(game_session.genre.hook_beat, hero: opening_name)
      game_session.bond.chosen? ? "#{text.delete_suffix(".")}; the gift shows itself, and someone in the cast knows it from the old tales." : text
    end

    def bond_beat
      return "the trouble presses again: #{current_clock_text}" unless game_session.opening_hero_present?

      "#{game_session.tie_who}, who stands with the heroes, asks of #{opening_name} what the bond asks: #{game_session.tie.to_h["asks"]}."
    end

    def pressure_beat
      move = pressure
      return "the trouble presses again: #{current_clock_text}" if move.nil? || game_session.standing_of(move["who"]) == "lost"

      if game_session.standing_of(move["who"]) == "with"
        "#{move["who"]}, who stands with the heroes, needs something: #{move["needs"]}"
      else
        "#{move["who"]} acts: #{move["does"]}"
      end
    end

    def through_what
      return "asks" if kind == "bond"

      game_session.standing_of(pressure&.dig("who")) == "with" ? "needs" : "does"
    end

    def reversal_beat
      game = game_session
      index = length.reversals.index(position)
      reversal = game.reversals.to_a[index].to_h
      turn = events["turn"]
      text = +"the reversal: #{reversal["what"]}. The person at the heart of it is in the scene"
      text << ", and someone the surface suspects" if game.genre.mystery?

      if turn
        case turn["turn"]
        when "lost"
          text << "; #{turn["who"]} is lost to the heroes"
          text << ", though they stood with them: let it cost" if turn["was"] == "with"
        when "against" then text << "; #{turn["who"]} turns against the heroes"
        when "with" then text << "; #{turn["who"]} comes over to the heroes"
        end
      end

      text << "; the road now leads on to #{game.places.to_a[index + 1].to_h["name"]}" if game.genre.route?
      text << "; it is the foe's doing, and the foe is seen in it" if game.genre.foe?
      "#{text}."
    end

    def breather_beat
      game = game_session
      index = length.breathers.index(position)
      reversal_who = game.reversals.to_a[index].to_h["who"]
      name = if reversal_who && game.standing_of(reversal_who) != "lost"
        reversal_who
      else
        candidates = game.cast_names - [ game.heart ] - game.standings.to_h.select { |_, side| side == "lost" }.keys
        candidates.find { game.standing_of(it) == "with" } || candidates.first
      end

      "a breath after the turn: nothing new goes wrong; the heroes take stock with #{name}, who says what they want or fear now, and the scene ends on a choice about people, not on a threat. No edge is in reach here, and the moves risk only a standing or a condition."
    end

    def low_point_beat
      game = game_session
      card = game.low_point
      card = "cost" if card == "bond" && (!game.opening_hero_present? || game.standing_of(game.tie_who) == "lost")
      ally = game.with_them.first
      card = (game.genre.mystery? ? nil : "dilemma") if card == "cost" && ally.nil?

      half = case card
      when "bond"
        if game.genre.mystery?
          return "the trouble moves on, from a side the last move did not cover: #{clock_text(3)}; and #{game.tie_who} holds #{opening_name} to what the bond asks, now: one move keeps the promise instead of going after the clock step."
        end
        "and what #{opening_name}'s bond asks, promised or refused, through #{game.tie_who}, now stands against another thing the showdown puts in the balance: they cannot have both, and the showdown will make them choose."
      when "dilemma" then "and two of the things the showdown puts in the balance are set against each other: the showdown will make them choose."
      when "cost" then "and #{ally} pays for standing with them."
      end

      [ "the trouble moves on, from a side the last move did not cover: #{clock_text(3)}", half ].compact.join("; ") + " The moves here go after the clock step, not the choice."
    end

    def showdown_beat
      game = game_session
      text = game.genre.showdown_beat.delete_suffix(".")
      text << "; one move gives up what the bond asks" if game.opening_hero_present? && !game.genre.mystery?
      text << "; a move that does not pay what using the gift costs, or made without the gift, at best holds the old thing off" if game.bond.chosen?
      "#{text}."
    end

    def doubts_beat
      game = game_session
      return "" unless game.genre.mystery?

      mentioned = case kind
      when "bond" then [ game.tie_who ]
      when "clock", "complication" then [ pressure&.dig("who") ]
      when "reversal" then [ events.dig("turn", "who") ]
      else []
      end.compact

      fresh = mentioned.select { |name| game.doubt_of(name) && !doubt_shown_before?(name) }
      fresh.map { "; #{it} is seen #{game.doubt_of(it)}" }.join
    end

    def doubt_shown_before?(name)
      game_session.scenes.where(position: ...position).any? do |scene|
        case scene.kind
        when "bond" then game_session.tie_who == name
        when "clock", "complication" then scene.pressure&.dig("who") == name
        when "reversal" then scene.events.dig("turn", "who") == name
        else false
        end
      end
    end
end
