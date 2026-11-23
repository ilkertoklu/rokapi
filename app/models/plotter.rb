class Plotter < RubyLLM::Agent
  model "gpt-6.1-sol"
  inputs :game_session
  thinking effort: :low
  max_output_tokens 4000
  provider_options service_tier: "priority"

  def mend(problems, fields)
    @whole ||= chat.schema
    with_schema fields ? @whole.merge(schema: @whole[:schema].merge(properties: @whole[:schema][:properties].slice(*fields.map(&:to_sym)), required: fields)) : @whole
    ask(RubyLLM.render_prompt("plotter/mend", problems:, fields:)).parsed
  end

  schema -> {
    genre = game_session.genre
    length = game_session.length
    edges = length.edges.size
    reversals = length.reversals.size
    legs = reversals + 1
    stops = game_session.bond.home? ? legs : legs + 1
    acts = length.pressures.map(&:size)
    cast = length.cast
    chosen = game_session.bond.chosen?

    Schematist::Schema.create do
      string :title, description: "A name for the adventure, a few words, giving away nothing hidden."
      array :places, min_items: genre.route? ? stops : 3, max_items: genre.route? ? stops : 5, description: genre.places do
        object do
          string :name
          string :feature, description: "What is happening there, or can happen, that a scene can use."
        end
      end
      string :opening, description: genre.opening
      string :stakes, description: "What is lost, and by when, if no one stops it. It is what a defeat looks like."
      array :cast, min_items: genre.mystery? ? 4 : cast.min, max_items: genre.mystery? ? 5 : cast.max,
        description: "The few people the story needs, who want things from one another, the person at the heart of it among them." do
        object do
          string :name
          string :role, description: "Who they are to the place or to the heroes, in a few words: the ferryman, the steward's daughter."
          string :wants
          string :fears
          string :manner, description: "How they come across in a scene: the way they talk and one thing they do, in a few words."
        end
      end
      object :tie, description: "How the story touches the opening hero's bond." do
        string :who, description: "The person in the cast it runs through, exactly as in the cast; not the person at the heart of it. They stand with the heroes from the start. If the bond is someone the hero seeks or flees, it runs through someone who leads to them, never that person."
        string :known, description: "How the opening hero and this person know each other, in one or two plain sentences the hero could be told: whom or what the bond is about, by name or kin, where and when it happened, and what passed between the two. A stranger to the place can know them from the road or from before."
        string :asks, description: "What it asks of the hero: something they can promise or begin early, and only pay at the showdown."
      end
      string :heart, description: "The name of the person at the heart of it, exactly as in the cast."
      genre.secrets.each { |field, description| string field, description: }
      if genre.mystery?
        array :doubts, description: "For each other person in the cast: one thing they do in the open that the surface makes look guilty and the truth explains innocently; say only what is seen. It is no second secret." do
          object do
            string :who, description: "Their name, exactly as in the cast."
            string :seen
          end
        end
      end
      array :clock, of: :string, min_items: 3, max_items: 3,
        description: "What the trouble does next if no one stops it, in order and as people there see it, each worse than the last and none that one move going right would have stopped; the last leaves the stakes one step from lost."
      array :reversals, min_items: reversals, max_items: reversals,
        description: "What turns the story midway, in order; the first carries what the story turns on. Each changes what the heroes thought they faced, through someone's want or fear: someone or something they counted on is lost, something comes out, a foe turns out to need them, or what they came for turns out to be the wrong thing." do
        object do
          optional :who, description: "The person in the cast whose side it changes, exactly as in the cast, never the person at the heart of it; null if it changes no one's side." do
            string
          end
          optional :turn, description: "Where it leaves them: lost to the heroes, turned against them, or come over to them. Null when no one's side changes." do
            string enum: %w[lost against with]
          end
          string :what
        end
      end
      array :pressures, min_items: acts.sum, max_items: acts.sum,
        description: "What people in the cast do between the plot's turns, one for each scene that may need it, in order: #{acts.join(" before the next turn, then ")} after the last. Those after a turn know of it and answer it. They take turns, so the whole cast stays in the story; the person the bond runs through keeps to what it asks; no one lost in a turn acts after it. None gives away a secret or an edge." do
        object do
          string :who, description: "Their name, exactly as in the cast."
          string :does, description: "If they do not stand with the heroes by then: what they do now that gets in the heroes' way or presses them for something, and the want or fear it comes from."
          string :needs, description: "If they stand with the heroes by then: what they now need from them, or what standing with them costs them, and the want or fear it comes from."
        end
      end
      array :edges, of: :string, min_items: edges, max_items: edges,
        description: "What the heroes can win to face the showdown, in the order they are won. #{genre.edge}#{" Each also shows the gift's rule; the last, how it ends the old thing." if chosen}"
      string :showdown, description: "The crisis the last roll resolves, not its result: the moment the stakes are about to be lost, which a hero can still stop by acting, with the person at the heart of it in it. Every edge won makes it easier; having none never makes it impossible."
      string :price, description: genre.price
    end
  }
end
