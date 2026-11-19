module LlmStubbing
  PROSE = ([ "The rain hammers the roof tiles of the old mill as you step in from the road, and the door swings shut behind you." ] * 8).join(" ").freeze

  class ScriptedReplies < RubyLLM::Protocols::Responses
    cattr_accessor :replies, :requests

    private
      def sync_response(payload, _headers = {})
        scripted_reply(payload)
      end

      def stream_response(payload, _headers = {})
        scripted_reply(payload).tap { |reply| reply.content.to_s.each_line { yield RubyLLM::Chunk.new(role: :assistant, content: it, model_id: model.id) } }
      end

      def scripted_reply(payload)
        raise RubyLLM::ConfigurationError, "No replies scripted; wrap the call in stub_llm" unless replies

        requests << payload.deep_stringify_keys
        reply = replies[requests.size - 1] or raise RubyLLM::ServerError, "No reply scripted for call #{requests.size}"
        tokens = { input_tokens: 1000, output_tokens: 100 }

        if reply.is_a?(Hash)
          id = "call_#{SecureRandom.hex(6)}"
          RubyLLM::Message.new(role: :assistant, content: nil, model: model.id, **tokens,
            tool_calls: { id => RubyLLM::ToolCall.new(id:, name: reply.fetch(:tool), arguments: reply.fetch(:arguments).deep_stringify_keys) })
        else
          RubyLLM::Message.new(role: :assistant, content: reply, model: model.id, **tokens)
        end
      end
  end

  RubyLLM::Providers::OpenAI.protocol :scripted, ScriptedReplies
  RubyLLM::Providers::OpenAI.protocol :responses, ScriptedReplies

  def stub_llm(*replies)
    ScriptedReplies.replies = replies
    ScriptedReplies.requests = []
    yield
    ScriptedReplies.requests
  ensure
    ScriptedReplies.replies = nil
  end

  def offering(title: "The Mill", location: "Mill", choices:)
    { tool: "offer_choices", arguments: { title:, location:, choices: } }
  end

  def judging_heart(*answers)
    calls = []
    Plotter::Solution.define_singleton_method(:judge) do |seen, names:|
      calls << { seen:, names: }
      choice = answers[calls.size - 1]
      Struct.new(:heart).new(Struct.new(:choice, :probabilities).new(choice, { choice => 1.0 }))
    end
    yield
    calls
  ensure
    Plotter::Solution.singleton_class.remove_method(:judge)
  end
end
