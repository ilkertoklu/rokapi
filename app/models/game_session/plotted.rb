module GameSession::Plotted
  extend ActiveSupport::Concern

  class Unsolvable < StandardError; end

  MENDS = 2

  PLOT_STEPS = { "places" => :places, "opening" => :opening, "cast" => :cast, "tie" => :ties, "clock" => :clock,
    "reversals" => :reversals, "pressures" => :pressures, "edges" => :showdown }.freeze

  included do
    store_accessor :plot, :title, prefix: :plot
    store_accessor :plot, :places, :opening, :stakes, :cast, :tie, :heart, :clock, :reversals, :pressures, :edges, :showdown, :price,
      :surface, :truth, :cover, :doubts

    validate :plot_holds_together, on: :plot

    after_create_commit :plot_later
  end

  def plot_story
    return if plot?

    RubyLLM.with_usage_owner(self) do
      plotter = Plotter.new(game_session: self)
      draft = +""
      report :designing
      self.plot = plotter.ask("Write the plot.") { |chunk| report_draft draft << chunk.content.to_s }.parsed
      report :reviewing
      flaw = plot_flaw
      MENDS.times do
        break unless flaw

        report :mending
        self.plot = plot.merge(plotter.mend(*flaw))
        report :reviewing
        flaw = plot_flaw
      end
      validate! :plot
      raise Unsolvable if flaw

      self.standings = { tie["who"] => "with" }
      save! context: :plot
    end
  end

  def cast_names = cast.to_a.pluck("name")
  def tie_who = tie.to_h["who"]
  def opening_hero = players.in_join_order.first
  def opening_hero_present? = !opening_hero.departed?

  def earlier_gists
    earlier_plots.filter_map { it.genre.mystery? ? it.truth : it.stakes }
  end

  def names_to_avoid
    (players.map { it.character&.name || it.name } + earlier_plots.flat_map(&:cast_names)).compact.uniq
  end

  def doubt_of(name)
    doubts.to_a.find { it["who"] == name }&.dig("seen")
  end

  private
    def plot_later = GameSession::PlotJob.perform_later(self)

    def tidy_cast
      blanks = cast.to_a.select { |person| person.except("name").values.all?(&:blank?) }.pluck("name")
      self.cast = cast.to_a.reject { blanks.include?(it["name"]) }
      self.doubts = doubts.to_a.reject { blanks.include?(it["who"]) } if doubts

      names = cast_names
      align = ->(name) { names.include?(name) || name.blank? ? name : names.select { it.include?(name) || name.include?(it) }.then { it.one? ? it.first : name } }

      self.heart = align.(heart)
      [ tie, *pressures, *reversals, *doubts ].each { it["who"] = align.(it["who"]) if it.is_a?(Hash) && it.key?("who") }
    end

    def report_draft(draft)
      written = PLOT_STEPS.filter_map { |key, step| [ draft.rindex(%("#{key}":)), step ] if draft.include?(%("#{key}":)) }
      report written.max_by(&:first).last if written.any?
    end

    def report(step)
      return if step == @reported

      @reported = step
      Scene.uncached { current_scene }&.report step
    end

    def earlier_plots
      creator ? creator.created_game_sessions.excluding(self).where.not(plot: nil).latest.to_a : []
    end

    def plot_flaw
      tidy_cast

      if invalid?(:plot)
        flaws = errors[:plot]
        fields = flaws.map { mended_alone(it) }
        [ flaws.map { flaw_text(it) }, (fields.flatten.uniq if fields.all?) ]
      elsif genre.mystery?
        mystery_flaw
      end
    end

    def mystery_flaw
      seen = { surface:, doubts:, turns: reversals.pluck("what"), cast: cast.map { it.slice("name", "role", "manner") } }

      if (named = judged_heart(seen.merge(edges:))) != heart
        [ [ "With every edge in hand, a reader still settles on #{named || "no one"}, not #{heart}: together the edges must leave only #{heart}, without naming them." ], %w[edges] ]
      elsif judged_heart(seen) == heart
        [ [ "Without a single edge, a reader already settles on #{heart} from the surface, the cover and the doubts: they must point away from #{heart}, so that only the edges give it away." ], %w[surface cover doubts] ]
      end
    end

    def judged_heart(seen)
      answer = Plotter::Solution.judge(seen, names: suspects).heart
      answer.choice if answer.probabilities[answer.choice].to_f >= 0.5
    end

    def flaw_text(flaw)
      case flaw
      when "fields missing" then "The title, opening, stakes, heart, showdown and price each need a value."
      when "secrets missing" then "The surface, truth and cover each need a value."
      when "wrong sizes" then "There must be exactly #{length.reversals.size} reversals, #{length.edges.size} edges, #{length.pressure_scenes.size} pressures and 3 clock steps."
      when "names repeat" then "Everyone in the cast needs a name of their own."
      when "cast size" then "The cast has #{cast_names.size} people with a part in the story and needs #{cast_range.min} to #{cast_range.max}.#{" Add whom it lacks, each with a full entry#{" and a doubt" if genre.mystery?}, and keep everyone already in it exactly as they are." if short_cast?}"
      when "the lost press on" then "No one lost in a reversal acts in a pressure after it."
      when "a hero's name in the cast" then "No one in the cast may share a hero's name: #{hero_names.to_sentence}."
      when "unknown names" then "The heart, the tie, the pressures and the reversals name only people in the cast, exactly as written there."
      when "the heart is tied or turned" then "The person at the heart of it is neither the one the bond runs through nor anyone a reversal turns."
      when "a turn without a side" then "A reversal that changes someone's side names both who and where it leaves them; one that changes no side names neither."
      when "the road's places" then "The road needs exactly #{road_stops} places."
      when "doubts" then "Everyone in the cast but the person at the heart of it needs a doubt; give one to each of #{(cast_names - [ heart ]).to_sentence}, under exactly that name."
      end
    end

    def mended_alone(flaw)
      case flaw
      when "secrets missing" then %w[surface truth cover]
      when "the road's places" then %w[places]
      when "doubts" then %w[doubts]
      when "cast size" then [ "cast", ("doubts" if genre.mystery?) ].compact if short_cast?
      end
    end

    def short_cast? = cast_names.size < cast_range.min
    def cast_range = genre.mystery? ? 4..5 : length.cast
    def hero_names = players.map { it.character&.name || it.name }
    def road_stops = bond.home? ? length.legs : length.legs + 1

    def lost_pressing?
      reversals.to_a.each_with_index.any? do |reversal, index|
        reversal["turn"] == "lost" && length.pressures.drop(index + 1).flatten.any? { pressures.to_a[length.pressure_scenes.index(it)].to_h["who"] == reversal["who"] }
      end
    end

    def suspects = cast_names - [ tie_who, *reversals.pluck("who") ]

    def plot_holds_together
      names = cast_names
      heroes = hero_names
      reversal_whos = reversals.to_a.filter_map { it["who"] }

      errors.add :plot, "fields missing" if [ plot_title, opening, stakes, heart, showdown, price ].any?(&:blank?)
      errors.add :plot, "secrets missing" if genre.mystery? && [ surface, truth, cover ].any?(&:blank?)
      errors.add :plot, "wrong sizes" unless reversals.to_a.size == length.reversals.size && edges.to_a.size == length.edges.size &&
        pressures.to_a.size == length.pressure_scenes.size && clock.to_a.size == 3
      errors.add :plot, "names repeat" unless names.uniq.size == names.size
      errors.add :plot, "cast size" unless cast_range.cover?(names.size)
      errors.add :plot, "the lost press on" if lost_pressing?
      errors.add :plot, "a hero's name in the cast" if names.intersect?(heroes)
      errors.add :plot, "unknown names" unless ([ heart, tie_who ] + pressures.to_a.pluck("who") + reversal_whos).all? { names.include?(it) }
      errors.add :plot, "the heart is tied or turned" if heart == tie_who || reversal_whos.include?(heart)
      errors.add :plot, "a turn without a side" if reversals.to_a.any? { it["who"].present? != it["turn"].present? }
      errors.add :plot, "the road's places" if genre.route? && places.to_a.size != road_stops
      errors.add :plot, "doubts" if genre.mystery? && (names - [ heart ]).any? { doubt_of(it).blank? }
    end
end
