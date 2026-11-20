json.(character, :race, :klass, :background, :summary, :hp, :max_hp, :stats)
json.name character.name

json.items character.items.carried do |item|
  json.(item, :id, :name, :kind, :hp_effect, :summary)
  json.usable item.usable?
end

json.setbacks character.setbacks do |setback|
  json.(setback, :name, :modifier, :turns_left, :summary)
end
