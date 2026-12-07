-- Independent, unowned map improvements. All state and random draws belong to gameplay.
local definition = GameInfo.Improvements.IMPROVEMENT_WINGS_ABNORMALITY
if not definition then return end
local abnormality = definition.Index
local sitesKey = "WingsAbnormalitySites"
local classKey = "WingsAbnormalityClass"
local progressKey = "WingsAbnormalityProgress"
local usedKey = "WingsWildernessUsed"
local nextSpawnKey = "WingsAbnormalityNextSpawnTurn"
local noOwner = -1

local function markUsed(plot)
    if not plot:GetProperty(usedKey) then plot:SetProperty(usedKey, true) end
end

local function forget(plot)
    local index = plot:GetIndex()
    local sites = Game:GetProperty(sitesKey) or {}
    for i = #sites, 1, -1 do
        if sites[i] == index then
            table.remove(sites, i)
            Game:SetProperty(sitesKey, sites)
            break
        end
    end
    plot:SetProperty(classKey, nil)
    plot:SetProperty(progressKey, nil)
    plot:SetProperty("WingsAbnormalityLastOrder", nil)
    markUsed(plot)
end

local function removeSite(plot)
    if plot:GetImprovementType() ~= abnormality then
        forget(plot)
        return false
    end
    ImprovementBuilder.SetImprovementType(plot, -1, noOwner)
    if plot:GetImprovementType() == abnormality then return false end
    forget(plot)
    return true
end

-- Suppression calls this before paying rewards. Ownership changes retire sites without a reward.
function WingsRemoveAbnormality(plot)
    if not plot or not plot:GetProperty(classKey) then return false end
    local unowned = plot:GetOwner() == noOwner
    return removeSite(plot) and unowned
end

local function developed(plot)
    return plot:GetOwner() ~= noOwner or plot:IsRoute() or plot:IsCity()
        or plot:GetDistrictType() >= 0 or plot:GetWonderType() >= 0
end

local function onDevelopment(plot)
    if not plot then return end
    markUsed(plot)
    if plot:GetProperty(classKey) then removeSite(plot) end
end

local function recordDevelopment(x, y)
    onDevelopment(Map.GetPlot(x, y))
end

Events.ImprovementAddedToMap.Add(function(x, y, kind)
    if kind ~= abnormality then recordDevelopment(x, y) end
end)
Events.ImprovementRemovedFromMap.Add(function(x, y)
    local plot = Map.GetPlot(x, y)
    if plot and plot:GetProperty(classKey) and plot:GetImprovementType() ~= abnormality then forget(plot) end
end)
Events.RouteAddedToMap.Add(function(x, y)
    local plot = Map.GetPlot(x, y)
    if plot and plot:IsRoute() then onDevelopment(plot) end
end)
Events.DistrictAddedToMap.Add(function(_, _, _, x, y) recordDevelopment(x, y) end)
Events.CityTileOwnershipChanged.Add(function(pid, cid)
    local city = Players[pid] and Players[pid]:GetCities():FindID(cid)
    if city then
        for _, plot in pairs(city:GetOwnedPlots()) do onDevelopment(plot) end
    end
end)

local function awayFrom(index, others, distance)
    for _, other in ipairs(others) do
        if Map.GetPlotDistance(index, other) < distance then return false end
    end
    return true
end

local function settlementPlots(firstWave)
    local settlements, lStarts = {}, {}
    for _, player in ipairs(PlayerManager.GetAlive()) do
        for _, city in player:GetCities():Members() do
            table.insert(settlements, Map.GetPlot(city:GetX(), city:GetY()):GetIndex())
        end
    end
    if firstWave then
        for _, player in ipairs(PlayerManager.GetAliveMajors()) do
            local start = player:GetStartingPlot()
            if start then
                table.insert(settlements, start:GetIndex())
                if PlayerConfigurations[player:GetID()]:GetCivilizationTypeName() == "CIVILIZATION_WINGS_L" then
                    table.insert(lStarts, start)
                end
            end
        end
    end
    return settlements, lStarts
end

local function candidates(settlements, firstWave)
    local choices = {}
    for index = 0, Map.GetPlotCount() - 1 do
        local plot = Map.GetPlotByIndex(index)
        if developed(plot) or plot:GetImprovementType() >= 0 then
            -- On first use also remember pre-existing development, including scenario maps.
            if firstWave then markUsed(plot) end
        elseif not plot:GetProperty(usedKey) and not plot:IsWater() and not plot:IsImpassable()
            and not plot:IsNaturalWonder() and plot:GetResourceType() < 0
            and plot:GetUnitCount() == 0 and awayFrom(index, settlements, 4)
            and ImprovementBuilder.CanHaveImprovement(plot, abnormality, -1) then
            table.insert(choices, index)
        end
    end
    return choices
end

local function putSite(index, sites, class)
    local plot = Map.GetPlotByIndex(index)
    ImprovementBuilder.SetImprovementType(plot, abnormality, noOwner)
    if plot:GetImprovementType() ~= abnormality then return false end
    plot:SetProperty(progressKey, nil)
    plot:SetProperty("WingsAbnormalityLastOrder", nil)
    plot:SetProperty(classKey, class)
    markUsed(plot)
    table.insert(sites, index)
    Game:SetProperty(sitesKey, sites)
    return true
end

local function seedNearStart(start, choices, sites)
    local sameLand, acrossWater = {}, {}
    for _, index in ipairs(choices) do
        local distance = Map.GetPlotDistance(start:GetIndex(), index)
        if distance >= 5 and distance <= 10 and awayFrom(index, sites, 6) then
            local sameArea = start:GetAreaID() == Map.GetPlotByIndex(index):GetAreaID()
            table.insert(sameArea and sameLand or acrossWater, index)
        end
    end
    local nearby = #sameLand > 0 and sameLand or acrossWater
    if #nearby > 0 then
        local pick = 1 + Game.GetRandNum(#nearby, "Wings first expedition")
        putSite(nearby[pick], sites, 1)
    end
end

local function onTurn(turn)
    -- Reconcile physical sites even between waves, including changes made by other mods.
    local previous = Game:GetProperty(sitesKey) or {}
    for i = #previous, 1, -1 do
        local plot = Map.GetPlotByIndex(previous[i])
        if plot:GetImprovementType() ~= abnormality then
            forget(plot)
        elseif developed(plot) or plot:GetResourceType() >= 0 or plot:IsWater() or plot:IsImpassable() then
            removeSite(plot)
        end
    end
    local nextTurn = Game:GetProperty(nextSpawnKey)
    if nextTurn and turn < nextTurn then return end
    local speed = GameInfo.GameSpeeds[GameConfiguration.GetGameSpeedType()]
    local interval = math.max(1, math.floor(8 * (speed and speed.CostMultiplier or 100) / 100 + 0.5))
    Game:SetProperty(nextSpawnKey, turn + interval)

    local firstWave = nextTurn == nil
    local sites = Game:GetProperty(sitesKey) or {}
    local cap = math.max(2, math.floor(Map.GetPlotCount() / 800 + 0.5))
    if not firstWave and #sites >= cap then return end
    local settlements, lStarts = settlementPlots(firstWave)
    local choices = candidates(settlements, firstWave)
    if firstWave then
        Game:SetProperty(sitesKey, sites)
        for _, start in ipairs(lStarts) do seedNearStart(start, choices, sites) end
    end
    local target = firstWave and cap or math.min(cap, #sites + 1)
    while #choices > 0 and #sites < target do
        local pick = 1 + Game.GetRandNum(#choices, "Wings wilderness location")
        local index = choices[pick]
        choices[pick] = choices[#choices]
        choices[#choices] = nil
        if awayFrom(index, sites, 6) then
            putSite(index, sites, 1 + Game.GetRandNum(3, "Wings abnormality class"))
        end
    end
end

GameEvents.OnGameTurnStarted.Add(onTurn)
