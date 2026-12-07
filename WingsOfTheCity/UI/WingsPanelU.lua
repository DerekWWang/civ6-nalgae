function WingsPanelU(add,pid,city,unit)
    if PlayerConfigurations[pid]:GetCivilizationTypeName()~="CIVILIZATION_WINGS_U" then return end
    local player=Players[pid]
    local budget=player:GetProperty("WingsUBudget") or {}
    local held=player:GetResources():GetResourceAmount(GameInfo.Resources.RESOURCE_WINGS_WHALE_OIL.Index)
    add(Locale.Lookup("LOC_WINGS_U_BUDGET",held,budget.income or 0,budget.upkeep or 0))
    add(Locale.Lookup("LOC_WINGS_U_LEDGER",budget.ships or 0,budget.ports or 0,budget.decks or 0))
    local debt=player:GetProperty("WingsUOilDebt") or 0
    if debt>0 then add(Locale.Lookup("LOC_WINGS_U_DEBT",debt)) end
    if city then
        local count=city:GetProperty("WingsUSealife") or 0
        if count>0 then
            local processed=math.min(count,city:GetProperty("WingsUProcessedSites") or 0)
            add(Locale.Lookup("LOC_WINGS_U_PROCESS_STATUS",processed,count))
            if processed<count then add(Locale.Lookup("LOC_WINGS_U_PROCESS_HINT")) end
        end
        local haul=city:GetProperty("WingsUHaul") or 0
        if haul>0 then add(Locale.Lookup("LOC_WINGS_U_FISH_HAUL",haul)) end
        if Map.GetPlot(city:GetX(),city:GetY()):GetProperty("WingsUPortship") then
            add(Locale.Lookup("LOC_WINGS_U_PORT_HELP"))
            for d=0,5 do
                local p=Map.GetAdjacentPlot(city:GetX(),city:GetY(),d)
                if p and p:IsWater() and not p:IsImpassable() and not p:IsNaturalWonder() and not p:IsCity()
                    and p:GetOwner()==pid and p:GetFeatureType()<0 and p:GetResourceType()<0 and p:GetImprovementType()<0
                    and p:GetDistrictType()<0 and p:GetUnitCount()==0 then
                    local assigned=Cities.GetPlotPurchaseCity(p:GetX(),p:GetY())
                    if assigned and assigned:GetID()==city:GetID() then
                        add(Locale.Lookup("LOC_WINGS_U_BUILD_DECK",p:GetX(),p:GetY()),"uc.deck",{City=city:GetID(),Direction=d})
                    end
                end
            end
        end
    end
    if not unit then return end
    local plot=Map.GetPlot(unit:GetX(),unit:GetY())
    if unit:GetType()==GameInfo.Units.UNIT_WINGS_FISHERMAN.Index then
        if plot:IsWater() and (not plot:IsLake() or plot:GetProperty("WingsUGreatLakes")) and plot:GetResourceType()>=0
            and not plot:IsCity() and plot:GetDistrictType()<0 and unit:GetMovementMovesRemaining()>0 then
            local res=GameInfo.Resources[plot:GetResourceType()]
            local tech=res and res.PrereqTech and GameInfo.Technologies[res.PrereqTech]
            if res and (not tech or player:GetTechs():HasTech(tech.Index)) and (plot:GetImprovementType()<0 or plot:IsImprovementPillaged()) then
                add(Locale.Lookup("LOC_WINGS_U_FISH_HERE",Locale.Lookup(res.Name)),"uc.fish",{Unit=unit:GetID()})
                return
            end
        end
        add(Locale.Lookup("LOC_WINGS_U_FISH_HELP"))
    elseif unit:GetType()==GameInfo.Units.UNIT_GREAT_ADMIRAL.Index then
        if plot:IsWater() and not plot:IsImpassable() and (not plot:IsLake() or plot:GetProperty("WingsUGreatLakes"))
            and plot:GetOwner()<0 and plot:GetFeatureType()<0 and plot:GetResourceType()<0 and plot:GetImprovementType()<0
            and plot:GetDistrictType()<0 and unit:GetMovementMovesRemaining()>0 then
            -- Gameplay also checks the full city-separation distance, including unrevealed cities.
            add(Locale.Lookup("LOC_WINGS_U_FOUND_PORT"),"uc.port",{Unit=unit:GetID()})
        end
        add(Locale.Lookup("LOC_WINGS_U_ADMIRAL_HELP"))
    end
end
