module Scene::Narrated
  extend ActiveSupport::Concern

  def narrate_later = Scene::NarrateJob.perform_later(self)

  def narrate
    return if told?

    RubyLLM.with_usage_owner(game_session) do
      game_session.plot_story
      chat = narrator
      chat.ask_later cue if chat.messages.where(role: "user").count < cues_due
      converse chat

      telling = chat.messages.order(:id).last.content.to_s
      if chat.complete? && (concluding? || choices.any?) && telling.split.size >= Narrator::FEWEST_WORDS
        tell telling
      else
        chat.forget_reply
        raise Narrator::Untold
      end
    end
  end

  def told? = concluding? ? epilogue? : narration?
  def awaiting_choices? = !concluding? && choices.none?
  def cue = RubyLLM.render_prompt("narrator/#{concluding? ? "epilogue" : "scene"}", scene: self).squeeze("\n").strip

  def report(step)
    I18n.with_locale(game_session.locale) do
      broadcast_update_to game_session, target: [ self, :narration ], partial: "scenes/progress", locals: { step: }
    end
  end

  def stream(prose)
    return if prose.blank?

    broadcast_update_to game_session, target: [ self, :narration ], partial: "scenes/narration", locals: { scene: self, prose: }
  end

  private
    def cues_due = position + (concluding? ? 1 : 0)

    def tell(telling)
      if concluding?
        transaction do
          update! epilogue: telling, stalled_at: nil
          game_session.finish
        end
      else
        update! narration: telling, state: :choosing, stalled_at: nil
      end
    end

    def converse(chat)
      Narrator::STEPS.times do
        break if chat.complete?

        offering = awaiting_choices?
        prose = +""
        report :setting if offering
        chat.with_tool_options choice: offering ? :offer_choices : :none
        chat.step { |chunk| stream prose << chunk.content if chunk.content && !offering }
      end
    end

    def narrator
      if (conversation = game_session.conversation)
        Narrator.find(conversation.id, scene: self)
      else
        Narrator.create!(game_session:, scene: self)
      end
    end
end
