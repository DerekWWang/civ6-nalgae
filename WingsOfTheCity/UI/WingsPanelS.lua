-- Read-only GS UI queries, including for AI players in a synchronized game.
ExposedMembers.WingsSBuildCharges = function(pid,uid)
    local unit = UnitManager.GetUnit(pid,uid)
    return unit and unit:GetBuildCharges() or 0
end
ExposedMembers.WingsSWorkedTile = function(index)
    return Map.GetPlotByIndex(index):GetWorkerCount() > 0
end
ExposedMembers.WingsSGovernmentState = function(pid)
    local p = Players[pid]
    if not p then return end
    local c = p:GetCulture()
    local reserved, previous, economic = nil, nil, 0
    local brand = GameInfo.Policies.POLICY_WINGS_BRAND_OF_NOBI.Index
    for i=0,c:GetNumPolicySlots()-1 do
        local slot = c:GetSlotType(i)
        if not reserved and slot == GameInfo.GovernmentSlots.SLOT_WILDCARD.Index then reserved = i end
        local equipped = GameInfo.Policies[c:GetSlotPolicy(i)]
        if equipped and equipped.Index == brand then previous = i end
        if slot == GameInfo.GovernmentSlots.SLOT_ECONOMIC.Index then economic = economic+1 end
    end
    local pinned = reserved and GameInfo.Policies[c:GetSlotPolicy(reserved)]
    return c:GetCurrentGovernment(),reserved,previous,economic,pinned and pinned.Index or -1,c:IsInAnarchy()
end

-- Operations shows the same site and charge conditions as the synchronized order.
function WingsPanelS(add,pid,city,unit)
    if PlayerConfigurations[pid]:GetCivilizationTypeName() ~= "CIVILIZATION_WINGS_S" then return end
    local player = Players[pid]
    local worked = player:GetProperty("WingsSWorkedBonus") or 0
    local output = player:GetProperty("WingsSGardenOutput") or 0
    add(Locale.Lookup("LOC_WINGS_S_OUTPUT",worked,output))
    add(Locale.Lookup("LOC_WINGS_S_NOBI_ACTIVE"))
    if not unit or unit:GetType() ~= GameInfo.Units.UNIT_BUILDER.Index then return end
    local plot = Map.GetPlot(unit:GetX(),unit:GetY())
    if unit:GetBuildCharges() < 2 or unit:GetMovementMovesRemaining() <= 0 then
        add(Locale.Lookup("LOC_WINGS_S_PLANT_CHARGES"))
        return
    end
    local existing = GameInfo.Resources[plot:GetResourceType()]
    if plot:GetOwner() ~= pid or plot:IsWater() or plot:IsImpassable() or plot:IsNaturalWonder() or plot:GetDistrictType() >= 0
        or plot:GetWonderType() >= 0 or (existing and existing.ResourceClassType ~= "RESOURCECLASS_BONUS") then
        add(Locale.Lookup("LOC_WINGS_S_PLANT_TILE"))
        return
    end
    local improvement = plot:GetImprovementType()
    local options = {{crop="RICE",improvement=GameInfo.Improvements.IMPROVEMENT_FARM.Index},
                     {crop="CATTLE",improvement=GameInfo.Improvements.IMPROVEMENT_PASTURE.Index}}
    for _,choice in ipairs(options) do
        if (improvement < 0 or improvement == choice.improvement) and (not existing or existing.ResourceType ~= "RESOURCE_"..choice.crop) then
            add(Locale.Lookup("LOC_WINGS_S_PLANT_"..choice.crop),"sc.plant",
                {Unit=unit:GetID(),Plot=plot:GetIndex(),Crop=choice.crop})
        end
    end
end
-- With other vacancies, the government screen pins the Brand while the player
-- chooses their other cards. Only submit a complete arrangement from a later UI frame.
local checkBrand = true
local lastRequest, lastGovernment
local brandDelay = 0.5
local function markBrand()
    checkBrand = true
    brandDelay = 0.5
end
local function completeBrand()
    if not checkBrand then return end
    checkBrand = false
    local pid = Game.GetLocalPlayer()
    local cfg = pid >= 0 and PlayerConfigurations[pid]
    if not cfg or cfg:GetCivilizationTypeName() ~= "CIVILIZATION_WINGS_S" then return end
    local player = Players[pid]
    if not player or not player:IsTurnActive() then return end
    local c = player:GetCulture()
    local current,reserved,previous,_,policy = ExposedMembers.WingsSGovernmentState(pid)
    local gov = GameInfo.Governments[current]
    if gov and (gov.Tier == "Tier3" or gov.Tier == "Tier4") then
        if lastGovernment ~= current then
            lastGovernment = current
            WingsSubmit("sc.government",{})
        end
        return
    end
    lastGovernment = nil
    if not reserved or previous == reserved then lastRequest=nil; return end
    local card = GameInfo.Policies.POLICY_WINGS_BRAND_OF_NOBI
    if not c:IsPolicyUnlocked(card.Hash) and not c:IsPolicyUnlocked(card.Index) then return end
    if previous or c:GetNumPolicySlotsOpen() > (policy < 0 and 1 or 0) then return end
    local request = table.concat({Game.GetCurrentGameTurn(),current,reserved,policy,c:GetNumPolicySlotsOpen()},",")
    if request == lastRequest then return end
    lastRequest = request
    local clear,add = {},{}
    for i=0,c:GetNumPolicySlots()-1 do
        clear[#clear+1] = i
        if i == reserved then add[i] = card.Hash
        else
            local currentCard = GameInfo.Policies[c:GetSlotPolicy(i)]
            if not currentCard then return end
            add[i] = currentCard.Hash
        end
    end
    c:RequestPolicyChanges(clear,add)
end
Events.LocalPlayerTurnBegin.Add(markBrand)
Events.LoadScreenClose.Add(markBrand)
Events.GovernmentChanged.Add(markBrand)
Events.GovernmentPolicyChanged.Add(markBrand)
Events.CivicsUnlocked.Add(markBrand)
function WingsTickBrand(delta)
    if not checkBrand then return end
    brandDelay = brandDelay - delta
    if brandDelay <= 0 then completeBrand() end
end
