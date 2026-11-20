module Scene::Offering
  extend ActiveSupport::Concern

  NEEDS_NAME = %w[lose_item setback aid heal standing].freeze

  included do
    validate :offer_holds_together, on: :offer
  end

  def offer(title:, location:, choices:)
    return if self.choices.any?

    transaction do
      assign_attributes title: title.to_s.squish.presence, location: location.to_s.squish.presence
      moves = choices.map { normalized(it.to_h.deep_stringify_keys) }
      (accusing? ? moves.shuffle : moves).each { self.choices.build(it) }
      save!(context: :offer)
    end
  rescue ActiveRecord::RecordInvalid
    self.choices.reset
    restore_attributes
    raise
  end

  def named_in(label)
    game_session.cast_names.select { |name| label.to_s.match?(/(?<![[:alpha:]])#{Regexp.escape(name)}(?![[:alpha:]])/) }
  end

  private
    def normalized(move)
      label = move["label"].to_s.squish
      showdown? ? showdown_move(label) : ordinary_move(move, label)
    end

    def showdown_move(label)
      { label:, stat: active_player.character.best_stat, target: Roll::Rules::SHOWDOWN_TARGET,
        reward_name: (named_in(label).first if accusing?) }
    end

    def ordinary_move(move, label)
      difficulty = Choice::TARGETS.key?(move["difficulty"]) ? move["difficulty"] : "medium"
      risk_kind, risk_name = kind_and_name(move["risk"], Choice::RISKS, "health")
      reward_kind, reward_name = kind_and_name(move["reward"], Choice::REWARDS, "none")

      if breather?
        reward_kind, reward_name = "none", nil unless %w[standing none].include?(reward_kind)
        risk_kind, risk_name = "setback", I18n.t("scene.shaken", locale: game_session.locale) unless %w[standing setback].include?(risk_kind)
      end

      risk_kind, risk_name = "health", nil unless risk_holds?(risk_kind, risk_name)
      reward_kind, reward_name = "none", nil unless reward_holds?(reward_kind, reward_name)
      risk_name = cast_name(risk_name) if risk_kind == "standing"
      reward_name = cast_name(reward_name) if reward_kind == "standing"
      difficulty = "medium" if difficulty == "easy" && reward_kind != "none"

      { label:, stat: move["stat"], target: Choice::TARGETS.fetch(difficulty),
        risk_kind:, risk_name: (risk_name if NEEDS_NAME.include?(risk_kind)),
        reward_kind:, reward_name: (reward_name if NEEDS_NAME.include?(reward_kind)) }
    end

    def kind_and_name(part, kinds, fallback)
      part = part.to_h
      kind = kinds.include?(part["kind"]) ? part["kind"] : fallback
      [ kind, part["name"].to_s.squish.presence ]
    end

    def risk_holds?(kind, name)
      case kind
      when "lose_item" then active_player.character.items.carried.exists?(name: name)
      when "setback" then name.present?
      when "standing"
        (who = cast_name(name)) && who != game_session.heart && %w[lost against].exclude?(game_session.standing_of(who))
      else true
      end
    end

    def reward_holds?(kind, name)
      case kind
      when "aid", "heal" then name.present?
      when "standing" then winnable.include?(cast_name(name))
      else true
      end
    end

    def cast_name(name)
      return if name.blank?

      game_session.cast_names.find { it == name } || named_in(name).first
    end

    def offer_holds_together
      moves = choices.to_a
      labels = moves.map(&:label)

      errors.add :base, "Offer two or three moves." unless moves.size.between?(2, 3)
      errors.add :base, "Every move needs a label." if labels.any?(&:blank?)

      if accusing?
        errors.add :base, "Offer three moves." unless moves.size == 3
        moves.each { errors.add :base, %(The move "#{it.label}" must name exactly one person in the cast.) unless named_in(it.label).size == 1 }
        accused = moves.map(&:reward_name)
        errors.add :base, "Each move names a different person, and one of them is the one at the heart of it." unless accused.uniq.size == moves.size && accused.include?(game_session.heart)
      elsif !showdown?
        moves.each { errors.add :base, %(The move "#{it.label}" needs one of the abilities #{Character::Stat.keys.join(", ")}.) unless Character::Stat.keys.include?(it.stat) }
        errors.add :base, "Each move needs a different ability." unless moves.map(&:stat).uniq.size == moves.size

        edges = moves.count(&:edge?)
        if edge_in_reach
          errors.add :base, "Exactly one move goes after the edge in reach." unless edges == 1
        elsif edges.positive?
          errors.add :base, "No edge is in reach in this scene: no move goes after one."
        end
      end
    end
end
