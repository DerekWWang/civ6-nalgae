-- T and L use native stockpiles. Fractional time stays in a player property until settlement.
local time = GameInfo.Resources.RESOURCE_WINGS_PACKAGED_TIME.Index
local tech = GameInfo.Resources.RESOURCE_WINGS_COMMERCIAL_TIME.Index
local energy = GameInfo.Resources.RESOURCE_WINGS_ENKEPHALIN.Index
local clock = GameInfo.Buildings.BUILDING_WINGS_SYNCHRONIZATION_CLOCK.Index
local containment = GameInfo.Buildings.BUILDING_WINGS_CONTAINMENT.Index
local grid = GameInfo.Buildings.BUILDING_WINGS_GRID.Index
local electricity = GameInfo.Technologies.TECH_ELECTRICITY.Index
local fuelProducts = {"WHALE_OIL", "ENKEPHALIN"}
local workshop = {}
for _, product in ipairs(fuelProducts) do
    workshop[product] = {
        resource = GameInfo.Resources["RESOURCE_WINGS_" .. product].Index,
        building = GameInfo.Buildings["BUILDING_WINGS_WORKSHOP_" .. product].Index
    }
end
local function wing(pid, letter)
    return PlayerConfigurations[pid]:GetCivilizationTypeName() == "CIVILIZATION_WINGS_" .. letter
end
local function available(city, building)
    return city:GetBuildings():HasBuilding(building) and not city:GetBuildings():IsPillaged(building)
end
local function belongs(unit, family)
    return unit and string.find(GameInfo.Units[unit:GetType()].UnitType, "UNIT_WINGS_" .. family, 1, true) == 1
end
local function addTime(player, quarters)
    player:SetProperty("WingsTimeQuarters", (player:GetProperty("WingsTimeQuarters") or 0) + quarters)
end
local function consume(player, resource, quantity)
    local stock = player:GetResources()
    if stock:GetResourceAmount(resource) < quantity then return false end
    stock:ChangeResourceAmount(resource, -quantity)
    return true
end
-- Native creation can decline a grant. Commit the stock change only after
-- the building exists; its native yield or power modifier is then active.
local function buyBuilding(player, city, building, resource, quantity)
    local buildings = city:GetBuildings()
    if buildings:HasBuilding(building) or player:GetResources():GetResourceAmount(resource) < quantity then return false end
    city:GetBuildQueue():CreateBuilding(building)
    if not buildings:HasBuilding(building) then return false end
    if consume(player, resource, quantity) then return true end
    buildings:RemoveBuilding(building)
    return false
end
local function syncWorkshop(pid, city, turn)
    local product = city:GetProperty("WingsWorkshopFuel")
    local ends = city:GetProperty("WingsWorkshopFuelEnds")
    local owner = city:GetProperty("WingsWorkshopFuelOwner")
    local active = workshop[product] and owner == pid and type(ends) == "number" and turn < ends
    local buildings = city:GetBuildings()
    for _, key in ipairs(fuelProducts) do
        local id = workshop[key].building
        if active and product == key then
            if not buildings:HasBuilding(id) then city:GetBuildQueue():CreateBuilding(id) end
        elseif buildings:HasBuilding(id) then
            buildings:RemoveBuilding(id)
        end
    end
    if not active and (product or ends or owner) then
        city:SetProperty("WingsWorkshopFuel", nil)
        city:SetProperty("WingsWorkshopFuelEnds", nil)
        city:SetProperty("WingsWorkshopFuelOwner", nil)
    end
    return active
end
local function convert(player)
    local resources = player:GetResources()
    local cap = resources.GetResourceStockpileCap and resources:GetResourceStockpileCap(tech)
        or GameInfo.Resource_Consumption.RESOURCE_WINGS_COMMERCIAL_TIME.StockpileCap
    if cap and resources:GetResourceAmount(tech) >= cap then return end
    if consume(player, time, 1) then resources:ChangeResourceAmount(tech, 1) end
end
function WingsActionLT(pid, key, args)
    local p = Players[pid]
    local city = type(args.cityID) == "number" and p:GetCities():FindID(args.cityID)
    local u = args.unitID and p:GetUnits():FindID(args.unitID)
    local turn = Game.GetCurrentGameTurn()
    local commercial = wing(pid,"T") or Game:GetProperty("WingsTT4")
    if key == "lt.convert" and commercial then
        convert(p)
    elseif key == "lt.reset" and commercial and u then
        local info = GameInfo.Units[u:GetType()]
        if (info.Combat > 0 or info.RangedCombat > 0 or info.Bombard > 0) and consume(p, tech, 1) then
            UnitManager.RestoreMovement(u)
            UnitManager.RestoreUnitAttacks(u)
        end
    elseif key == "lt.repair" and commercial and type(args.plot) == "number" and args.plot >= 0 and args.plot < Map.GetPlotCount() then
        local plot = Map.GetPlotByIndex(args.plot)
        if plot:GetOwner() ~= pid then return end
        if plot:IsImprovementPillaged() and consume(p, tech, 1) then
            ImprovementBuilder.SetImprovementPillaged(plot, false)
        else
            local district = CityManager.GetDistrictAt(plot:GetX(),plot:GetY())
            if district and district:IsPillaged() and consume(p, tech, 1) then district:SetPillaged(false) end
        end
    elseif key == "lt.shorten" and city and Game:GetProperty("WingsTT2") then
        local item = city:GetBuildQueue():CurrentlyBuilding()
        if not item or not ExposedMembers.WingsQueueQuote then return end
        local itemHash, cost, progress = ExposedMembers.WingsQueueQuote(pid, city:GetID())
        local definition = GameInfo.Buildings[item] or GameInfo.Units[item] or GameInfo.Districts[item] or GameInfo.Projects[item]
        if not definition or definition.Hash ~= itemHash or cost <= progress then return end
        local counter = "WingsTT2_" .. itemHash
        local uses = city:GetProperty(counter) or 0
        if uses >= 5 or not consume(p,time,1) then return end
        city:SetProperty(counter, uses+1)
        city:GetBuildQueue():AddProgress(math.min(cost-progress,math.max(1,math.floor(cost/10))))
    elseif key == "lt.fuel" and city then
        local fuel = workshop[args.product]
        if fuel and not syncWorkshop(pid, city, turn) and buyBuilding(p, city, fuel.building, fuel.resource, 1) then
            city:SetProperty("WingsWorkshopFuel", args.product)
            city:SetProperty("WingsWorkshopFuelEnds", turn + 3)
            city:SetProperty("WingsWorkshopFuelOwner", pid)
        end
    elseif key == "lt.grid" and city and p:GetTechs():HasTech(electricity) then
        if buyBuilding(p, city, grid, energy, 4) then city:SetProperty("WingsGridExpiry",turn+5) end
    elseif key == "lt.charge" and belongs(u,"EGO_AGENT") and not u:GetProperty("WingsOvercharge") then
        if consume(p,energy,2) then
            u:GetAbility():ChangeAbilityCount("ABILITY_WINGS_OVERCHARGE",1)
            u:SetProperty("WingsOvercharge",turn+3)
        end
    end
end
local function better(city,score,best,bestScore)
    return not best or score>bestScore or (score==bestScore and city:GetID()<best:GetID())
end
local function gridNeed(city)
    local system=city.GetPower and city:GetPower()
    if system and system.GetRequiredPower and system.IsFullyPowered then
        return system:IsFullyPowered() and 0 or system:GetRequiredPower()
    end
    local needed=city:GetProperty("WingsProductUnpowered") or 0
    if city:GetProperty("WingsHasNests") and not WingsNest.powered(city) then needed=needed+1 end
    return needed
end
-- The market and the turn AI use the same production opportunities and reserves.
function WingsWorkshopAIPlan(p)
    local candidate,score
    local oilReserve,gridReserve,agentReserve=0,0,0
    local turn=Game.GetCurrentGameTurn()
    local powered=p:GetTechs():HasTech(electricity)
    for _,city in p:GetCities():Members() do
        if powered and (city:GetBuildings():HasBuilding(grid) or gridNeed(city)>0) then gridReserve=4 end
        local ends=city:GetProperty("WingsWorkshopFuelEnds")
        if type(ends)~="number" or ends<=turn then
            local item=city:GetBuildQueue():CurrentlyBuilding()
            local row=item and (GameInfo.Buildings[item] or GameInfo.Units[item] or GameInfo.Districts[item] or GameInfo.Projects[item])
            if row and better(city,row.Cost or 0,candidate,score) then candidate,score=city,row.Cost or 0 end
        end
    end
    for _,unit in p:GetUnits():Members() do
        if not unit:IsDead() and not unit:IsDelayedDeath() and belongs(unit,"EGO_AGENT") then agentReserve=2;break end
    end
    if wing(p:GetID(),"U") then
        local budget=p:GetProperty("WingsUBudget") or {}
        local deficit=math.max(0,(budget.upkeep or 0)-(budget.income or 0))
        oilReserve=math.max(3,(p:GetProperty("WingsUOilDebt") or 0)+3*deficit)
    end
    return candidate,oilReserve,gridReserve+agentReserve
end
local function useWorkshopFuel(p)
    local stock=p:GetResources()
    local oil=stock:GetResourceAmount(workshop.WHALE_OIL.resource)
    local cells=stock:GetResourceAmount(energy)
    if oil<1 and cells<1 then return end
    local city,oilReserve,energyReserve=WingsWorkshopAIPlan(p)
    if not city then return end
    local product
    if cells>energyReserve then product="ENKEPHALIN"
    elseif oil>oilReserve then product="WHALE_OIL" end
    if product then WingsActionLT(p:GetID(),"lt.fuel",{cityID=city:GetID(),product=product}) end
end
local function ensureCommercial(p)
    local stock=p:GetResources()
    if stock:GetResourceAmount(tech)==0 then WingsActionLT(p:GetID(),"lt.convert",{}) end
    return stock:GetResourceAmount(tech)>0
end
local function useCityProducts(p,tWing)
    local pid,stock=p:GetID(),p:GetResources()
    local packaged=stock:GetResourceAmount(time)
    local repair=(tWing or Game:GetProperty("WingsTT4")) and (stock:GetResourceAmount(tech)>0 or packaged>0)
    local shorten=Game:GetProperty("WingsTT2") and packaged>(tWing and 1 or 0)
    local power=stock:GetResourceAmount(energy)>=4 and p:GetTechs():HasTech(electricity)
    if not (repair or shorten or power) then return end
    local tile,priority,queue,queueScore,gridCity,gridScore
    for _,city in p:GetCities():Members() do
        if power and not city:GetBuildings():HasBuilding(grid) then
            local needed=gridNeed(city)
            if needed>0 and better(city,needed,gridCity,gridScore) then gridCity,gridScore=city,needed end
        end
        if repair then
            for _,plot in ipairs(city:GetOwnedPlots() or {}) do
                if plot:GetOwner()==pid then
                    local district=plot:GetDistrictType()>=0 and CityManager.GetDistrictAt(plot:GetX(),plot:GetY())
                    local score=district and district:IsPillaged() and 2 or plot:IsImprovementPillaged() and 1 or 0
                    if score>0 and (not tile or score>priority or score==priority and plot:GetIndex()<tile) then
                        tile,priority=plot:GetIndex(),score
                    end
                end
            end
        end
        if shorten then
            local item=city:GetBuildQueue():CurrentlyBuilding()
            local row=item and (GameInfo.Buildings[item] or GameInfo.Units[item] or GameInfo.Districts[item] or GameInfo.Projects[item])
            if row and (city:GetProperty("WingsTT2_"..row.Hash) or 0)<5 then
                local score=row.Cost or 0
                if better(city,score,queue,queueScore) then queue,queueScore=city,score end
            end
        end
    end
    if gridCity then WingsActionLT(pid,"lt.grid",{cityID=gridCity:GetID()}) end
    if tile and ensureCommercial(p) then WingsActionLT(pid,"lt.repair",{plot=tile}) end
    if queue and stock:GetResourceAmount(time)>(tWing and 1 or 0) then WingsActionLT(pid,"lt.shorten",{cityID=queue:GetID()}) end
end

local function enemyNearby(p,u)
    local vis,dip=PlayersVisibility[p:GetID()],p:GetDiplomacy()
    for direction=0,5 do
        local plot=Map.GetAdjacentPlot(u:GetX(),u:GetY(),direction)
        if plot and vis and vis:IsVisible(plot:GetX(),plot:GetY()) then
            if plot:IsCity() and dip:IsAtWarWith(plot:GetOwner()) then return true end
            for _,other in ipairs(Units.GetUnitsInPlot(plot) or {}) do
                if not other:IsDead() and not other:IsDelayedDeath() and dip:IsAtWarWith(other:GetOwner())
                    and (not vis.IsUnitVisible or vis:IsUnitVisible(other)) then return true end
            end
        end
    end
    return false
end
-- A surviving attacker can use fresh attacks this turn. Bound this to one
-- reset per empire per turn, and check only visible adjacent enemy positions.
GameEvents.OnCombatOccurred.Add(function(pid,uid)
    local p=Players[pid]
    if not p or not p:IsMajor() or p:IsHuman() or not (wing(pid,"T") or Game:GetProperty("WingsTT4")) then return end
    local turn=Game.GetCurrentGameTurn()
    if p:GetProperty("WingsAIResetTurn")==turn then return end
    local stock=p:GetResources()
    if stock:GetResourceAmount(tech)<=0 and stock:GetResourceAmount(time)<=0 then return end
    local u=uid and uid>=0 and p:GetUnits():FindID(uid)
    if not u or u:IsDead() or u:IsDelayedDeath() or u:GetDamage()>u:GetMaxDamage()/2 then return end
    if u:GetMovesRemaining()>0 and (not u.GetAttacksRemaining or u:GetAttacksRemaining()>0) then return end
    if enemyNearby(p,u) and ensureCommercial(p) then
        p:SetProperty("WingsAIResetTurn",turn)
        WingsActionLT(pid,"lt.reset",{unitID=uid})
    end
end)
local function update(pid)
    local p = Players[pid]
    if not p then return end
    local turn = Game.GetCurrentGameTurn()
    if not p:IsMajor() then
        for _,city in p:GetCities():Members() do syncWorkshop(pid,city,turn) end
        return
    end
    if p:GetProperty("WingsLTLastTurn") == turn then return end
    p:SetProperty("WingsLTLastTurn",turn)
    local tWing, lWing = wing(pid,"T"), wing(pid,"L")
    -- Older saves may have a completed native project without the corresponding world flag.
    if tWing and not Game:GetProperty("WingsTT4") then
        local stats = p.GetStats and p:GetStats()
        if stats and stats.GetNumProjectsAdvanced then
            for _,protocol in ipairs({"TT2","TT4"}) do
                if stats:GetNumProjectsAdvanced(GameInfo.Projects["PROJECT_WINGS_"..protocol].Index) > 0
                    and (protocol == "TT2" or Game:GetProperty("WingsTT2")) then
                    Game:SetProperty("Wings"..protocol,true)
                end
            end
        end
    end
    local auto = not p:IsHuman()
    local clocks = 0
    for _,city in p:GetCities():Members() do
        syncWorkshop(pid,city,turn)
        local happy = GameInfo.Buildings.BUILDING_WINGS_SHIFT_HAPPY.Index
        local ecstatic = GameInfo.Buildings.BUILDING_WINGS_SHIFT_ECSTATIC.Index
        if tWing or city:GetBuildings():HasBuilding(happy) or city:GetBuildings():HasBuilding(ecstatic) then
            local growth = tWing and ExposedMembers.WingsHappiness and ExposedMembers.WingsHappiness(pid,city:GetID()) or 0
            local level = growth > 0 and (growth >= GameInfo.Happinesses.HAPPINESS_ECSTATIC.GrowthModifier and ecstatic or happy)
            for _,marker in ipairs({happy,ecstatic}) do
                if level == marker and not city:GetBuildings():HasBuilding(marker) then city:GetBuildQueue():CreateBuilding(marker)
                elseif level ~= marker and city:GetBuildings():HasBuilding(marker) then city:GetBuildings():RemoveBuilding(marker) end
            end
        end
        if tWing and available(city,clock) then clocks = clocks + 1 end
        if lWing and available(city,containment) then
            local specimens = city:GetProperty("WingsContainedAbnormalities") or 0
            p:GetResources():ChangeResourceAmount(energy,1+specimens)
        end
        if city:GetProperty("WingsGridExpiry") and city:GetProperty("WingsGridExpiry") <= turn then
            city:GetBuildings():RemoveBuilding(grid)
            city:SetProperty("WingsGridExpiry",nil)
        end
    end
    if auto then useCityProducts(p,tWing) end
    local agent
    for _,unit in p:GetUnits():Members() do
        if tWing and belongs(unit,"TIME_COLLECTOR") then
            local city = Cities.GetCityInPlot(unit:GetX(),unit:GetY())
            if city and city:GetOwner() == pid then addTime(p,1) end
        end
        local expiry = unit:GetProperty("WingsOvercharge")
        if expiry and expiry <= turn then
            unit:GetAbility():ChangeAbilityCount("ABILITY_WINGS_OVERCHARGE",-1)
            unit:SetProperty("WingsOvercharge",nil)
        end
        if auto and p:GetResources():GetResourceAmount(energy)>=2 and belongs(unit,"EGO_AGENT")
            and not unit:GetProperty("WingsOvercharge") and enemyNearby(p,unit)
            and (not agent or unit:GetID()<agent:GetID()) then
            agent=unit
        end
    end
    if agent then WingsActionLT(pid,"lt.charge",{unitID=agent:GetID()}) end
    if auto then useWorkshopFuel(p) end
    if tWing then
        -- A clock accrues one tenth per worked turn, so a last-minute build cannot earn a full batch.
        local ticks = (p:GetProperty("WingsClockTicks") or 0) + clocks
        if (turn-GameConfiguration.GetStartTurn()+1)%10 == 0 then
            local quarters = p:GetProperty("WingsTimeQuarters") or 0
            local twentieths = ticks*2 + quarters*5 + (p:GetProperty("WingsTimeRemainder") or 0)
            p:GetResources():ChangeResourceAmount(time,math.floor(twentieths/20))
            p:SetProperty("WingsTimeRemainder",twentieths%20)
            p:SetProperty("WingsTimeQuarters",0)
            ticks=0
            if auto and p:GetResources():GetResourceAmount(tech) < 2 then convert(p) end
        end
        p:SetProperty("WingsClockTicks",ticks)
    end
end
Events.PlayerTurnActivated.Add(update)
Events.CityTransfered.Add(function(pid, cid)
    local city = Players[pid] and Players[pid]:GetCities():FindID(cid)
    if city then syncWorkshop(pid, city, Game.GetCurrentGameTurn()) end
end)
Events.LoadGameViewStateDone.Add(function()
    local turn = Game.GetCurrentGameTurn()
    for _,pid in ipairs(PlayerManager.GetAliveIDs()) do
        for _,city in Players[pid]:GetCities():Members() do syncWorkshop(pid,city,turn) end
    end
end)
Events.Combat.Add(function(result)
    local actor = result[CombatResultParameters.ATTACKER]
    local id = actor and actor[CombatResultParameters.ID]
    local where = result[CombatResultParameters.LOCATION]
    if not id or not Players[id.player] or not wing(id.player,"T") or not where then return end
    local u = Players[id.player]:GetUnits():FindID(id.id)
    local plot = Map.GetPlot(where.x,where.y)
    if plot and plot:GetOwner() == id.player and belongs(u,"TIME_COLLECTOR") then addTime(Players[id.player],2) end
end)
Events.CityProjectCompleted.Add(function(pid, cid, project, building, x, y, canceled)
    if canceled == true or canceled == 1 or not wing(pid,"T") then return end
    if project == GameInfo.Projects.PROJECT_WINGS_TT2.Index then
        Game:SetProperty("WingsTT2",true)
    elseif project == GameInfo.Projects.PROJECT_WINGS_TT4.Index and Game:GetProperty("WingsTT2") then
        Game:SetProperty("WingsTT4",true)
    end
end)
Events.CityProductionCompleted.Add(function(pid,cid,order,index,canceled)
    local lookup = {
        [0]=GameInfo.Units, [1]=GameInfo.Buildings, [2]=GameInfo.Districts, [3]=GameInfo.Projects
    }
    local def = lookup[order] and lookup[order][index]
    local city = CityManager.GetCity(pid,cid)
    if city and def and not canceled then city:SetProperty("WingsTT2_"..def.Hash,nil) end
end)

