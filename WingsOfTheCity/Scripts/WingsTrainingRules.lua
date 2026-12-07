-- Shared by the selected-unit HUD, Wing Operations and the synchronized gameplay order.
function WingsHasUnitAbility(unit, name)
    local abilities = unit:GetAbility()
    if abilities.GetAbilityCount then return abilities:GetAbilityCount(name)>0 end
    -- The unit panel exposes active ability IDs rather than the gameplay counter.
    for _,id in ipairs(abilities:GetAbilities() or {}) do
        local row = GameInfo.UnitAbilities[id]
        if row and row.UnitAbilityType == name then return true end
    end
    return false
end

function WingsTrainingChoices(unit)
    local plot = Map.GetPlot(unit:GetX(),unit:GetY())
    local district = plot and plot:GetOwner() == unit:GetOwner() and GameInfo.Districts[plot:GetDistrictType()]
    if not district then return false,0,false end
    local inCamp = district.DistrictType == "DISTRICT_ENCAMPMENT"
    if not inCamp then
        for row in GameInfo.DistrictReplaces() do
            if row.CivUniqueDistrictType == district.DistrictType and row.ReplacesDistrictType == "DISTRICT_ENCAMPMENT" then
                inCamp = true
                break
            end
        end
    end
    if not inCamp then return false,0,false end
    local xp = unit:GetExperience()
    local needed = 0
    if xp and not (xp.CanPromote and xp:CanPromote()) then
        needed = math.max(0,xp:GetExperienceForNextLevel()-xp:GetExperiencePoints())
    end
    return not WingsHasUnitAbility(unit,"ABILITY_WINGS_TRAINING"),needed,true
end
