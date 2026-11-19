class GameSession < ApplicationRecord
  class NotReady < StandardError; end

  belongs_to :creator, class_name: "User", default: -> { Current.user }

  attribute :tone, Catalog::Type.new(Tone), default: "balanced"
  attribute :length, Catalog::Type.new(Length), default: "medium"
  attribute :bond, Catalog::Type.new(Bond), default: "debt"
  attribute :locale, default: -> { I18n.locale }

  include Dealt, Joinable, Plotted, Progressing, Rematchable

  LATEST = 5

  has_many :scenes, dependent: :destroy
  has_many :choices, through: :scenes
  has_many :rolls, through: :choices
  has_many :players, dependent: :destroy
  has_one :conversation, class_name: "Narrator::Conversation", dependent: :destroy
  has_many :usages, as: :owner, class_name: "RubyLLM::ActiveRecord::Usage", dependent: :delete_all

  enum :outcome, %w[victory defeat].index_by(&:itself), prefix: true

  validates :tone, :length, :bond, presence: true
  validates :locale, inclusion: { in: I18n.available_locales.map(&:to_s) }

  scope :ongoing, -> { where(ended_at: nil) }
  scope :finished, -> { where.not(ended_at: nil) }
  scope :recently_finished_first, -> { finished.order(ended_at: :desc) }
  scope :unstarted, -> { where(started_at: nil) }
  scope :latest, -> { order(created_at: :desc).limit(LATEST) }

  after_create -> { players.create!(user: creator) }

  def player_for(user)
    players.find_by(user: user)
  end

  def host
    player_for(creator) || players.in_join_order.first
  end

  def party
    players.in_join_order.includes(:user, :character)
  end

  def heroes
    party.select(&:ready?)
  end

  def everyone_ready?
    players.where.missing(:character).none?
  end

  def started?
    started_at.present?
  end

  def start
    with_lock do
      raise NotReady unless everyone_ready?
      begin_play unless started?
    end
  end

  def start_when_ready
    begin_play if !multiplayer? && !started? && everyone_ready?
  end

  def dice_rolled
    @dice_rolled ||= rolls.count
  end

  def scene_budget = length.scenes
  def tone_label = tone.label
  def length_label = length.label
  def length_estimate = length.estimate

  def cost
    RubyLLM::Cost.aggregate(usages.map(&:cost))
  end

  def current_scene
    scenes.chronological.last
  end

  def stalled_narration
    current_scene if current_scene&.stalled?
  end

  def step_for(player)
    scene = current_scene
    roll = player.rolls.order(:id).last

    case
    when lobby? then "lobby"
    when !player.ready? then "character"
    when scene.nil? then "opening"
    when finished? then "finished"
    when roll&.unseen? then "outcome"
    when stalled_narration then "stalled"
    when scene.narrator_writing? then "writing"
    when !scene.turn_of?(player) then "watching"
    when scene.choosing? then "choosing"
    when scene.rolling? then "rolling"
    else "watching"
    end
  end

  def finished?
    ended_at.present?
  end

  def concluded?
    outcome.present?
  end

  def finish
    update! ended_at: Time.current
  end

  def duration
    ended_at - started_at
  end

  def resume_narration
    scene = current_scene
    scene.resume_narration if scene&.stalled? || scene&.narrating? || (concluded? && !finished?)
  end

  private
    def begin_play
      update! started_at: Time.current
      advance
    end
end
