class RenameStatusEffectsToSetbacks < ActiveRecord::Migration[8.1]
  def up
    rename_table :status_effects, :setbacks
    remove_check_constraint :setbacks, name: "status_effects_modifier_within_dice_range"
    add_check_constraint :setbacks, "modifier BETWEEN -2 AND -1", name: "setbacks_modifier_within_dice_range"
    rename_column :rolls, :status_modifier, :setback_modifier

    execute "UPDATE choices SET risk_kind = 'setback' WHERE risk_kind = 'bane'"
    execute %(UPDATE rolls SET effects = REPLACE(effects, '"kind":"bane"', '"kind":"setback"') WHERE effects LIKE '%"kind":"bane"%')
  end

  def down
    execute %(UPDATE rolls SET effects = REPLACE(effects, '"kind":"setback"', '"kind":"bane"') WHERE effects LIKE '%"kind":"setback"%')
    execute "UPDATE choices SET risk_kind = 'bane' WHERE risk_kind = 'setback'"

    rename_column :rolls, :setback_modifier, :status_modifier
    remove_check_constraint :setbacks, name: "setbacks_modifier_within_dice_range"
    add_check_constraint :setbacks, "modifier BETWEEN -2 AND 2", name: "status_effects_modifier_within_dice_range"
    rename_table :setbacks, :status_effects
  end
end
