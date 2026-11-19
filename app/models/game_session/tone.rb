class GameSession::Tone < Data.define(:key, :harm, :brief)
  extend Catalog

  translates :label

  ALL = [
    new(key: "fun", harm: 0.6,
        brief: "A tall tale told with a straight face. The trouble is real to the people in it, but no one dies on the page; a failure costs dignity before blood, and a fallen hero is out cold. Whatever is behind the trouble is a weakness someone could laugh about in a year."),
    new(key: "balanced", harm: 1.0,
        brief: "An adventure. The danger is real and people can die, though never cheaply; most people are decent and afraid. Victory puts things right; defeat leaves something to mend. Humour comes from the characters, not the teller."),
    new(key: "dark", harm: 1.4,
        brief: "A tragedy held off. Someone pays whatever the heroes do; violence is brief, has weight and stays. No one is only a villain. Victory saves what can still be saved; defeat is the feared thing come true. Nothing is played for a laugh, and no wound is dwelt on.")
  ].freeze

  def to_s = key
end
