class Narrator::OfferChoices < RubyLLM::Tool
  description "Sets the scene's heading and the moves the player picks from. Call it once, before telling the scene."
  provider_options strict: true

  parameters do
    string :title, description: "The scene's title, a few words."
    string :location, description: "Where the scene is, a few words: one of the plot's places, by its name, while the story is there."
    array :choices, min_items: 2, max_items: 3, description: "Moves that lead different ways, each on a different ability. Each gives up what the others go after. A move offered before does not come back; an edge missed is sought another way." do
      object do
        string :label, description: "What the hero does and what they are after, as one short command, unless the scene's job says otherwise; it may name a hero who is with them to help."
        optional :stat, description: "Null in the showdown." do
          string enum: Character::Stat.keys
        end
        optional :difficulty, description: "How bold the move is; the bolder move goes after more. Null in the showdown." do
          string enum: Choice::TARGETS.keys
        end
        optional :risk, description: "What a failure costs. Null in the showdown." do
          object do
            string :kind, enum: Choice::RISKS
            string :name, description: "The item lost, by its exact name on the sheet; the setback suffered, named as a thing and not as a state (a twisted ankle, the guards' suspicion), in body, mind or how people here see the hero; or the person in the cast who turns against the heroes. Empty for health."
          end
        end
        optional :reward, description: "What a success wins beyond the move itself. Null in the showdown." do
          object do
            string :kind, enum: Choice::REWARDS
            string :name, description: "A small thing that helps once and is then used up, or a draught that heals, each as the sheet will show it; or the person in the cast who comes over to the heroes. Empty for none and edge."
          end
        end
      end
    end
  end

  def initialize(scene)
    @scene = scene
    super()
  end

  def name = "offer_choices"

  def execute(title:, location:, choices:)
    @scene.offer(title:, location:, choices:)
    { offered: @scene.choices.map(&:as_offered) }
  rescue ActiveRecord::RecordInvalid => error
    { error: error.record.errors.full_messages.to_sentence }
  end
end
