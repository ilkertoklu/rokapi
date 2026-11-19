class GameSession::Length < Data.define(:key, :scenes, :party, :harm, :cast, :edges, :bond, :reversals, :breathers, :clock, :pressures)
  extend Catalog

  translates :label, :estimate

  ALL = [
    new(key: "short", scenes: 7, party: 2, harm: 1.0, cast: 3..4, edges: [ 2, 3, 5 ], bond: 3, reversals: [ 4 ], breathers: [],
        clock: [ 2, 5 ], pressures: [ [ 2 ], [ 5 ] ]),
    new(key: "medium", scenes: 12, party: 5, harm: 1.0, cast: 3..4, edges: [ 2, 4, 8, 10 ], bond: 2, reversals: [ 6 ], breathers: [ 7 ],
        clock: [ 3, 8 ], pressures: [ [ 3, 4, 5 ], [ 8, 9, 10 ] ]),
    new(key: "long", scenes: 18, party: 5, harm: 1.0, cast: 4..5, edges: [ 2, 5, 9, 12, 15 ], bond: 2, reversals: [ 7, 13 ], breathers: [ 8, 14 ],
        clock: [ 4, 10 ], pressures: [ [ 3, 4, 5, 6 ], [ 9, 10, 11, 12 ], [ 15, 16 ] ])
  ].freeze

  def to_s = key

  def low_point = scenes - 1
  def pressure_scenes = pressures.flatten
  def legs = reversals.size + 1
end
