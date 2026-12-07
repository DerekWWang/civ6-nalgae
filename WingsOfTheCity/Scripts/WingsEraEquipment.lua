-- Gameplay context. The native base-strength modifier affects both attack and defense.
local equippedTypes = {}
for tag in GameInfo.TypeTags() do
    if tag.Tag == "CLASS_WINGS_ERA_EQUIPMENT" and tag.Type:sub(1,5) == "UNIT_" then
        local unit = GameInfo.Units[tag.Type]
        if unit then equippedTypes[unit.Index] = unit.UnitType end
    end
end

local function worldTier()
    local start = GameInfo.Eras[GameConfiguration.GetStartEra()]
    local eras = Game.GetEras()
    return math.max(0, start and start.Index or 0, eras and eras:GetCurrentEra() or 0)
end

local function setCount(abilities, key, desired)
    local actual = abilities:GetAbilityCount(key)
    if actual >= 0 and actual ~= desired then
        abilities:ChangeAbilityCount(key, desired - actual)
        return true
    end
end

local function fit(unit, world)
    local kind = equippedTypes[unit:GetType()]
    if not kind then return end
    local owner = unit:GetOwner()
    if kind:find("^UNIT_WINGS_RABBIT") then
        owner = unit:GetProperty("WingsRecordOwner") or owner
    end
    local player = Players[owner]
    if not player then return end
    local tier = math.min(8, math.max(world, player:GetEra()))
    local abilities = unit:GetAbility()
    local changed = false
    for i = 1, 8 do
        if setCount(abilities, "ABILITY_WINGS_ERA_" .. i, i == tier and 1 or 0) then changed = true end
    end
    -- These binary preview bonuses can still be present on veterans in older saves.
    if kind == "UNIT_WINGS_GENETIC_SOLDIER" or kind:find("^UNIT_WINGS_HEISHOU_") then
        for _, bit in ipairs({1, 2, 4, 8}) do
            setCount(abilities, "ABILITY_WINGS_GH_ERA_" .. bit, 0)
        end
    end
    if changed and unit:GetProperty("WingsTrained") then WingsRefreshTrainingStrength(unit) end
end

-- Restore calls this after a lease or clone sets its original owner.
function WingsFitEraEquipment(unit)
    fit(unit, worldTier())
end

local function fitPlayer(pid, world)
    local p = Players[pid]
    if not p then return end
    for _, unit in p:GetUnits():Members() do fit(unit, world) end
end

local function fitAll()
    local world = worldTier()
    for _, pid in ipairs(PlayerManager.GetAliveIDs()) do fitPlayer(pid, world) end
end

Events.UnitAddedToMap.Add(function(pid, uid)
    local unit = UnitManager.GetUnit(pid, uid)
    if unit and equippedTypes[unit:GetType()] then WingsFitEraEquipment(unit) end
end)
Events.LoadGameViewStateDone.Add(fitAll)
Events.GameEraChanged.Add(fitAll)
Events.PlayerEraChanged.Add(fitAll)
local function refreshOwner(pid) fitPlayer(pid, worldTier()) end
Events.ResearchCompleted.Add(refreshOwner)
GameEvents.PlayerTurnStartComplete.Add(refreshOwner)
