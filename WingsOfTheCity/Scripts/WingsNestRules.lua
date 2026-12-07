-- Read-only rules shared by the placement picker and the synchronized game.
WingsNest = {}
local n=WingsNest
n.district=GameInfo.Districts.DISTRICT_WINGS_NEST.Index
n.fixer=GameInfo.Units.UNIT_WINGS_FIXER.Index
n.project=GameInfo.Projects.PROJECT_NEST_DEVELOPMENT.Index
local offices={
 G="GENETIC_RESEARCH_LAB", H="BOLUS_LAB", K="TEARFUL_HOME", L="CONTAINMENT",
 S="SEOHUN_GARDEN", U="PORTSHIP", N="GRAND_MAGISIN", R="HATCHERY", T="SYNCHRONIZATION_CLOCK", W="WARP_STATION"
}
n.milestones={
 S="Seohun Garden → record a commercial harvest",
 U="Establish a Portship or process sealife here → do both",
 G="Genetic Research Lab → complete a Decisive Weapon project",
 H="Bolus Treatment Laboratory → train the city's assigned pack",
 K="Home of a Tearful Entity → research Chemistry",
 L="Containment Department → house a subdued Abnormality here",
 N="Grand Magasin or vending machine → reach Magasin level 2 here or operate the machine",
 R="Hatchery → produce cloning material here",
 T="Synchronization Clock → complete TT2",
 W="WARP Station → dispatch a unit from this station"
}
local function operating(city,suffix)
    local b=GameInfo.Buildings["BUILDING_WINGS_"..suffix].Index
    return city:GetBuildings():HasBuilding(b) and not city:GetBuildings():IsPillaged(b)
end
function n.level(city)
    local pid=city:GetOwner()
    local wing=PlayerConfigurations[pid]:GetCivilizationTypeName():match("^CIVILIZATION_WINGS_(%u)$")
    if not offices[wing] then return 0,"Only Wing cities have a corporate Singularity." end
    local active=operating(city,offices[wing])
    if wing=="U" then active=active or (city:GetProperty("WingsUProcessedSites") or 0)>0 end
    if wing=="N" then active=active or operating(city,"SUICIDE_VENDING_MACHINE") end
    if not active then return 0,n.milestones[wing] end
    local advanced=false
    if wing=="G" then
        advanced=Players[pid]:GetProperty("WingsNestDecisive")==1
        local stats=Players[pid].GetStats and Players[pid]:GetStats()
        if not advanced and stats and stats.GetNumProjectsAdvanced then
            advanced=stats:GetNumProjectsAdvanced(GameInfo.Projects.PROJECT_WINGS_LORD_OF_FLIES.Index)>0
                or stats:GetNumProjectsAdvanced(GameInfo.Projects.PROJECT_WINGS_MOTH_PRINCESS.Index)>0
        end
    elseif wing=="H" then advanced=city:GetProperty("WingsPackLocked")==1
    elseif wing=="K" then advanced=Players[pid]:GetTechs():HasTech(GameInfo.Technologies.TECH_CHEMISTRY.Index)
    elseif wing=="L" then advanced=(city:GetProperty("WingsContainedAbnormalities") or 0)>0
    elseif wing=="N" then advanced=(operating(city,"GRAND_MAGISIN") and (city:GetProperty("WingsKNLevel") or 0)>=2) or operating(city,"OPERATING_MACHINE")
    elseif wing=="R" then advanced=city:GetProperty("WingsNestCloneOwner")==pid
    elseif wing=="T" then advanced=Game:GetProperty("WingsTT2")
    elseif wing=="S" then advanced=city:GetProperty("WingsGardenFirstHarvestOwner")==pid
    elseif wing=="U" then advanced=operating(city,"PORTSHIP") and (city:GetProperty("WingsUProcessedSites") or 0)>0
    elseif wing=="W" then advanced=city:GetProperty("WingsNestDepartureOwner")==pid end
    return advanced and 2 or 1,n.milestones[wing]
end
function n.yields(ring,level)
    return 1+math.max(0,3-ring)+level,1+(ring<=2 and 1 or 0)+level,2+(ring==1 and 1 or 0)+level
end
function n.plots(city)
    local plots={}
    if city.GetOwnedPlots then
        for _,plot in ipairs(city:GetOwnedPlots() or {}) do plots[#plots+1]=plot end
    else
        for _,i in ipairs(Map.GetCityPlots():GetPurchasedPlots(city)) do plots[#plots+1]=Map.GetPlotByIndex(i) end
    end
    table.sort(plots,function(a,b) return a:GetIndex()<b:GetIndex() end)
    return plots
end
function n.ring(city,plot) return Map.GetPlotDistance(city:GetX(),city:GetY(),plot:GetX(),plot:GetY()) end
function n.site(city,plot)
    if not plot or plot:GetOwner()~=city:GetOwner() or n.ring(city,plot)>3 or plot:IsWater() or plot:IsImpassable()
        or plot:IsNaturalWonder() or plot:GetDistrictType()>=0 or plot:GetWonderType()>=0
        or plot:GetImprovementType()>=0 or plot:GetResourceType()>=0 or plot:GetFeatureType()>=0 then return false end
    for dir=0,5 do
        local adj=Map.GetAdjacentPlot(plot:GetX(),plot:GetY(),dir)
        if adj and adj:GetOwner()==city:GetOwner() and adj:GetDistrictType()>=0 then return true end
    end
    return false
end
function n.active(plot)
    if plot:GetDistrictType()~=n.district then return false end
    local d=CityManager.GetDistrictAt(plot:GetX(),plot:GetY())
    return d and d:IsComplete() and not d:IsPillaged()
end
function n.powered(city)
    local power=city.GetPower and city:GetPower()
    if power and power.IsFullyPowered then
        return power:GetRequiredPower()>0 and power:IsFullyPowered()
    end
    return (city:GetProperty("WingsNestPowered") or 0)>0
end
local extractors
local function deposits(city,produced)
    if not extractors then
        extractors={}
        for row in GameInfo.Improvement_ValidResources() do
            local resource=GameInfo.Resources[row.ResourceType]
            if resource.ResourceClassType=="RESOURCECLASS_LUXURY" then
                local id=resource.Index
                extractors[id]=extractors[id] or {}
                extractors[id][GameInfo.Improvements[row.ImprovementType].Index]=true
            end
        end
    end
    for _,plot in ipairs(n.plots(city)) do
        local id=plot:GetResourceType()
        local valid=extractors[id]
        if valid then
            local improvement=GameInfo.Improvements[plot:GetImprovementType()]
            if plot:IsCity() or (improvement and not plot:IsImprovementPillaged() and
                (valid[improvement.Index] or improvement.ImprovementType=="IMPROVEMENT_INDUSTRY" or improvement.ImprovementType=="IMPROVEMENT_CORPORATION")) then
                produced[id]=(produced[id] or 0)+math.max(1,plot:GetResourceCount())
            end
        end
    end
end
-- Wing laboratories, canning and Great Merchants create actual city resources
-- through the same native effect. Read its live owner, including after capture.
local cityGrants
local function manufactured(pid,produced)
    if not cityGrants then
        cityGrants={}
        for arg in GameInfo.ModifierArguments() do
            local def=GameInfo.Modifiers[arg.ModifierId]
            if def and def.ModifierType=="MODIFIER_SINGLE_CITY_GRANT_RESOURCE_IN_CITY" then
                local entry=cityGrants[arg.ModifierId] or {}
                cityGrants[arg.ModifierId]=entry
                if arg.Name=="ResourceType" then
                    local resource=GameInfo.Resources[arg.Value]
                    if resource and resource.ResourceClassType=="RESOURCECLASS_LUXURY" then entry.index=resource.Index end
                elseif arg.Name=="Amount" then entry.amount=tonumber(arg.Value) end
            end
        end
    end
    for _,instance in ipairs(GameEffects.GetModifiers() or {}) do
        local entry=cityGrants[GameEffects.GetModifierDefinition(instance).Id]
        if entry and entry.index and entry.amount and GameEffects.GetModifierActive(instance) then
            local owner=GameEffects.GetModifierOwner(instance)
            if owner and GameEffects.GetObjectsPlayerId(owner)==pid then
                produced[entry.index]=(produced[entry.index] or 0)+entry.amount
            end
        end
    end
end
-- Access luxuries are already net of exports. The authoritative diplomatic
-- ledger identifies which copies in that balance were received in trade.
function n.commerceStock(pid,needsDomestic)
    local stock=Players[pid]:GetResources()
    local imported,sold,exported={},{},0
    for _,other in ipairs(PlayerManager.GetAliveMajors()) do
        local otherID=other:GetID()
        if otherID~=pid then
            for _,deal in ipairs(DealManager.GetPlayerDeals(pid,otherID) or {}) do
                for _,seller in ipairs({pid,otherID}) do
                    for _,item in ipairs(deal:FindItemsByType(DealItemTypes.RESOURCES,DealItemSubTypes.NONE,seller) or {}) do
                        local row=GameInfo.Resources[item:GetValueType()]
                        if row and row.ResourceClassType=="RESOURCECLASS_LUXURY" and item:GetDuration()>0
                            and item:GetEnactedTurn()+item:GetDuration()>Game.GetCurrentGameTurn() then
                            if seller==pid then
                                exported=exported+item:GetAmount()
                                sold[row.Index]=(sold[row.Index] or 0)+item:GetAmount()
                            else imported[row.Index]=(imported[row.Index] or 0)+item:GetAmount() end
                        end
                    end
                end
            end
        end
    end
    if needsDomestic==false then return exported,0 end
    local produced={}
    for _,city in Players[pid]:GetCities():Members() do deposits(city,produced) end
    manufactured(pid,produced)
    local retained=0
    for resource in GameInfo.Resources() do
        if resource.ResourceClassType=="RESOURCECLASS_LUXURY" then
            local idx=resource.Index
            local available=stock:GetResourceAmount(idx)-(imported[idx] or 0)
            available=math.min(available,(produced[idx] or 0)-(sold[idx] or 0))
            retained=retained+math.max(0,available)
        end
    end
    return exported,retained
end
function n.center(city,kind)
    return operating(city,"NEST_"..kind.."_CENTER")
end
function n.fee(pid)
    local start=GameInfo.Eras[GameConfiguration.GetStartEra()]
    return 35+10*math.max(0,start and start.Index or 0,Players[pid]:GetEra(),Game.GetEras():GetCurrentEra())
end
function n.contract(city)
    local id=city:GetProperty("WingsNestFixer")
    local unit=id and Players[city:GetOwner()]:GetUnits():FindID(id)
    if unit and unit:GetType()==n.fixer and unit:GetProperty("WingsFixerHome")==city:GetID() then return unit end
end
