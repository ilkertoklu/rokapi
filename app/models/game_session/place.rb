class GameSession::Place < Data.define(:key, :troubles, :figures)
  extend Catalog

  translates :text

  ALL = {
    fishing_village: [
      %w[ river_serpent night_stalker flood_rising debt_buyer shipwreck press_ganged
          missing_child dry_well riders_coming called_debt fever missing_healer beast_returns stolen_stores
          broken_wedding witch_bargain lost_messenger false_accusation unlit_beacon set_fire ],
      %w[ weather_reader path_child old_captain weary_smuggler doubted_healer selling_innkeeper lonely_moneylender
          gravedigger ]
    ],
    mining_town: [
      %w[ escaped_killer siege wildfire before_the_snows debt_buyer mine_collapse
          missing_child dry_well called_debt fever missing_healer set_fire beast_returns stolen_stores empty_strongbox
          false_accusation rival_claim cut_off broken_truce ],
      %w[ indebted_smith young_guard ambitious_clerk lonely_moneylender doubted_healer selling_innkeeper gravedigger
          path_child greedy_bridgekeeper ]
    ],
    river_ferry: [
      %w[ river_serpent bounty_hunted flood_rising bandit_toll hanging_judge press_ganged drowned_watchman
          missing_child riders_coming called_debt beast_returns kidnapped broken_wedding lost_messenger
          false_accusation rival_claim cut_off unlit_beacon broken_truce ],
      %w[ greedy_bridgekeeper weary_smuggler selling_innkeeper path_child old_captain young_guard weather_reader ]
    ],
    steppe_camp: [
      %w[ wolf_pack night_stalker wildfire bandit_toll before_the_snows sold_away
          missing_child dry_well riders_coming broken_truce fever missing_healer unlit_beacon beast_returns kidnapped
          stolen_stores broken_wedding witch_bargain rival_claim ],
      %w[ old_hunter weather_reader path_child stable_hand unwilling_heir doubted_healer unknown_bard exiled_noble ]
    ],
    charcoal_camp: [
      %w[ wolf_pack wildfire bandit_toll sold_away
          missing_child called_debt fever set_fire beast_returns kidnapped witch_bargain false_accusation rival_claim
          cut_off ],
      %w[ old_hunter path_child hermit weary_smuggler weather_reader doubted_healer hiding_apprentice unwilling_heir ]
    ],
    border_fort: [
      %w[ escaped_killer siege escort_witness usurper hanging_judge
          riders_coming stolen_seal broken_truce fever missing_healer kidnapped stolen_stores empty_strongbox
          lost_messenger false_accusation rival_claim cut_off unlit_beacon ],
      %w[ young_guard old_captain stable_hand ambitious_clerk exiled_noble doubted_healer weary_smuggler unknown_bard
          indebted_smith greedy_bridgekeeper ]
    ],
    city_docks: [
      %w[ bounty_hunted escort_witness usurper debt_buyer smuggler_king sold_away press_ganged drowned_watchman
          missing_child stolen_seal called_debt fever kidnapped stolen_stores broken_wedding empty_strongbox
          lost_messenger false_accusation rival_claim set_fire ],
      %w[ weary_smuggler lonely_moneylender old_captain ambitious_clerk path_child selling_innkeeper young_guard
          exiled_noble unknown_bard indebted_smith ]
    ],
    salt_caves: [
      %w[ escaped_killer cure_beyond smuggler_king mine_collapse
          missing_child dry_well called_debt fever beast_returns kidnapped witch_bargain lost_messenger
          false_accusation rival_claim cut_off ],
      %w[ hermit path_child weary_smuggler ambitious_clerk hiding_apprentice doubted_healer ]
    ],
    lighthouse_rock: [
      %w[ cure_beyond smuggler_king shipwreck forged_will
          dry_well fever missing_healer unlit_beacon beast_returns stolen_stores witch_bargain lost_messenger
          false_accusation cut_off ],
      %w[ weather_reader old_captain hermit weary_smuggler unwilling_heir ]
    ],
    merchant_ship: [
      %w[ escort_witness smuggler_king shipwreck press_ganged forged_will
          dry_well called_debt fever missing_healer beast_returns kidnapped empty_strongbox false_accusation ],
      %w[ old_captain weary_smuggler lonely_moneylender ambitious_clerk exiled_noble doubted_healer unknown_bard
          weather_reader ]
    ],
    snowbound_pass: [
      %w[ wolf_pack bounty_hunted cure_beyond before_the_snows
          missing_child riders_coming stolen_seal fever missing_healer unlit_beacon beast_returns kidnapped
          stolen_stores lost_messenger false_accusation cut_off ],
      %w[ old_hunter selling_innkeeper weather_reader young_guard path_child exiled_noble weary_smuggler stable_hand
          doubted_healer unknown_bard ]
    ],
    cliff_monastery: [
      %w[ night_stalker siege cure_beyond stolen_relic usurper
          missing_child stolen_seal fever missing_healer unlit_beacon set_fire kidnapped witch_bargain lost_messenger
          false_accusation cut_off ],
      %w[ doubting_novice hermit hiding_apprentice doubted_healer ambitious_clerk exiled_noble unwilling_heir
          path_child gravedigger ]
    ],
    stilt_village: [
      %w[ river_serpent flood_rising bandit_toll drowned_watchman
          missing_child dry_well riders_coming fever missing_healer unlit_beacon beast_returns stolen_stores
          broken_wedding witch_bargain false_accusation rival_claim set_fire ],
      %w[ path_child weather_reader doubted_healer weary_smuggler hermit unwilling_heir gravedigger unknown_bard ]
    ],
    desert_caravanserai: [
      %w[ bounty_hunted bandit_toll escort_witness stolen_relic sold_away
          dry_well riders_coming stolen_seal called_debt fever kidnapped broken_wedding empty_strongbox lost_messenger
          false_accusation rival_claim cut_off set_fire broken_truce ],
      %w[ selling_innkeeper lonely_moneylender weary_smuggler stable_hand path_child unknown_bard exiled_noble
          weather_reader ambitious_clerk ]
    ],
    buried_tunnels: [
      %w[ escaped_killer stolen_relic smuggler_king mine_collapse
          missing_child fever beast_returns kidnapped stolen_stores lost_messenger false_accusation rival_claim
          cut_off ],
      %w[ path_child weary_smuggler hiding_apprentice hermit gravedigger exiled_noble last_of_the_house ]
    ],
    tanners_quarter: [
      %w[ night_stalker flood_rising debt_buyer hanging_judge forged_will
          missing_child dry_well called_debt fever missing_healer kidnapped stolen_stores broken_wedding
          empty_strongbox false_accusation rival_claim set_fire ],
      %w[ unwilling_heir lonely_moneylender indebted_smith ambitious_clerk path_child doubted_healer gravedigger
          unknown_bard last_of_the_house young_guard ]
    ],
    keep_kitchens: [
      %w[ night_stalker siege usurper forged_will
          missing_child dry_well riders_coming stolen_seal broken_truce fever kidnapped stolen_stores broken_wedding
          empty_strongbox witch_bargain false_accusation set_fire ],
      %w[ stable_hand young_guard ambitious_clerk unwilling_heir unknown_bard doubted_healer hiding_apprentice
          path_child ]
    ],
    frozen_lake_lodge: [
      %w[ wolf_pack river_serpent cure_beyond before_the_snows drowned_watchman
          missing_child fever missing_healer unlit_beacon beast_returns kidnapped stolen_stores witch_bargain
          lost_messenger false_accusation cut_off ],
      %w[ old_hunter hermit weather_reader path_child exiled_noble unwilling_heir weary_smuggler doubted_healer ]
    ],
    prison_island: [
      %w[ escaped_killer escort_witness hanging_judge shipwreck drowned_watchman
          dry_well fever missing_healer set_fire kidnapped stolen_stores lost_messenger false_accusation cut_off ],
      %w[ young_guard exiled_noble weary_smuggler old_captain doubted_healer gravedigger doubting_novice
          ambitious_clerk ]
    ],
    burial_mounds: [
      %w[ wolf_pack wildfire stolen_relic forged_will
          missing_child riders_coming broken_truce fever beast_returns kidnapped witch_bargain lost_messenger
          rival_claim ],
      %w[ old_hunter gravedigger hermit weather_reader last_of_the_house unwilling_heir path_child unknown_bard exiled_noble ]
    ]
  }.map { |key, (troubles, figures)| new(key: key.to_s, troubles: troubles, figures: figures) }.freeze
end
