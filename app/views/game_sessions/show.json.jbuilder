json.(@game_session, :id, :title, :surprise, :locale, :scene_budget, :outcome)
json.tone @game_session.tone.key
json.length @game_session.length.key
json.bond @game_session.bond.key
json.started @game_session.started?

unless @game_session.surprise?
  json.card do
    json.place @game_session.card.place.text
    json.trouble @game_session.card.trouble.text
    json.figure @game_session.card.figure.text
  end
end

json.finished @game_session.finished?
json.step @game_session.step_for(@player)
json.your_turn @game_session.current_scene&.active_player == @player
json.multiplayer @game_session.multiplayer?
json.rematch_id @game_session.rematch&.id
json.(@game_session, :code)
json.max_players @game_session.length.party
json.lobby @game_session.lobby?
json.host @player.host?
json.everyone_ready @game_session.everyone_ready?

json.players @game_session.party do |member|
  json.name member.name
  json.host member.host?
  json.you member == @player
  json.ready member.ready?
  json.summary member.character&.summary
end
json.cost @game_session.cost.total&.to_f

if @character
  json.character { json.partial! "characters/character", character: @character }
else
  json.character nil
end

json.scenes @game_session.scenes.chronological, partial: "scenes/scene", as: :scene

json.party @game_session.party do |player|
  json.name player.name
  json.summary player.character&.summary
  json.you player == @player
  json.alive !player.fallen?
end
