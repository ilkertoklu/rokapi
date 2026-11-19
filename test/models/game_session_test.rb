require "test_helper"
require "turbo/broadcastable/test_helper"

class GameSessionTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper, Turbo::Broadcastable::TestHelper

  test "creating a session enrolls the creator" do
    game_session = GameSession.create!(creator: users(:ilker), card: "mining_town dry_well indebted_smith")

    assert_equal users(:ilker), game_session.players.sole.user
    assert_equal game_session.players.sole, game_session.host
    assert_not game_session.started?
  end

  test "a new session keeps the language it was started in" do
    game_session = I18n.with_locale(:tr) { GameSession.create!(creator: users(:ilker), card: "mining_town dry_well indebted_smith") }

    assert_equal "tr", game_session.locale
    assert_not GameSession.new(creator: users(:ilker), locale: "xx").valid?
  end

  test "title falls back on the place, or on surprise when the card is face down" do
    assert_equal "A fog-bound fishing village", game_sessions(:ilker_solo).title
    assert_equal "Surprise adventure", GameSession.new(surprise: true).title
  end

  test "tone and length are named in the page language" do
    game_session = GameSession.new(tone: "dark", length: "long")

    assert_equal [ "Dark", "Long", "~60 min" ], [ game_session.tone_label, game_session.length_label, game_session.length_estimate ]
  end

  test "a picked card is played as it was shown, with a twist drawn on the server" do
    game_session = GameSession.create!(creator: users(:ilker), card: "salt_caves lost_messenger old_captain")

    assert_equal %w[ salt_caves lost_messenger old_captain ], game_session.card.keys
    assert_not game_session.surprise?
    assert_includes game_session.card.trouble.twists, game_session.twist
  end

  test "a new game is dealt its opening hero's bond, never the chosen one for a mystery" do
    bonds = 30.times.map { GameSession.create!(creator: users(:ilker), card: "mining_town dry_well indebted_smith").bond.key }

    assert_operator bonds.uniq.size, :>, 1
    assert_not_includes bonds, "chosen"
  end

  test "every trouble turns on twists that exist, and every twist fits some trouble" do
    twists = GameSession::Trouble.all.flat_map(&:twists)

    assert_empty twists - GameSession::Twist.keys
    assert_empty GameSession::Twist.keys - twists
  end

  test "a surprise draws a card the player does not see" do
    game_session = GameSession.create!(creator: users(:ilker), card: "")

    assert game_session.surprise?
    assert_kind_of GameSession::Card, game_session.card
  end

  test "a card made of unknown keys is refused" do
    assert_not GameSession.new(creator: users(:ilker), card: "nowhere dry_well indebted_smith").valid?
    assert_not GameSession.new(creator: users(:ilker), card: "mining_town dry_well").valid?
  end

  test "a hand never repeats a place" do
    200.times { assert_equal 3, GameSession::Card.deal(to: users(:sevval)).map(&:place).uniq.size }
  end

  test "a hand never repeats a trouble, and leaves out the creator's latest ones" do
    latest = GameSession::Place.all.first(5).zip(GameSession::Trouble.all.first(5)).map do |place, trouble|
      GameSession.create!(creator: users(:sevval), card: "#{place.key} #{trouble.key} young_guard")
    end

    20.times do
      hand = GameSession::Card.deal(to: users(:sevval))

      assert_equal 3, hand.map(&:trouble).uniq.size
      hand.each do |card|
        elsewhere = GameSession::Place.all.select { it.troubles.include?(card.trouble.key) }.map(&:key) - latest.map(&:place) - (hand - [ card ]).map { it.place.key }
        assert latest.map(&:place).exclude?(card.place.key) || elsewhere.empty?, "#{card.place.key} was played lately"
      end
      assert_empty hand.map { it.trouble.key } & latest.map(&:trouble)
    end
  end

  test "a card draws its trouble and figure from the ones its place holds" do
    20.times do
      GameSession::Card.deal(to: users(:sevval)).each do |card|
        assert_includes card.place.troubles, card.trouble.key
        assert_includes card.place.figures, card.figure.key
      end
    end
  end

  test "every place holds known troubles and figures, and every trouble and figure has a place" do
    troubles, figures = GameSession::Place.all.flat_map(&:troubles), GameSession::Place.all.flat_map(&:figures)

    assert_empty troubles - GameSession::Trouble.keys
    assert_empty figures - GameSession::Figure.keys
    assert_empty GameSession::Trouble.keys - troubles
    assert_empty GameSession::Figure.keys - figures
    assert GameSession::Place.all.all? { it.troubles.size >= GameSession::LATEST + GameSession::Card::HAND }
  end

  test "a new plot steers clear of the creator's earlier stories and every name in them or in the party" do
    earlier = plotted_game(creator: users(:sevval))
    mystery = plotted_game(creator: users(:sevval), card: "mining_town dry_well indebted_smith", cast: %w[Hild Ivo Jory Kell], heart: "Kell", tie: "Hild", turn: {})
    plotted_game(creator: users(:ilker), cast: %w[Pell Quin Rusk Sorrel], heart: "Sorrel", tie: "Pell", turn: {})
    game_session = GameSession.create!(creator: users(:sevval), card: "fishing_village missing_child weather_reader")

    assert_equal [ "Kell jammed the wheel", earlier.stakes ], game_session.earlier_gists
    assert_equal %w[Sevval Hild Ivo Jory Kell Bera Oren Sela Tamsin], game_session.names_to_avoid
    assert_equal [ earlier, mystery ].map(&:id).sort, users(:sevval).created_game_sessions.where.not(plot: nil).ids.sort
  end

  test "starts and calls the narrator once every player has a character" do
    game_session = game_sessions(:ilker_without_character)

    assert_no_enqueued_jobs only: Scene::NarrateJob do
      game_session.start_when_ready
    end
    assert_not game_session.started?
    assert_empty game_session.scenes

    players(:ilker_without_character_host).create_character! race: "human", klass: "warrior", background: "soldier",
      stats: Character::Klass.fetch("warrior").base_stats.merge("strength" => 16, "constitution" => 15, "charisma" => 14)

    assert_enqueued_with job: Scene::NarrateJob do
      game_session.start_when_ready
    end
    assert game_session.reload.started?
    assert game_session.scenes.sole.narrating?
  end

  test "destroying a session cascades through every play record" do
    game_session = plotted_game
    ready_hero game_session.host
    scene = game_session.current_scene
    stub_llm(offering(choices: [ { label: "Lift", stat: "strength" }, { label: "Look", stat: "wisdom" } ]), PROSE) { scene.narrate }
    choice = scene.choices.first
    choice.choose
    scene.roll_dice(by: game_session.host)

    game_session.destroy

    assert_empty Scene.where(game_session_id: game_session.id)
    assert_empty Roll.where(choice_id: choice.id)
    assert_empty Player.where(game_session_id: game_session.id)
    assert_empty Narrator::Conversation.where(game_session_id: game_session.id)
    assert_empty Narrator::Message.all
    assert_empty RubyLLM::ActiveRecord::Usage.all
  end

  test "ongoing scope" do
    assert_includes GameSession.ongoing, game_sessions(:ilker_solo)

    game_sessions(:ilker_solo).finish
    assert_not_includes GameSession.ongoing, game_sessions(:ilker_solo)
  end

  test "a room gets a four digit code and solo gets none" do
    room = GameSession.create!(creator: users(:ilker), card: "mining_town dry_well indebted_smith", room: true)

    assert_match(/\A\d{4}\z/, room.code)
    assert room.multiplayer?
    assert_not game_sessions(:ilker_solo).multiplayer?
  end

  test "a room code stays unique until its room starts" do
    taken = game_sessions(:ilker_room).code
    room = create_room

    assert_not_equal taken, room.code
    assert_raises(ActiveRecord::RecordNotUnique) { room.update! code: taken }

    game_sessions(:ilker_room).update! started_at: Time.current
    assert room.update!(code: taken)
  end

  test "open for join finds a room by code" do
    assert_equal game_sessions(:ilker_room), GameSession.open_for_join("4821")
  end

  test "open for join refuses unknown codes, solo sessions, started and stale rooms" do
    assert_raises(GameSession::NotFound) { GameSession.open_for_join("0000") }
    assert_raises(GameSession::NotFound) { GameSession.open_for_join(nil) }

    game_sessions(:ilker_room).update! created_at: 25.hours.ago
    assert_raises(GameSession::NotFound) { GameSession.open_for_join("4821") }

    game_sessions(:ilker_room).update! created_at: Time.current, started_at: Time.current
    assert_raises(GameSession::NotFound) { GameSession.open_for_join("4821") }
  end

  test "joining a room adds the player once and refreshes the lobby" do
    room = game_sessions(:ilker_room)
    room.update! length: "medium"

    player = nil
    assert_turbo_stream_broadcasts(room) { player = room.join(users(:sevval)) }

    assert_equal users(:sevval), player.user
    assert_equal player, room.join(users(:sevval))
    assert_equal 3, room.players.count
  end

  test "joining a full room is refused" do
    room = game_sessions(:ilker_room)
    assert room.full?, "a short story takes two"

    room.update! length: "medium"
    room.join(users(:sevval))
    2.times { |index| room.join(User.create!(email: "guest#{index}@example.com")) }

    assert room.full?
    assert_raises(GameSession::Full) { room.join(User.create!(email: "late@example.com")) }
  end

  test "joining after the start is refused" do
    room = game_sessions(:ilker_room)
    room.update! started_at: Time.current

    assert_raises(GameSession::NotFound) { room.join(users(:sevval)) }
    assert_equal players(:deniz_room_guest), room.join(users(:deniz))
  end

  test "a room waits for its host even when everyone is ready" do
    room = game_sessions(:ilker_room)

    assert_no_enqueued_jobs only: Scene::NarrateJob do
      players(:ilker_room_host).ready_up(character_attributes)
      assert_turbo_stream_broadcasts(room) { players(:deniz_room_guest).ready_up(character_attributes) }
    end
    assert players(:deniz_room_guest).ready?
    assert room.everyone_ready?
    assert_not room.reload.started?
  end

  test "a room starts only once everyone is ready" do
    room = game_sessions(:ilker_room)
    players(:ilker_room_host).ready_up(character_attributes)

    assert_not room.everyone_ready?
    assert_raises(GameSession::NotReady) { room.start }
    assert_not room.reload.started?

    players(:deniz_room_guest).ready_up(character_attributes)

    assert_enqueued_with job: Scene::NarrateJob do
      room.start
    end
    assert room.reload.started?
    assert_equal players(:ilker_room_host), room.scenes.sole.active_player
  end

  test "solo play stays with the host every scene" do
    game_session = game_sessions(:ilker_without_character)
    players(:ilker_without_character_host).ready_up(character_attributes)
    3.times { game_session.advance }

    assert game_session.reload.started?
    assert_equal [ players(:ilker_without_character_host) ], game_session.scenes.map(&:active_player).uniq
  end

  test "only a finished party game can be played again" do
    assert_not game_sessions(:ilker_room).rematchable?
    assert_not game_sessions(:ilker_solo).tap(&:finish).rematchable?
    assert finished_room.rematchable?
  end

  test "a rematch opens a fresh lobby with the same party and settings" do
    room = finished_room
    room.update! length: "medium"
    sevval = room.players.create!(user: users(:sevval))

    rematch = room.start_rematch(by: users(:deniz))

    assert_not rematch.started?
    assert rematch.lobby?
    assert_not_equal room.code, rematch.code
    assert_equal room.slice(:tone, :length, :locale), rematch.slice(:tone, :length, :locale)
    assert rematch.surprise?, "the rematch draws its card face down"
    assert rematch.bond.present?
    assert_not_equal room.place, rematch.place, "the rematch draws a fresh card"
    assert_equal users(:deniz), rematch.host.user
    assert_equal [ users(:deniz), users(:ilker), users(:sevval) ], rematch.party.map(&:user)
    assert rematch.players.none?(&:ready?)
    assert_equal sevval.user, rematch.player_for(users(:sevval)).user
  end

  test "everyone who asks for a rematch lands in the same lobby" do
    room = finished_room

    first = room.start_rematch(by: users(:deniz))

    assert_no_difference -> { GameSession.count } do
      assert_equal first, room.reload.start_rematch(by: users(:ilker))
    end
    assert_equal users(:deniz), first.host.user
  end

  test "a fallen player is one whose character has no health left" do
    room = finished_room
    players(:deniz_room_guest).character.update! hp: 0

    assert_equal [ false, true ], room.party.map(&:fallen?)
  end

  test "a hero's step runs from making the character to the end of the game" do
    game_session = game_sessions(:ilker_without_character)
    player = players(:ilker_without_character_host)
    assert_equal "character", game_session.step_for(player)

    ready_warrior player
    assert_equal "opening", game_session.step_for(player)

    scene = game_session.scenes.create!(position: 1, active_player: player)
    assert_equal "writing", game_session.step_for(player)

    scene.stall_narration
    assert_equal "stalled", game_session.step_for(player)

    scene.update! state: :choosing, stalled_at: nil
    assert_equal "choosing", game_session.step_for(player)

    choice = scene.choices.create!(label: "Press on", stat: "strength", target: 10)
    choice.choose
    assert_equal "rolling", game_session.step_for(player)

    roll = choice.create_roll!(player: player, value: 15, effects: [])
    assert_equal "outcome", game_session.step_for(player)

    roll.acknowledge
    game_session.finish
    assert_equal "finished", game_session.step_for(player)
  end

  test "in a room, the others watch a hero's turn once the narrator has written it" do
    room = game_sessions(:ilker_room)
    host, deniz = players(:ilker_room_host), players(:deniz_room_guest)
    assert_equal "lobby", room.step_for(deniz)

    room.players.each { it.ready_up(character_attributes) }
    room.start
    assert_equal [ "writing", "writing" ], [ room.step_for(host), room.step_for(deniz) ]

    room.current_scene.choosing!
    assert_equal [ "choosing", "watching" ], [ room.step_for(host), room.step_for(deniz) ]
  end

  test "dice rolled counts every roll of the adventure" do
    game_session = game_sessions(:ilker_solo)
    write_plot game_session
    roll_in game_session, position: 1
    roll_in game_session, position: 2

    assert_equal 2, game_session.dice_rolled
  end

  private
    def finished_room
      game_sessions(:ilker_room).tap do |room|
        room.players.each { it.ready_up(character_attributes) }
        room.update! started_at: 1.hour.ago, ended_at: Time.current
      end
    end

    def roll_in(game_session, position:, value: 15)
      scene = game_session.scenes.create!(position: position, active_player: game_session.host, state: :played)
      Roll.insert!({ choice_id: scene.choices.create!(label: "Press on", stat: "strength", target: 10).id, player_id: game_session.host.id, value: value, effects: [] })
    end

    def create_room
      GameSession.create!(creator: users(:deniz), card: "mining_town dry_well indebted_smith", room: true)
    end

    def character_attributes
      { race: "human", klass: "warrior", background: "soldier",
        stats: Character::Klass.fetch("warrior").base_stats.merge("strength" => 16, "constitution" => 15, "charisma" => 14) }
    end
end
