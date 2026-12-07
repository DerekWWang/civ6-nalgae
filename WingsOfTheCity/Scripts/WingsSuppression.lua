include("WingsContainmentRules")
local rules = WingsContainment

local function isLCorp(pid)
    local config = PlayerConfigurations[pid]
    return config and config:GetCivilizationTypeName() == "CIVILIZATION_WINGS_L"
end

function WingsActionAbnormality(pid,key,args)
    if key ~= "ab.subdue" or not isLCorp(pid) or type(args) ~= "table" then return false end
    local index = args.plot
    if type(index) ~= "number" or index % 1 ~= 0 or index < 0 or index >= Map.GetPlotCount()
        or type(args.unitID) ~= "number" or args.unitID < 0 or args.unitID % 1 ~= 0 then return false end
    local player, plot = Players[pid], Map.GetPlotByIndex(index)
    local rank, turn = rules.siteClass(plot), Game.GetCurrentGameTurn()
    if not rank or not PlayersVisibility[pid]:IsVisible(plot:GetX(),plot:GetY()) then return false end
    local unit = player:GetUnits():FindID(args.unitID)
    if not unit or unit:IsDead() or unit:IsDelayedDeath() or not rules.ready(unit,plot,rank,turn) then return false end
    local receiver = rules.receivingCity(player,plot)
    if not receiver then return false end

    local progress = rules.progress(plot,turn) + rules.teamStrength(unit)
    if progress >= rank then
        if not WingsRemoveAbnormality(plot) then return false end
        receiver:SetProperty("WingsContainedAbnormalities",rules.occupancy(receiver)+1)
        player:SetProperty("WingsLastContainment",{cityID=receiver:GetID(),rank=rank,turn=turn})
    else
        plot:SetProperty("WingsAbnormalityProgress",progress)
        plot:SetProperty("WingsAbnormalityLastOrder",turn)
    end
    unit:SetProperty("WingsLastSuppression",turn)
    unit:ChangeDamage(5*rank)
    UnitManager.FinishMoves(unit)
    return true
end

-- Exploring AI soldiers use the same orders and pay the same field costs as human teams.
local function aiAttempt(pid,unit)
    local turn = Game.GetCurrentGameTurn()
    if not unit or rules.teamStrength(unit) == 0 or unit:GetProperty("WingsLastSuppression") == turn then return end
    local function attempt(plot)
        return rules.siteClass(plot) and WingsActionAbnormality(pid,"ab.subdue",{unitID=unit:GetID(),plot=plot:GetIndex()})
    end
    if attempt(Map.GetPlot(unit:GetX(),unit:GetY())) then return end
    for direction=0,5 do
        if attempt(Map.GetAdjacentPlot(unit:GetX(),unit:GetY(),direction)) then return end
    end
end

GameEvents.OnUnitMoved.Add(function(pid,uid)
    if isLCorp(pid) and not Players[pid]:IsHuman() then aiAttempt(pid,Players[pid]:GetUnits():FindID(uid)) end
end)
GameEvents.PlayerTurnStartComplete.Add(function(pid)
    if isLCorp(pid) and not Players[pid]:IsHuman() then
        for _,unit in Players[pid]:GetUnits():Members() do aiAttempt(pid,unit) end
    end
end)
