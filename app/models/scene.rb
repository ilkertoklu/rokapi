class Scene < ApplicationRecord
  class OutOfTurn < StandardError; end

  include Cued, Narrated, Offering

  belongs_to :game_session, touch: true
  belongs_to :active_player, class_name: "Player"

  has_many :choices, -> { order(:id) }, dependent: :destroy
  has_one :chosen_choice, -> { chosen }, class_name: "Choice"
  has_one :roll, through: :chosen_choice

  enum :state, %w[narrating choosing rolling played].index_by(&:itself), default: "narrating"

  scope :chronological, -> { order(:position) }

  after_save_commit -> { broadcast_refresh_to game_session }

  delegate :length, to: :game_session

  def heading
    title.presence || game_session.title
  end

  def turn_of?(player)
    active_player == player
  end

  def companions
    game_session.party.select { !turn_of?(it) && it.standing? }
  end

  def others_in_turn_order
    party = game_session.party.to_a
    party.rotate(party.index(active_player) + 1).excluding(active_player)
  end

  def first? = position == 1
  def last? = position >= length.scenes
  def showdown? = last?
  def bond_scene? = position == length.bond
  def reversal? = length.reversals.include?(position)
  def breather? = length.breathers.include?(position)
  def low_point? = position == length.low_point
  def clock_scene? = length.clock.include?(position)
  def accusing? = showdown? && game_session.genre.mystery?

  def kind
    case
    when first? then "hook"
    when showdown? then "showdown"
    when low_point? then "low_point"
    when bond_scene? then "bond"
    when reversal? then "reversal"
    when breather? then "breather"
    when clock_scene? then "clock"
    else "complication"
    end
  end

  def pressure
    index = length.pressure_scenes.index(position)
    game_session.pressures.to_a[index] if index
  end

  def edge_in_reach
    game_session.edge_in_reach(position)
  end

  def winnable
    showdown? ? [] : game_session.winnable(position)
  end

  def concluding?
    game_session.concluded?
  end

  def opening?
    first? && narrating?
  end

  def narrator_writing?
    (narrating? || (concluding? && !game_session.finished?)) && !stalled?
  end

  def stalled?
    stalled_at.present?
  end

  def stall_narration
    update! stalled_at: Time.current
  end

  def resume_narration
    update! stalled_at: nil
    narrate_later
  end

  def roll_dice(by:)
    transaction do
      raise OutOfTurn unless rolling?

      chosen_choice.roll_dice(by: by)
    end
  end

  def accuse_wrongly
    played!
    game_session.conclude "defeat", self
  end

  def counter
    I18n.t("scene.counter", position: position, total: length.scenes)
  end

  def closing
    epilogue.presence || narration
  end
end
