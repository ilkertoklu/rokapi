module Roll::Rules
  DIE = 20
  SHOWDOWN_TARGET = 19
  AID = 2
  NEAR_MISS = 2
  SETBACK_ROLLS = 2
  HEAVY = -5

  GRADES = {
    "critical" => { heal: 8 },
    "success" => { heal: 6 },
    "failure" => { harm: 0.15, setback: -1 },
    "heavy" => { harm: 0.25, setback: -2, clock: 1 },
    "catastrophe" => { harm: 0.4, setback: -2, clock: 1 }
  }.freeze

  State = Data.define(:tone, :length, :clock_step, :planned_clock, :before_low_point, :breather)

  extend self

  def grade(d20:, total:, target:)
    case
    when d20 == DIE then "critical"
    when d20 == 1 then "catastrophe"
    when total >= target then "success"
    when total - target <= HEAVY then "heavy"
    else "failure"
    end
  end

  def success?(grade) = %w[critical success].include?(grade)

  def harm(max_hp:, grade:, tone:, length:)
    [ (max_hp * GRADES.fetch(grade).fetch(:harm) * tone.harm * length.harm).round, max_hp / 2 ].min
  end

  def effects(move:, sheet:, d20:, total:, state:)
    grade = grade(d20:, total:, target: move.target)

    if success?(grade)
      rewarded(move, grade)
    else
      near_miss(move, grade, total) + risked(move, grade, sheet, state) + clocked(grade, state)
    end
  end

  private
    def rewarded(move, grade)
      case move.reward_kind
      when "aid" then [ { "kind" => "gain_item", "name" => move.reward_name, "item" => "aid", "amount" => AID } ]
      when "heal" then [ { "kind" => "gain_item", "name" => move.reward_name, "item" => "heal", "amount" => GRADES.fetch(grade).fetch(:heal) } ]
      when "edge" then [ { "kind" => "edge" } ]
      when "standing" then [ { "kind" => "standing", "name" => move.reward_name, "side" => "with" } ]
      else []
      end
    end

    def near_miss(move, grade, total)
      move.reward_kind == "edge" && grade != "catastrophe" && total >= move.target - NEAR_MISS ? [ { "kind" => "edge", "near" => true } ] : []
    end

    def risked(move, grade, sheet, state)
      case move.risk_kind
      when "setback" then [ { "kind" => "setback", "name" => move.risk_name, "amount" => GRADES.fetch(grade).fetch(:setback) } ]
      when "lose_item"
        sheet.carries?(move.risk_name) ? [ { "kind" => "lose_item", "name" => move.risk_name } ] : harmed(sheet, grade, state)
      when "standing" then [ { "kind" => "standing", "name" => move.risk_name, "side" => state.breather ? "neutral" : "against" } ]
      else harmed(sheet, grade, state)
      end
    end

    def harmed(sheet, grade, state)
      [ { "kind" => "harm", "amount" => harm(max_hp: sheet.max_hp, grade:, tone: state.tone, length: state.length) } ]
    end

    def clocked(grade, state)
      step = state.clock_step + GRADES.fetch(grade).fetch(:clock, 0)
      ceiling = [ state.planned_clock + 1, state.before_low_point ? 2 : 3 ].min

      step > state.clock_step && step <= ceiling ? [ { "kind" => "clock", "step" => step } ] : []
    end
end
