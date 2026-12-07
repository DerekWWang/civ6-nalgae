-- Only the game context mutates stockpiles, units, policies and map resources.
local garden = GameInfo.Buildings.BUILDING_WINGS_SEOHUN_GARDEN.Index
local product = GameInfo.Resources.RESOURCE_WINGS_AGRO_PRODUCT.Index
local builder = GameInfo.Units.UNIT_BUILDER.Index
local blade = GameInfo.Units.UNIT_WINGS_CLOUDBLADE.Index
local armor = GameInfo.Units.UNIT_WINGS_DUJEONG_BRIGANDINE.Index
local brand = GameInfo.Policies.POLICY_WINGS_BRAND_OF_NOBI
local bits = {1,2,4,8,16,32,64,128}

local function isS(pid)
    local config = PlayerConfigurations[pid]
    return config and config:GetCivilizationTypeName() == "CIVILIZATION_WINGS_S"
end

local function hasBit(value, bit)
    return math.floor(value / bit) % 2 == 1
end

local function equip(unit, id, wanted)
    local abilities = unit:GetAbility()
    local count = abilities:GetAbilityCount(id)
    if count >= 0 and count ~= wanted then abilities:ChangeAbilityCount(id, wanted - count) end
end

local function fit(unit)
    if not unit or (unit:GetType() ~= blade and unit:GetType() ~= armor) then return end
    local world = Game.GetEras()
    local start = GameInfo.Eras[GameConfiguration.GetStartEra()]
    local era = math.min(8,math.max(0,start and start.Index or 0,Players[unit:GetOwner()]:GetEra(),world and world:GetCurrentEra() or 0))
    if unit:GetType() == blade then
        for n=0,8 do equip(unit,"ABILITY_WINGS_CLOUD_"..n,n == era and 1 or 0) end
    else
        equip(unit,"ABILITY_WINGS_BRIGANDINE_REFIT",era >= GameInfo.Eras.ERA_INFORMATION.Index and 1 or 0)
    end
end

local function fitAll()
    for _,pid in ipairs(PlayerManager.GetAliveIDs()) do
        for _,unit in Players[pid]:GetUnits():Members() do fit(unit) end
    end
end

local function syncTile(plot, bonus)
    -- City:GetOwnedPlots returns read-only plot handles. The map lookup
    -- returns the gameplay plot that owns the synchronized properties.
    plot = Map.GetPlotByIndex(plot:GetIndex())
    if not bonus and not plot:GetProperty("WingsSBonus") then return end
    for y in GameInfo.Yields() do
        local key = "WINGS_S_"..y.YieldType
        local old = plot:GetProperty(key) or 0
        -- The trait and the resource-class condition gate these plot modifiers.
        -- A newly reacquired bonus tile already has any surviving property bits.
        local extra = bonus and math.min(255,math.max(0,plot:GetYield(y.Index) - old)) or 0
        if old ~= extra then
            for _,bit in ipairs(bits) do
                if hasBit(old,bit) ~= hasBit(extra,bit) then
                    plot:SetProperty(key.."_"..bit,hasBit(extra,bit) and 1 or nil)
                end
            end
            plot:SetProperty(key,extra ~= 0 and extra or nil)
        end
    end
    plot:SetProperty("WingsSBonus",bonus and 1 or nil)
end

local function bonusTile(plot)
    local r = GameInfo.Resources[plot:GetResourceType()]
    return r and r.ResourceClassType == "RESOURCECLASS_BONUS"
end

local function workedBy(citizens,plot)
    if plot:IsCity() then return true end
    if citizens and citizens.IsPlotWorked then return citizens:IsPlotWorked(plot:GetX(),plot:GetY()) end
    if plot.GetWorkerCount then return plot:GetWorkerCount() > 0 end
    return ExposedMembers.WingsSWorkedTile and ExposedMembers.WingsSWorkedTile(plot:GetIndex())
end

local function fields(pid, harvest)
    if not isS(pid) then return end
    local p = Players[pid]
    local worked, gardens = 0, {}
    for _,city in p:GetCities():Members() do
        local b = city:GetBuildings()
        if b:HasBuilding(garden) and not b:IsPillaged(garden) then gardens[#gardens+1] = city end
        local citizens = city:GetCitizens()
        for _,plot in ipairs(city:GetOwnedPlots()) do
            local bonus = bonusTile(plot)
            syncTile(plot,bonus)
            if bonus and workedBy(citizens,plot) then worked = worked + 1 end
        end
    end
    local amount = #gardens > 0 and math.floor(worked / 3) or 0
    p:SetProperty("WingsSWorkedBonus",worked)
    p:SetProperty("WingsSGardenOutput",amount)
    local turn = Game.GetCurrentGameTurn()
    if harvest and p:GetProperty("WingsSGardenTurn") ~= turn then
        p:SetProperty("WingsSGardenTurn",turn)
        if amount > 0 then
            local resources = p:GetResources()
            local cap = resources.GetResourceStockpileCap and resources:GetResourceStockpileCap(product)
                or GameInfo.Resource_Consumption.RESOURCE_WINGS_AGRO_PRODUCT.StockpileCap
            local quantity = math.min(amount,math.max(0,cap - resources:GetResourceAmount(product)))
            if quantity > 0 then resources:ChangeResourceAmount(product,quantity) end
            for _,c in ipairs(gardens) do c:SetProperty("WingsGardenFirstHarvestOwner",pid) end
        end
    end
end

local function buildCharges(unit)
    if unit.GetBuildCharges then return unit:GetBuildCharges() end
    return ExposedMembers.WingsSBuildCharges and ExposedMembers.WingsSBuildCharges(unit:GetOwner(),unit:GetID()) or 0
end

local function canPlant(pid, unit, resource)
    if not unit or unit:GetType() ~= builder or unit:IsDead() or unit:IsDelayedDeath()
        or buildCharges(unit) < 2 or unit:GetMovesRemaining() <= 0 then return false end
    local plot = Map.GetPlot(unit:GetX(),unit:GetY())
    if not plot or plot:GetOwner() ~= pid or plot:IsWater() or plot:IsImpassable() or plot:IsNaturalWonder()
        or plot:GetDistrictType() >= 0 or plot:GetWonderType() >= 0 then return false end
    local existing = GameInfo.Resources[plot:GetResourceType()]
    if existing and (existing.Index == resource.Index or existing.ResourceClassType ~= "RESOURCECLASS_BONUS") then return false end
    local improvement = plot:GetImprovementType()
    local allowed = resource.ResourceType == "RESOURCE_RICE" and GameInfo.Improvements.IMPROVEMENT_FARM or GameInfo.Improvements.IMPROVEMENT_PASTURE
    return improvement < 0 or improvement == allowed.Index
end

local function plant(pid,unit,resource)
    if not canPlant(pid,unit,resource) then return end
    local plot = Map.GetPlot(unit:GetX(),unit:GetY())
    local last = buildCharges(unit) == 2
    local used = unit:GetProperty("WingsSPlantings") or 0
    ResourceBuilder.SetResourceType(plot,resource.Index,1)
    if plot:GetResourceType() ~= resource.Index then return end
    if last then
        Players[pid]:GetUnits():Destroy(unit)
    else
        -- Release smaller deductions first when carrying into the next binary
        -- place, so a surviving builder never transiently reaches zero charges.
        for _,bit in ipairs(bits) do
            if hasBit(used,bit) and not hasBit(used+1,bit) then equip(unit,"ABILITY_WINGS_PLANT_"..bit,0) end
        end
        for _,bit in ipairs(bits) do
            if not hasBit(used,bit) and hasBit(used+1,bit) then equip(unit,"ABILITY_WINGS_PLANT_"..bit,1) end
        end
        unit:SetProperty("WingsSPlantings",used+1)
        UnitManager.FinishMoves(unit)
    end
    fields(pid,false)
end

local government
function WingsActionS(pid,key,args)
    if not isS(pid) then return end
    if key == "sc.government" then government(pid); return end
    if key ~= "sc.plant" or type(args.Unit) ~= "number" then return end
    local resource
    if args.Crop == "RICE" then resource = GameInfo.Resources.RESOURCE_RICE
    elseif args.Crop == "CATTLE" then resource = GameInfo.Resources.RESOURCE_CATTLE else return end
    local unit = Players[pid]:GetUnits():FindID(args.Unit)
    if unit and Map.GetPlot(unit:GetX(),unit:GetY()):GetIndex() == args.Plot then plant(pid,unit,resource) end
end

-- Gameplay exposes government setters but GS publishes the live government
-- ID and slot count to UI. Read the same snapshot for humans and AI.
local function governmentState(pid)
    if ExposedMembers.WingsSGovernmentState then return ExposedMembers.WingsSGovernmentState(pid) end
end

local charters, aiSeats = {},{}
local grantSeat = GameInfo.Buildings.BUILDING_WINGS_S_NOBI_SEAT.Index
local naturalWildcard = {}
for row in GameInfo.Government_SlotCounts() do
    if row.GovernmentSlotType == "SLOT_WILDCARD" and row.NumSlots > 0 then naturalWildcard[row.GovernmentType] = true end
end
for row in GameInfo.Governments() do
    local seat = GameInfo.Buildings["BUILDING_WINGS_S_AI_"..row.GovernmentType]
    if seat then aiSeats[#aiSeats+1] = {building=seat.Index,government=row.GovernmentType} end
    if row.Tier == "Tier3" and row.PrereqCivic then
        charters[#charters+1] = {building=GameInfo.Buildings["BUILDING_WINGS_S_"..row.GovernmentType].Index,
            civic=GameInfo.Civics[row.PrereqCivic].Index}
    end
end
local function setMarker(city,buildings,id,wanted)
    if wanted and not buildings:HasBuilding(id) then
        city:GetBuildQueue():CreateBuilding(id)
        return true
    elseif not wanted and buildings:HasBuilding(id) then
        buildings:RemoveBuilding(id)
        return true
    end
    return false
end

local function syncCharters(pid, gov)
    local p = Players[pid]
    if not p then return end
    local capital = p:GetCities():GetCapitalCity()
    local changed = false
    for _,city in p:GetCities():Members() do
        local buildings = city:GetBuildings()
        local isCapital = capital and city:GetID() == capital:GetID()
        for _,row in ipairs(aiSeats) do
            local wanted = isCapital and not p:IsHuman() and gov == row.government
            changed = setMarker(city,buildings,row.building,wanted) or changed
        end
        local needsSeat = isCapital and gov and not naturalWildcard[gov]
        changed = setMarker(city,buildings,grantSeat,needsSeat) or changed
        for _,row in ipairs(charters) do
            local wanted = isCapital and gov == "GOVERNMENT_MONARCHY" and p:GetCulture():HasCivic(row.civic)
            changed = setMarker(city,buildings,row.building,wanted) or changed
        end
    end
    return changed
end

local function clearBrand(culture,count)
    if not culture:IsPolicyActive(brand.Index) then return end
    for i=0,count-1 do
        local equipped = GameInfo.Policies[culture:GetSlotPolicy(i)]
        if equipped and equipped.Index == brand.Index then culture:ClearPolicySlot(i) end
    end
end

local changing = {}
government = function(pid)
    if not isS(pid) or changing[pid] then return end
    local p = Players[pid]
    local culture = p:GetCulture()
    if p:IsHuman() and not culture:IsPolicyUnlocked(brand.Index) then culture:UnlockPolicy(brand.Index) end
    local current, reserved, _, _, _, anarchy = governmentState(pid)
    local gov = current and GameInfo.Governments[current]
    if not gov then
        -- Re-adopting a past government can start native anarchy. The next
        -- active government must still be Monarchy after that interval.
        if current == -1 and p:GetProperty("WingsSMonarchyPending") and not anarchy then
            changing[pid] = true
            culture:SetCurrentGovernment(GameInfo.Governments.GOVERNMENT_MONARCHY.Index)
            changing[pid] = nil
        end
        return
    end
    changing[pid] = true
    local changed = syncCharters(pid,gov.GovernmentType)
    if gov.Tier == "Tier3" or gov.Tier == "Tier4" then
        p:SetProperty("WingsSMonarchyPending",1)
        culture:UnlockGovernment(GameInfo.Governments.GOVERNMENT_MONARCHY.Index)
        culture:SetCurrentGovernment(GameInfo.Governments.GOVERNMENT_MONARCHY.Index)
        changing[pid] = nil
        return
    end
    if p:GetProperty("WingsSMonarchyPending") then p:SetProperty("WingsSMonarchyPending",nil) end
    -- Read policies from gameplay itself. UI can still show the previous
    -- selection in the event frame, especially when new economic slots arrive.
    local count = culture:GetNumPolicySlots()
    if not p:IsHuman() then
        -- If a human seat changes hands, the AI now pays via capacity.
        -- Release a carried-over card so it cannot cost the AI a second slot.
        clearBrand(culture,count)
        changing[pid]=nil
        return
    end
    if not changed and reserved and reserved < count then
        local pinned = GameInfo.Policies[culture:GetSlotPolicy(reserved)]
        if not pinned or pinned.Index ~= brand.Index then
            clearBrand(culture,count)
            if pinned then culture:ClearPolicySlot(reserved) end
        end
    end
    changing[pid] = nil
end

local function startTurn(pid)
    if not isS(pid) then return end
    local p = Players[pid]
    government(pid)
    if not p:IsHuman() then
        local builders = {}
        for _,u in p:GetUnits():Members() do if u:GetType() == builder then builders[#builders+1] = u:GetID() end end
        table.sort(builders)
        for _,id in ipairs(builders) do
            local u = p:GetUnits():FindID(id)
            if u and Map.GetPlot(u:GetX(),u:GetY()):GetResourceType() < 0 then
                local crop = (Game.GetCurrentGameTurn()+id)%2 == 0 and GameInfo.Resources.RESOURCE_RICE or GameInfo.Resources.RESOURCE_CATTLE
                plant(pid,u,crop)
            end
        end
    end
    for _,u in p:GetUnits():Members() do fit(u) end
    fields(pid,true)
end

Events.GovernmentChanged.Add(government)
Events.GovernmentPolicyChanged.Add(government)
Events.UnitAddedToMap.Add(function(pid,uid) fit(UnitManager.GetUnit(pid,uid)) end)
Events.GameEraChanged.Add(fitAll)
Events.PlayerEraChanged.Add(fitAll)
GameEvents.PlayerTurnStartComplete.Add(startTurn)
Events.LoadGameViewStateDone.Add(function()
    fitAll()
    for _,pid in ipairs(PlayerManager.GetAliveIDs()) do
        if isS(pid) then government(pid); fields(pid,false) end
    end
end)
local function refresh(pid) fields(pid,false) end
Events.ResearchCompleted.Add(refresh)
Events.CivicCompleted.Add(function(pid) government(pid); refresh(pid) end)
Events.CityTileOwnershipChanged.Add(refresh)
local function checkCapital(pid)
    if isS(pid) then government(pid) else syncCharters(pid,false) end
end
Events.CityInitialized.Add(checkCapital)
Events.CityTransfered.Add(checkCapital)
GameEvents.CityConquered.Add(function(capturer,previous)
    checkCapital(capturer)
    if isS(previous) then government(previous) end
end)
Events.CityWorkerChanged.Add(refresh)
Events.CityProductionCompleted.Add(refresh)
local function tileChanged(x,y)
    local plot = Map.GetPlot(x,y)
    if plot and isS(plot:GetOwner()) then syncTile(plot,bonusTile(plot)) end
end
Events.ImprovementAddedToMap.Add(tileChanged)
Events.ImprovementRemovedFromMap.Add(tileChanged)
