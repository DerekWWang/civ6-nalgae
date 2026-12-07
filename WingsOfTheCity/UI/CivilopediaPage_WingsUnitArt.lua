-- The native unit page asks for the tactical symbol even in its 256px portrait slot.
-- Keep that symbol on the map and use the unit portrait in this Civilopedia context.
local addStandardPortrait = AddPortrait

function AddPortrait(icon, color)
  if type(icon) == "string" and icon:match("^ICON_UNIT_WINGS_") and not icon:match("_PORTRAIT$") then
    local portrait = icon .. "_PORTRAIT"
    local _, _, texture = IconManager:FindIconAtlas(portrait, 256)
    if texture then
      icon = portrait
    end
  end
  return addStandardPortrait(icon, color)
end
