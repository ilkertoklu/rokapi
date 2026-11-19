module GameSession::Plotted
  extend ActiveSupport::Concern

  class Unsolvable < StandardError; end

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
      draft = +""
      report :designing
      self.plot = Plotter.new(game_session: self).ask("Write the plot.") { |chunk| report_draft draft << chunk.content.to_s }.parsed
      report :reviewing
      align_names
      validate! :plot
      raise Unsolvable if genre.mystery? && !solvable?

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

    def align_names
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

    def solvable?
      seen = { surface:, doubts:, turns: reversals.pluck("what"), cast: cast.map { it.slice("name", "role", "manner") } }
      heart_found?(seen.merge(edges:)) && !heart_found?(seen)
    end

    def heart_found?(seen)
      answer = Plotter::Solution.judge(seen, names: suspects).heart
      answer.choice == heart && answer.probabilities[heart].to_f >= 0.5
    end

    def lost_pressing?
      reversals.to_a.each_with_index.any? do |reversal, index|
        reversal["turn"] == "lost" && length.pressures.drop(index + 1).flatten.any? { pressures.to_a[length.pressure_scenes.index(it)].to_h["who"] == reversal["who"] }
      end
    end

    def suspects = cast_names - [ tie_who, *reversals.pluck("who") ]

    def plot_holds_together
      names = cast_names
      heroes = players.map { it.character&.name || it.name }
      reversal_whos = reversals.to_a.filter_map { it["who"] }

      errors.add :plot, "fields missing" if [ plot_title, opening, stakes, heart, showdown, price ].any?(&:blank?)
      errors.add :plot, "secrets missing" if genre.mystery? && [ surface, truth, cover ].any?(&:blank?)
      errors.add :plot, "wrong sizes" unless reversals.to_a.size == length.reversals.size && edges.to_a.size == length.edges.size &&
        pressures.to_a.size == length.pressure_scenes.size && clock.to_a.size == 3
      errors.add :plot, "names repeat" unless names.uniq.size == names.size
      errors.add :plot, "cast size" unless (genre.mystery? ? 4..5 : length.cast).cover?(names.size)
      errors.add :plot, "the lost press on" if lost_pressing?
      errors.add :plot, "a hero's name in the cast" if names.intersect?(heroes)
      errors.add :plot, "unknown names" unless ([ heart, tie_who ] + pressures.to_a.pluck("who") + reversal_whos).all? { names.include?(it) }
      errors.add :plot, "the heart is tied or turned" if heart == tie_who || reversal_whos.include?(heart)
      errors.add :plot, "a turn without a side" if reversals.to_a.any? { it["who"].present? != it["turn"].present? }
      errors.add :plot, "the road's places" if genre.route? && places.to_a.size != (bond.home? ? length.legs : length.legs + 1)
      errors.add :plot, "doubts" if genre.mystery? && (names - [ heart ]).any? { doubt_of(it).blank? }
    end
end
