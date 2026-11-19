class GameSession::Trouble < Data.define(:key, :genre, :twists, :magical)
  extend Catalog

  translates :text

  MAGICAL = %w[ witch_bargain ].freeze

  ALL = {
    missing_child: [ "rescue", %w[ asker_is_cause villain_protects left_willingly no_villain second_chance one_of_two ] ],
    dry_well: [ "mystery", %w[ helper_profits cover_for_worse no_villain old_wrong abandon_place cause_must_help ] ],
    riders_coming: [ "defense", %w[ old_wrong abandon_place helper_profits friend_opposed one_of_two asker_is_cause ] ],
    stolen_seal: [ "mystery", %w[ asker_is_cause unwitting_helper outsider_framed cover_for_worse both_hide_same villain_protects ] ],
    broken_truce: [ "defense", %w[ both_hide_same old_wrong outsider_framed friend_opposed second_chance helper_profits ] ],
    called_debt: [ "foe", %w[ helper_profits old_wrong villain_protects dear_price second_chance friend_opposed ] ],
    fever: [ "journey", %w[ dear_price fixer_runs no_villain helper_profits one_of_two second_chance ] ],
    missing_healer: [ "rescue", %w[ left_willingly fixer_runs villain_protects asker_is_cause dear_price one_of_two ] ],
    unlit_beacon: [ "mystery", %w[ no_villain one_of_two second_chance cover_for_worse helper_profits asker_is_cause ] ],
    set_fire: [ "mystery", %w[ outsider_framed unwitting_helper asker_is_cause old_wrong cover_for_worse villain_protects ] ],
    beast_returns: [ "hunt", %w[ trouble_shields old_wrong no_villain helper_profits cause_must_help abandon_place ] ],
    kidnapped: [ "rescue", %w[ left_willingly asker_is_cause villain_protects one_of_two friend_opposed dear_price ] ],
    stolen_stores: [ "mystery", %w[ no_villain unwitting_helper outsider_framed helper_profits villain_protects second_chance ] ],
    broken_wedding: [ "mystery", %w[ left_willingly both_hide_same old_wrong villain_protects friend_opposed break_the_rule ] ],
    empty_strongbox: [ "mystery", %w[ no_villain unwitting_helper outsider_framed cover_for_worse second_chance asker_is_cause ] ],
    witch_bargain: [ "foe", %w[ dear_price old_wrong villain_protects break_the_rule cause_must_help friend_opposed ] ],
    lost_messenger: [ "journey", %w[ left_willingly villain_protects cover_for_worse helper_profits unwitting_helper one_of_two ] ],
    false_accusation: [ "mystery", %w[ outsider_framed villain_protects both_hide_same friend_opposed unwitting_helper asker_is_cause ] ],
    rival_claim: [ "foe", %w[ old_wrong helper_profits abandon_place friend_opposed both_hide_same break_the_rule ] ],
cut_off: [ "journey", %w[ abandon_place one_of_two asker_is_cause helper_profits trouble_shields cover_for_worse ] ],
wolf_pack: [ "hunt", %w[ trouble_shields old_wrong no_villain helper_profits friend_opposed dear_price ] ],
escaped_killer: [ "hunt", %w[ left_willingly old_wrong friend_opposed second_chance break_the_rule helper_profits ] ],
river_serpent: [ "hunt", %w[ trouble_shields no_villain old_wrong cause_must_help abandon_place dear_price ] ],
night_stalker: [ "hunt", %w[ no_villain helper_profits trouble_shields one_of_two friend_opposed old_wrong ] ],
bounty_hunted: [ "hunt", %w[ second_chance friend_opposed left_willingly old_wrong helper_profits break_the_rule ] ],
flood_rising: [ "defense", %w[ helper_profits no_villain abandon_place one_of_two dear_price old_wrong ] ],
siege: [ "defense", %w[ friend_opposed fixer_runs old_wrong dear_price abandon_place second_chance ] ],
wildfire: [ "defense", %w[ no_villain abandon_place one_of_two helper_profits dear_price cause_must_help ] ],
bandit_toll: [ "defense", %w[ old_wrong helper_profits friend_opposed second_chance abandon_place break_the_rule ] ],
escort_witness: [ "journey", %w[ friend_opposed second_chance left_willingly helper_profits dear_price break_the_rule ] ],
cure_beyond: [ "journey", %w[ dear_price fixer_runs one_of_two helper_profits second_chance cause_must_help ] ],
before_the_snows: [ "journey", %w[ abandon_place one_of_two dear_price friend_opposed no_villain helper_profits ] ],
stolen_relic: [ "journey", %w[ old_wrong break_the_rule left_willingly dear_price friend_opposed second_chance ] ],
usurper: [ "foe", %w[ friend_opposed old_wrong helper_profits second_chance dear_price break_the_rule ] ],
debt_buyer: [ "foe", %w[ helper_profits old_wrong abandon_place dear_price friend_opposed second_chance ] ],
smuggler_king: [ "foe", %w[ friend_opposed helper_profits second_chance old_wrong break_the_rule one_of_two ] ],
hanging_judge: [ "foe", %w[ old_wrong friend_opposed dear_price break_the_rule helper_profits second_chance ] ],
mine_collapse: [ "rescue", %w[ one_of_two dear_price helper_profits no_villain cause_must_help fixer_runs ] ],
sold_away: [ "rescue", %w[ left_willingly helper_profits one_of_two friend_opposed dear_price old_wrong ] ],
shipwreck: [ "rescue", %w[ no_villain one_of_two dear_price helper_profits fixer_runs second_chance ] ],
press_ganged: [ "rescue", %w[ left_willingly one_of_two friend_opposed helper_profits dear_price second_chance ] ],
forged_will: [ "mystery", %w[ asker_is_cause both_hide_same cover_for_worse outsider_framed old_wrong unwitting_helper ] ],
drowned_watchman: [ "mystery", %w[ cover_for_worse villain_protects unwitting_helper no_villain outsider_framed helper_profits ] ]
  }.map { |key, (genre, twists)| new(key: key.to_s, genre: genre, twists: twists, magical: MAGICAL.include?(key.to_s)) }.freeze

  def self.of(genre) = all.select { it.genre == genre.to_s }
end
