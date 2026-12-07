-- Cultural-identity reports and fractional loyalty rates are exposed by the UI
-- cache in Gathering Storm. The function only reads, including for AI cities.
ExposedMembers.WingsGHReadLoyaltyRate = function(pid, cid)
    local player = Players[pid]
    local city = player and player:GetCities():FindID(cid)
    local identity = city and city:GetCulturalIdentity()
    return identity and identity:GetLoyaltyPerTurn()
end

function WingsPanelGH(add,pid,city,unit)
    local config = PlayerConfigurations[pid]
    if not config then return end
    local civ = config:GetCivilizationTypeName()
    local typeName = unit and GameInfo.Units[unit:GetType()].UnitType
    local resources = Players[pid]:GetResources()
    local aug = resources:GetResourceAmount(GameInfo.Resources.RESOURCE_WINGS_AUGMENTATIONS.Index)
    local bolus = resources:GetResourceAmount(GameInfo.Resources.RESOURCE_WINGS_BOLUS.Index)
    if unit and (unit:GetProperty("MaxHitPoints") or typeName=="UNIT_WINGS_GENETIC_SOLDIER" or typeName=="UNIT_WINGS_MAGGOT_PRINCE" or typeName=="UNIT_WINGS_HEISHOU_WU") then
        local maximum = unit:GetMaxDamage()
        add(Locale.Lookup("LOC_WINGS_GH_UNIT_HEALTH", math.max(0,maximum-unit:GetDamage()), maximum),nil,{})
    end
    if aug>0 then add(aug.." Augmentations held (+"..(2*aug).."% empire Production)",nil,{}) end
    if bolus>0 then add(bolus.." Bolus Treatments held ("..bolus.." Amenities, +"..(4*bolus).." HP for new combat units)",nil,{}) end
    if typeName=="UNIT_WINGS_MAGGOT_PRINCE" and unit:GetProperty("WingsMatures") then
        add("Metamorphosis in "..math.max(0,unit:GetProperty("WingsMatures")-Game.GetCurrentGameTurn()).." turns",nil,{})
    end
    if civ == "CIVILIZATION_WINGS_G" and typeName == "UNIT_WINGS_GENETIC_SOLDIER" and not unit:GetProperty("WingsMutation") then
        add("Graft chitin carapace (+5 Strength)","GH_MUTATE",{Unit=unit:GetID(),Choice="CARAPACE"})
        add("Graft regenerative molt (heal 8 HP per turn)","GH_MUTATE",{Unit=unit:GetID(),Choice="MOLT"})
    end
    if civ ~= "CIVILIZATION_WINGS_H" then return end
    local player = Players[pid]
    local price = 80 + 40*player:GetEra()
    if city then
        local branches={"MAO","SI","WU","YOU","WEI"}
        local home = Map.GetPlot(city:GetX(),city:GetY()):GetIndex()
        local pack = city:GetProperty("WingsPackBranch") or branches[1+home%5]
        if not city:GetProperty("WingsPackLocked") and not city:GetProperty("WingsBranchChosen") then
            for _,b in ipairs(branches) do
                add("Assign "..Locale.Lookup("LOC_UNIT_WINGS_HEISHOU_"..b.."_NAME"),"GH_BRANCH",{City=city:GetID(),Choice=b})
            end
        end
        local count=0
        for _,u in player:GetUnits():Members() do if u:GetProperty("WingsPackHome")==home then count=count+1 end end
        local assigned=city:GetProperty("WingsPackLocked") or city:GetProperty("WingsBranchChosen")
        if assigned then
            local label=Locale.Lookup("LOC_UNIT_WINGS_HEISHOU_"..pack.."_NAME")
            add(label.." ("..count.."/2 deployed)",nil,{})
            if count<2 then add("Train in this city's Production queue.",nil,{}) end
        end
    end
    if typeName and typeName:match("^UNIT_WINGS_HEISHOU_") then
        if typeName=="UNIT_WINGS_HEISHOU_SI" and unit:GetProperty("WingsSiCloaked")~=Game.GetCurrentGameTurn() and unit:GetMovementMovesRemaining()>=1 then
            add("Cloak (1 Movement)","GH_CLOAK",{Unit=unit:GetID()})
        end
        if unit:GetMilitaryFormation()==MilitaryFormationTypes.STANDARD_FORMATION and player:GetCulture():HasCivic(GameInfo.Civics.CIVIC_NATIONALISM.Index) then
            add("Commission a corps in your territory ("..price.." [ICON_Gold])","GH_CORPS",{Unit=unit:GetID()})
        end
    end
end
