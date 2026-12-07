include("WingsFieldOperations")
-- Civ exposes the fully adjusted queue cost (including formation, speed and district scaling) to UI.
function ExposedMembers.WingsQueueQuote(pid,cid)
    local city = CityManager.GetCity(pid,cid)
    if not city then return nil,0,0 end
    local q = city:GetBuildQueue()
    local hash = q:GetCurrentProductionTypeHash()
    if not hash or hash == 0 then return nil,0,0 end
    local row = GameInfo.Buildings[hash]
    if row then return hash,q:GetBuildingCost(row.Index),q:GetBuildingProgress(row.Index) end
    row = GameInfo.Districts[hash]
    if row then return hash,q:GetDistrictCost(row.Index),q:GetDistrictProgress(row.Index) end
    row = GameInfo.Projects[hash]
    if row then return hash,q:GetProjectCost(row.Index),q:GetProjectProgress(row.Index) end
    row = GameInfo.Units[hash]
    if row then
        local form = q:GetCurrentProductionTypeModifier()
        local cost = q:GetUnitCost(row.Index)
        if form == MilitaryFormationTypes.CORPS_FORMATION then cost = q:GetUnitCorpsCost(row.Index) end
        if form == MilitaryFormationTypes.ARMY_FORMATION then cost = q:GetUnitArmyCost(row.Index) end
        return hash,cost,q:GetUnitProgress(row.Index)
    end
    return nil,0,0
end
function ExposedMembers.WingsHappiness(pid,cid)
    local c = CityManager.GetCity(pid,cid)
    if c then return c:GetGrowth():GetHappinessGrowthModifier() end
    return 0
end
function WingsCityGridOption(pid,city,energy)
    if city and city:GetBuildings():HasBuilding(GameInfo.Buildings.BUILDING_WINGS_GRID.Index) then
        local ends=city:GetProperty("WingsGridExpiry")
        return false,ends and "Generator active through turn "..(ends-1) or "Generator already active"
    end
    if not Players[pid]:GetTechs():HasTech(GameInfo.Technologies.TECH_ELECTRICITY.Index) then return false,"Research Electricity to power a city" end
    if energy<4 then return false,"Grid requires 4 Enkephalin" end
    if not city then return false,"Choose a city to power" end
    return true,"Generate +4 Power for 5 turns · 4 Enkephalin"
end
function WingsPanelLT(add,pid,city,unit,productsOnly)
    local p = Players[pid]
    local stock = p:GetResources()
    local function amount(key) return stock:GetResourceAmount(GameInfo.Resources["RESOURCE_WINGS_"..key].Index) end
    local time, product, energy = amount("PACKAGED_TIME"), amount("COMMERCIAL_TIME"), amount("ENKEPHALIN")
    local civ = PlayerConfigurations[pid]:GetCivilizationTypeName()
    local commercial = civ == "CIVILIZATION_WINGS_T" or Game:GetProperty("WingsTT4")
    if civ == "CIVILIZATION_WINGS_T" then
        local pending = (p:GetProperty("WingsClockTicks") or 0)/10 + (p:GetProperty("WingsTimeQuarters") or 0)/4 + (p:GetProperty("WingsTimeRemainder") or 0)/20
        add(string.format("Time settlement   %.2f pending  |  %d packaged",pending,time))
    elseif time > 0 or product > 0 then
        add("Packaged Time in stock · "..time)
        if not Game:GetProperty("WingsTT2") then add("Production acceleration awaits T Corp’s TT2 Protocol.") end
        if not commercial then add("Commercial use awaits T Corp’s TT4 Protocol.") end
    end
    if commercial then
        local cap=stock.GetResourceStockpileCap and stock:GetResourceStockpileCap(GameInfo.Resources.RESOURCE_WINGS_COMMERCIAL_TIME.Index)
            or GameInfo.Resource_Consumption.RESOURCE_WINGS_COMMERCIAL_TIME.StockpileCap
        if time > 0 and (not cap or product < cap) then
            add("Make 1 Commercial Time Technology · 1 Packaged Time","lt.convert",{})
        end
    end
    if (civ == "CIVILIZATION_WINGS_L" or energy > 0) then
        add("Enkephalin stockpile · "..energy.." boxes")
        if civ=="CIVILIZATION_WINGS_L" and not productsOnly then WingsFieldOperations(add,pid,city,unit) end
        if not productsOnly then
            local ready,label=WingsCityGridOption(pid,city,energy)
            if ready then add(label,"lt.grid",{cityID=city:GetID()}) end
        end
        if unit and string.find(GameInfo.Units[unit:GetType()].UnitType,"UNIT_WINGS_EGO_AGENT",1,true)==1 and energy >= 2 and not unit:GetProperty("WingsOvercharge") then
            add("Overcharge for 3 turns · 2 Enkephalin","lt.charge",{unitID=unit:GetID()})
        end
    end
    if commercial and product > 0 then
        add("Commercial Time Technology · "..product)
        if unit then
            local def=GameInfo.Units[unit:GetType()]
            if def.Combat>0 or def.RangedCombat>0 or def.Bombard>0 then
                add("Restore unit movement and attacks · 1 technology","lt.reset",{unitID=unit:GetID()})
            end
        end
        if city then
            for _,index in ipairs(Map.GetCityPlots():GetPurchasedPlots(city)) do
                local plot = Map.GetPlotByIndex(index)
                local d = CityManager.GetDistrictAt(plot:GetX(),plot:GetY())
                if plot:IsImprovementPillaged() or (d and d:IsPillaged()) then
                    local row = d and GameInfo.Districts[d:GetType()] or GameInfo.Improvements[plot:GetImprovementType()]
                    add("Repair "..Locale.Lookup(row.Name).." ("..plot:GetX()..", "..plot:GetY()..") · 1 technology","lt.repair",{plot=index})
                end
            end
        end
    end
    if time > 0 and city and Game:GetProperty("WingsTT2") then
        local hash,cost,progress = ExposedMembers.WingsQueueQuote(pid,city:GetID())
        if hash and cost>progress then
            local used = city:GetProperty("WingsTT2_"..hash) or 0
            if used < 5 then
                local item=GameInfo.Buildings[hash] or GameInfo.Units[hash] or GameInfo.Districts[hash] or GameInfo.Projects[hash]
                local target=item and item.Name and Locale.Lookup(item.Name) or "current item"
                local gain=math.min(cost-progress,math.max(1,math.floor(cost/10)))
                add("Add "..gain.." Production to "..target.." · 1 Packaged Time ("..used.."/5 used)","lt.shorten",{cityID=city:GetID()})
            end
        end
    end
end

