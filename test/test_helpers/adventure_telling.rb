module AdventureTelling
  def tell_adventure(game_session, title:, turns:, outcome: "victory", ended_at: Time.current)
    game_session.update! plot_title: title, started_at: ended_at - 25.minutes
    showdown = game_session.length.scenes

    turns.each.with_index(showdown - turns.size + 1) do |(player, scene_title, label, value), position|
      scene = game_session.scenes.create! position: position, active_player: player, state: :played,
        title: scene_title, location: "Whitebend", narration: "#{scene_title} opens before you."
      scene.choices.create! label: "Walk away from #{scene_title}", stat: "wisdom", target: 10
      choice = scene.choices.create! label: label, stat: "strength", target: 10, chosen_at: ended_at
      Roll.insert!({ choice_id: choice.id, player_id: player.id, value: value, modifier: 2, acknowledged_at: ended_at,
        effects: value + 2 >= 10 ? [] : [ { "kind" => "harm", "amount" => 3 } ] })
    end

    game_session.scenes.find_by(position: showdown)&.update! epilogue: "So ends #{title}."
    game_session.update! outcome: outcome, ended_at: ended_at
  end

  CAST = %w[Bera Oren Sela Tamsin].freeze

  def plot_for(game_session, cast: CAST, heart: "Tamsin", tie: "Bera", turn: { "who" => "Oren", "turn" => "lost" }, **overrides)
    length = game_session.length
    movers = cast - [ heart, turn.to_h["who"] ]

    {
      "title" => "The Mill Wheel",
      "places" => [ { "name" => "Mill", "feature" => "a wheel that will not turn" }, { "name" => "Ford", "feature" => "a drowned cart" },
                    { "name" => "Keep", "feature" => "a locked tower" } ].first(game_session.genre.route? ? length.legs + 1 : 3),
      "opening" => "The mill wheel has stopped.", "stakes" => "The valley starves by the first snow.",
      "cast" => cast.map { { "name" => it, "role" => "a miller", "wants" => "bread", "fears" => "winter", "manner" => "curt" } },
      "tie" => { "who" => tie, "known" => "they shared a cell in the keep", "asks" => "carry the debt to the keep" }, "heart" => heart,
      "clock" => [ "the granary empties", "the millers leave", "the snow comes" ],
      "reversals" => length.reversals.map.with_index { |_, index| { "what" => "the reversal #{index + 1}" }.merge(index.zero? ? turn.to_h : {}) },
      "pressures" => length.pressure_scenes.map.with_index { |_, index| { "who" => movers[index % movers.size], "does" => "blocks #{index + 1}", "needs" => "asks #{index + 1}" } },
      "edges" => length.edges.map.with_index(1) { |_, number| "edge #{number}" },
      "showdown" => "The wheel breaks loose.", "price" => "the debt",
      "surface" => "the river spirit did it", "truth" => "#{heart} jammed the wheel", "cover" => "#{heart} prays loudly",
      "doubts" => (cast - [ heart ]).map { { "who" => it, "seen" => "seen near the wheel" } }
    }.merge(overrides.deep_stringify_keys)
  end

  def write_plot(game_session, **options)
    game_session.update! plot: plot_for(game_session, **options)
    game_session.update! standings: { game_session.tie_who => "with" }
    game_session
  end

  def plotted_game(length: "short", card: "fishing_village missing_child weather_reader", bond: "debt", tone: "balanced", creator: users(:ilker), **plot)
    write_plot GameSession.create!(creator:, length:, card:, bond:, tone:), **plot
  end

  def ready_hero(player, klass: "warrior")
    player.ready_up race: "human", klass:, background: "soldier", stats: Character::Klass.fetch(klass).suggested_stats
  end

  def advance_to(game_session, position)
    game_session.advance until game_session.current_scene&.position.to_i >= position
    game_session.current_scene
  end

  def ready_warrior(player)
    player.create_character! race: "human", klass: "warrior", background: "soldier",
      stats: Character::Klass.fetch("warrior").base_stats.merge("strength" => 16, "constitution" => 15, "charisma" => 14)
  end
end
