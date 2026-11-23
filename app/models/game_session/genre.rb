class GameSession::Genre < Data.define(:key, :texts)
  extend Catalog

  translates :label

  ARRIVAL = "open on where %{hero} is and why they came, in a sentence or two, before anything goes wrong"
  BOND_SHOWN = "when the person %{hero}'s bond runs through first meets them, two or three sentences of %{hero}'s own memory tell plainly what the bond is about and how the two know each other, so a player who never heard of it can follow; what it asks waits for its own scene"

  SETTLED = "each move settles the plot's showdown a different way, by what it saves and what it gives up, and leans on what the heroes have won and on those who stand with them, never on what they never won; the roll decides the ending."

  PLACE = {
    premise: "No secret to solve: the heroes know what they face, and the edges are what they need to face it.",
    opening: "Why the heroes have come here, in one plain sentence, then the one thing that goes wrong in front of them and why they cannot walk away. It names at most two of the cast.",
    places: "The few places the story moves through, the opening's first, each unlike the others.",
    hook_beat: "#{ARRIVAL}; then the trouble from the plot's opening reaches them, with one of the cast there; #{BOND_SHOWN}; the rest of the cast can wait.",
    showdown_beat: SETTLED,
    price: "What settling the showdown can cost: the two or three things in the balance, each of which one way of settling it gives up. One of them is what the opening hero's bond asks.",
    ending: "A victory keeps what the move chose to save and pays what it gave up; a defeat loses what the move tried to save, and what it gave up is gone all the same."
  }.freeze

  MYSTERY = PLACE.merge(
    premise: "One truth, with no second secret behind it.",
    opening: "Why the heroes have come here, in one plain sentence, then the trouble they walk into, who meets them there, and why they cannot walk away from it. It names at most two of the cast.",
    secrets: {
      surface: "What everyone there takes for the truth, and whom it blames. It is wrong, and easy to believe.",
      truth: "The one hidden truth, in plain words: what is really going on, who is at the heart of it and why.",
      cover: "What the person at the heart of it does in the open, in front of the heroes, to keep the truth hidden: two or three things the surface explains and the truth explains better."
    },
    telling: [
      "Everyone who is not hiding the truth believes the surface until they themselves are shown otherwise; it is what people say and act on, never a fact you tell.",
      "Until the story ends, the truth comes out only through the edges, each as something seen or heard, its meaning left to the players.",
      "A move that goes after an edge names where the hero looks or whom they press, never what is there to find."
    ].join("\n"),
    hook_beat: "#{ARRIVAL}; then the trouble from the plot's opening draws them in, with the person at the heart of it there as what they seem to be, and one other the surface could point to; #{BOND_SHOWN}; the rest of the cast can wait.",
    showdown_beat: "three moves, each naming one person in the cast and no other, a different one each, as the one at the heart of it, one of them rightly; the labels are built alike and give no reasons; the roll decides the ending.",
    price: "What the truth, told, costs: who is hurt by it coming out. One of those hurt is the one the opening hero's bond promises to protect.",
    ending: "The whole truth comes out plainly, in what is said and done: what the heroes uncovered, they act on; what they never found comes out without them, from someone in the cast with a reason to say it now, and in defeat too late. A victory pays the price of it being told. If they named the right one and still lost, the truth is out but too late to save what the stakes put at risk.",
    fallen: "The whole truth comes out plainly, said and done without them, too late.",
    edge: "Each is one thing a hero can see or hear, can come to light in more than one place or from more than one mouth, and makes one more part of the surface impossible to believe. None names the person at the heart of it; together they show all of the truth and leave only one person it can be."
  ).freeze

  ROAD = PLACE.merge(
    premise: "A road to its end: the heroes must get somewhere, and the way, and those who travel it with them, are the story. The cast travel with them or follow; the trouble closes in along the road.",
    places: "The road, in order: one place for each part of the journey between the plot's turns, and last the place of the showdown; each unlike the others.",
    telling: "The story moves along the plot's places in order, one part of the road after each turn, and never goes back. Those who travel with the heroes are tested by the road.",
    hook_beat: "#{ARRIVAL}; then the trouble from the plot's opening sets them on the road, with someone in the cast who will travel with them; #{BOND_SHOWN}.",
    showdown_beat: "at the road's end, #{SETTLED}",
    edge: "Each makes the way passable: the way itself, a guide, or passage bought or earned."
  ).freeze

  FOE = PLACE.merge(
    premise: "A foe with a face and a plan: the heroes know who is behind the trouble, and the story is how they stop them. The clock is their plan, each turn is a move of theirs, and they have a hand in what the opening hero's bond is about.",
    telling: "The person at the heart of it is the foe, known from the start: they act through others, show their hand in every turn, and are never beaten before the showdown.",
    hook_beat: "#{ARRIVAL}; then the trouble from the plot's opening reaches them, with the foe's hand in it and the foe not yet met; #{BOND_SHOWN}.",
    showdown_beat: "face to face with the foe, #{SETTLED.sub("the plot's showdown", "it")}",
    edge: "Each turns the foe's plan against them or brings the heroes to them: a weakness, someone of theirs from outside the cast won away, or where they will be and when."
  ).freeze

  ALL = [
    new(key: "mystery", texts: MYSTERY),
    new(key: "hunt", texts: PLACE.merge(edge: "Each is one thing learned or won about what is hunted: where it goes, what draws it, what harms it.")),
    new(key: "rescue", texts: PLACE.merge(edge: "Each is one thing learned or won about the one held: where they are, the way in, who guards them and when.")),
    new(key: "defense", texts: PLACE.merge(edge: "Each makes the place harder to take: someone outside the cast won over, a weak spot made fast, or what the attackers mean to do.")),
    new(key: "journey", texts: ROAD),
    new(key: "foe", texts: FOE)
  ].freeze

  %i[premise opening places hook_beat showdown_beat price ending edge].each do |text|
    define_method(text) { texts.fetch(text) }
  end

  def to_s = key

  def mystery? = key == "mystery"
  def route? = key == "journey"
  def foe? = key == "foe"

  def secrets = texts.fetch(:secrets, {})
  def telling = texts[:telling].then { it ? "#{it}\n" : "" }
  def fallen = texts[:fallen]
end
