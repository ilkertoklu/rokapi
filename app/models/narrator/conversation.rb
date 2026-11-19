class Narrator::Conversation < ApplicationRecord
  acts_as_chat message_class: "Narrator::Message", messages_foreign_key: :conversation_id

  belongs_to :game_session

  def forget_reply
    reply = messages.order(:id).last
    reply.destroy if reply&.role == "assistant" && !reply.tool_call?
  end
end
