-- Gameplay is authoritative for the map, remote concessions, stockpile, and field orders.
local function row(tableName,id) return GameInfo[tableName][id].Index end
local oil=row("Resources","RESOURCE_WINGS_WHALE_OIL")
local boats=row("Improvements","IMPROVEMENT_FISHING_BOATS")
local whale=row("Units","UNIT_WINGS_GREAT_WHALE")
local fisher=row("Units","UNIT_WINGS_FISHERMAN")
local admiral=row("Units","UNIT_GREAT_ADMIRAL")
local works=row("Buildings","BUILDING_WINGS_SEALIFE_WORKS")
local project=row("Projects","PROJECT_WINGS_PROCESS_SEALIFE")
local portMarker=row("Buildings","BUILDING_WINGS_PORTSHIP")
local sealife={
    [row("Resources","RESOURCE_WINGS_UNNATURAL_CRABS")]=true,
    [row("Resources","RESOURCE_WINGS_UNNATURAL_OYSTERS")]=true
}
local whaling={
    [row("Resources","RESOURCE_WINGS_UNNATURAL_WHALES")]=true,
    [row("Resources","RESOURCE_WHALES")]=true
}
local function isU(pid)
    return PlayerConfigurations[pid] and PlayerConfigurations[pid]:GetCivilizationTypeName()=="CIVILIZATION_WINGS_U"
end
-- Resolve from the gameplay index. Unit/city and adjacency accessors can return cached, read-only plots.
local function at(obj)
    local p=Map.GetPlot(obj:GetX(),obj:GetY())
    return p and Map.GetPlotByIndex(p:GetIndex())
end
local function distance(a,b) return Map.GetPlotDistance(a:GetX(),a:GetY(),b:GetX(),b:GetY()) end
local function neighbor(plot,direction)
    local p=Map.GetAdjacentPlot(plot:GetX(),plot:GetY(),direction)
    return p and Map.GetPlotByIndex(p:GetIndex())
end
local function sea(plot) return plot and plot:IsWater() and not plot:IsImpassable() end
local function ocean(plot) return sea(plot) and (not plot:IsLake() or plot:GetProperty("WingsUGreatLakes")) end
local function openSea(plot)
    return sea(plot) and not plot:IsNaturalWonder() and plot:GetFeatureType()<0 and plot:GetResourceType()<0
        and plot:GetDistrictType()<0 and plot:GetImprovementType()<0 and not plot:IsCity()
end
local function harbor(plot)
    for direction=0,5 do
        local p=neighbor(plot,direction)
        if sea(p) and not p:IsLake() then return p end
    end
end
local function marker(city,id,desired)
    local present=city:GetBuildings():HasBuilding(id)
    if desired and not present then city:GetBuildQueue():CreateBuilding(id)
    elseif not desired and present then city:GetBuildings():RemoveBuilding(id) end
end
local function bits(city,prefix,value)
    local n=1
    while n<=256 do
        local b=GameInfo.Buildings[prefix..n]
        if b then marker(city,b.Index,math.floor(value/n)%2==1) end
        n=n*2
    end
end
local function nearestCity(player,plot)
    local best,dist
    for _,c in player:GetCities():Members() do
        local d=distance(c,plot)
        if not dist or d<dist or (d==dist and c:GetID()<best:GetID()) then best,dist=c,d end
    end
    return best
end
local function navigableComponent(seed,limit)
    local list,seen={seed:GetIndex()},{[seed:GetIndex()]=true}
    local head=1
    while head<=#list and #list<limit do
        local p=Map.GetPlotByIndex(list[head])
        head=head+1
        for d=0,5 do
            local a=neighbor(p,d)
            if sea(a) and not seen[a:GetIndex()] and #list<limit then
                seen[a:GetIndex()]=true
                list[#list+1]=a:GetIndex()
            end
        end
    end
    return list
end
local function clearWaterCandidate(plot)
    return plot and not plot:IsWater() and not plot:IsMountain() and not plot:IsNaturalWonder()
        and not plot:IsCity() and plot:GetOwner()<0 and plot:GetDistrictType()<0
        and plot:GetResourceType()<0 and plot:GetImprovementType()<0 and plot:GetUnitCount()==0
end
-- All-land map scripts have no possible coastal start. Cut a connected inlet away from the settler.
local function digInlet(start)
    for d=0,5 do
        local first=neighbor(start,d)
        if clearWaterCandidate(first) then
            local queue,seen={first},{[start:GetIndex()]=true,[first:GetIndex()]=true}
            local i=1
            while i<=#queue and #queue<28 do
                local tile=queue[i]
                for k=0,5 do
                    local a=neighbor(tile,(d+k)%6)
                    if clearWaterCandidate(a) and not seen[a:GetIndex()] and distance(a,start)>=distance(tile,start)
                        and #queue<28 then
                        seen[a:GetIndex()]=true
                        queue[#queue+1]=a
                    end
                end
                i=i+1
            end
            if #queue>=5 then
                for _,tile in ipairs(queue) do
                    if tile:GetFeatureType()>=0 then TerrainBuilder.SetFeatureType(tile,-1) end
                    TerrainBuilder.SetTerrainType(tile,GameInfo.Terrains.TERRAIN_COAST.Index)
                end
                if AreaBuilder and AreaBuilder.Recalculate then AreaBuilder.Recalculate() end
                return first
            end
        end
    end
end
local function findCoast(player,start)
    local water=harbor(start)
    if water then return start,water end
    local starts={}
    for _,other in ipairs(PlayerManager.GetAlive()) do
        if other:GetID()~=player:GetID() and other:GetStartingPlot() then starts[#starts+1]=other:GetStartingPlot() end
    end
    local best,bestHarbor,score
    for index=0,Map.GetPlotCount()-1 do
        local p=Map.GetPlotByIndex(index)
        if not p:IsWater() and not p:IsImpassable() and not p:IsNaturalWonder() and not p:IsCity()
            and p:GetOwner()<0 and p:GetUnitCount()==0 and p:GetResourceType()<0 then
            local wet=harbor(p)
            if wet then
                local risk=0
                for _,other in ipairs(starts) do risk=risk+math.max(0,7-distance(p,other))*100 end
                local cost=distance(start,p)+risk
                if not score or cost<score then best,bestHarbor,score=p,wet,cost end
            end
        end
    end
    if best then return best,bestHarbor end
    local inlet=digInlet(start)
    if inlet then return start,inlet end
    -- A scripted land-only map can surround the nominal start with mountains, resources or other units.
    -- Search for the closest site that can support both an uncluttered settler and a connected inlet.
    local alternatives={}
    for index=0,Map.GetPlotCount()-1 do
        local tile=Map.GetPlotByIndex(index)
        if clearWaterCandidate(tile) and not tile:IsImpassable() then
            local score=distance(start,tile)
            for _,other in ipairs(starts) do score=score+math.max(0,7-distance(tile,other))*100 end
            alternatives[#alternatives+1]={tile=tile,score=score}
        end
    end
    table.sort(alternatives,function(a,b)
        if a.score==b.score then return a.tile:GetIndex()<b.tile:GetIndex() end
        return a.score<b.score
    end)
    for _,site in ipairs(alternatives) do
        inlet=digInlet(site.tile)
        if inlet then return site.tile,inlet end
    end
    return start,nil
end
local function relocate(player,start,shore)
    if start:GetIndex()==shore:GetIndex() then return end
    local party={}
    for _,unit in player:GetUnits():Members() do
        if distance(start,unit)<=3 then party[#party+1]=unit end
    end
    table.sort(party,function(a,b)
        if GameInfo.Units[a:GetType()].FoundCity~=GameInfo.Units[b:GetType()].FoundCity then
            return GameInfo.Units[a:GetType()].FoundCity==true or GameInfo.Units[a:GetType()].FoundCity==1
        end
        return a:GetID()<b:GetID()
    end)
    local taken={}
    for _,unit in ipairs(party) do
        local formation=GameInfo.Units[unit:GetType()].FormationClass
        local target=shore
        if taken[formation] then
            for d=0,5 do
                local p=neighbor(shore,d)
                if p and not p:IsWater() and not p:IsImpassable() and p:GetOwner()<0 and p:GetUnitCount()==0 then target=p break end
            end
        end
        UnitManager.PlaceUnit(unit,target:GetX(),target:GetY())
        taken[formation]=true
    end
    player:SetStartingPlot(shore)
end
local function establishLakes(player)
    if player:GetProperty("WingsULakeSeed") then return end
    local start=player:GetStartingPlot()
    if not start then return end
    local shore,water
    if player:GetCities():GetCount()>0 then
        local city=player:GetCities():GetCapitalCity() or nearestCity(player,start)
        shore=at(city)
        water=harbor(shore)
        if not water then
            local _,nearest=findCoast(player,shore)
            water=nearest
        end
    else
        shore,water=findCoast(player,start)
        if water then relocate(player,start,shore) end
    end
    if not water then return end
    local basin=navigableComponent(water,115)
    local available={}
    local nativeNameSet=false
    for _,idx in ipairs(basin) do
        local p=Map.GetPlotByIndex(idx)
        p:SetProperty("WingsUGreatLakes",1)
        if not nativeNameSet and Territories and Territories.GetTerritoryAt then
            local region=Territories.GetTerritoryAt(idx)
            if region and region:IsSea() and region.SetName then
                nativeNameSet=pcall(region.SetName,region,"LOC_WINGS_GREAT_LAKES_NAME")
            end
        end
        if openSea(p) then available[#available+1]=idx end
    end
    local kinds={"RESOURCE_WINGS_UNNATURAL_WHALES","RESOURCE_WINGS_UNNATURAL_CRABS","RESOURCE_WINGS_UNNATURAL_OYSTERS",
        "RESOURCE_WHALES","RESOURCE_FISH","RESOURCE_CRABS","RESOURCE_PEARLS"}
    local goal=math.min(#available,math.max(7,math.floor(#basin/3)))
    for i=1,goal do
        -- A reachable first whaling ground bootstraps the Fisherman's strategic cost.
        local pick=1
        if i>1 then pick=1+Game.GetRandNum(#available,"Wings Great Lakes resources") end
        local plot=Map.GetPlotByIndex(table.remove(available,pick))
        ResourceBuilder.SetResourceType(plot,row("Resources",kinds[(i-1)%#kinds+1]),1)
    end
    player:SetProperty("WingsULakeSeed",water:GetIndex())
    player:SetProperty("WingsULakePlots",basin)
end
local function active(plot) return plot:GetImprovementType()>=0 and not plot:IsImprovementPillaged() end
local function waterImprovement(plot)
    if not ocean(plot) or plot:GetDistrictType()>=0 or plot:IsCity() or plot:IsNaturalWonder() then return nil end
    local res=GameInfo.Resources[plot:GetResourceType()]
    if not res then return nil end
    if res.ResourceType=="RESOURCE_OIL" then return row("Improvements","IMPROVEMENT_OFFSHORE_OIL_RIG") end
    return boats
end
local function availableStation(player,unit)
    if not unit or unit:GetType()~=fisher or unit:GetMovesRemaining()<=0 then return nil end
    local plot=at(unit)
    local kind=waterImprovement(plot)
    local resource=GameInfo.Resources[plot:GetResourceType()]
    local tech=resource and resource.PrereqTech and GameInfo.Technologies[resource.PrereqTech]
    if not kind or (tech and not player:GetTechs():HasTech(tech.Index)) then return nil end
    local previous=plot:GetImprovementType()
    if previous>=0 and previous~=kind then return nil end
    if previous==kind and not plot:IsImprovementPillaged() then return nil end
    return plot,kind
end
local function maintainStation(player,unit)
    local plot,kind=availableStation(player,unit)
    if not plot then return false end
    local pid=player:GetID()
    if plot:GetImprovementType()==kind then ImprovementBuilder.SetImprovementPillaged(plot,false)
    else ImprovementBuilder.SetImprovementType(plot,kind,pid) end
    if not active(plot) then return false end
    plot:SetProperty("WingsUFisherOwner",pid)
    local sites=player:GetProperty("WingsUFisherSites") or {}
    local present=false
    for _,index in ipairs(sites) do if index==plot:GetIndex() then present=true end end
    if not present then sites[#sites+1]=plot:GetIndex();player:SetProperty("WingsUFisherSites",sites) end
    UnitManager.FinishMoves(unit)
    return true
end
local function portSite(player,unit)
    if not unit or unit:GetType()~=admiral or unit:GetMovesRemaining()<=0 then return nil end
    local plot=at(unit)
    if not openSea(plot) or not ocean(plot) or plot:GetOwner()>=0 then return nil end
    for _,p in ipairs(PlayerManager.GetAlive()) do
        for _,city in p:GetCities():Members() do if distance(city,plot)<4 then return nil end end
    end
    return plot
end
local function foundPort(player,unit)
    local plot=portSite(player,unit)
    if not plot then return false end
    local previous=plot:GetTerrainType()
    local cities=player:GetCities()
    local created,city=pcall(cities.Create,cities,plot:GetX(),plot:GetY())
    if not created then city=nil end
    -- Some map scripts validate settler terrain during creation. Restore the water as soon as the hub exists.
    if not city then
        TerrainBuilder.SetTerrainType(plot,GameInfo.Terrains.TERRAIN_PLAINS.Index)
        created,city=pcall(cities.Create,cities,plot:GetX(),plot:GetY())
        TerrainBuilder.SetTerrainType(plot,previous)
        if not created or not city then return false end
    end
    local serial=(player:GetProperty("WingsUPortSerial") or 0)+1
    player:SetProperty("WingsUPortSerial",serial)
    city:SetName("Portship "..serial)
    plot:SetProperty("WingsUPortship",1)
    city:SetProperty("WingsUPortship",1)
    marker(city,portMarker,true)
    player:GetUnits():Destroy(unit)
    return true
end
local function isPort(city)
    return city and at(city):GetProperty("WingsUPortship")~=nil
end
local function buildDeck(city,direction)
    if not isPort(city) or type(direction)~="number" or direction%1~=0 or direction<0 or direction>5 then return false end
    local p=neighbor(at(city),direction)
    if not openSea(p) or p:GetUnitCount()>0 or p:GetOwner()~=city:GetOwner() or p:GetProperty("WingsUPortDeck") then return false end
    local owner=Cities.GetPlotPurchaseCity(p)
    if not owner or owner:GetID()~=city:GetID() then return false end
    TerrainBuilder.SetTerrainType(p,GameInfo.Terrains.TERRAIN_PLAINS.Index)
    if p:IsWater() then return false end
    p:SetProperty("WingsUPortDeck",1)
    return true
end
-- The normal district queue retains its technologies, population cap, cost, and building tree.
-- Reject district placements beyond the hull's six neighbors, including AI and production-queue orders.
Events.DistrictAddedToMap.Add(function(pid,did,cid,x,y)
    local c=Players[pid] and Players[pid]:GetCities():FindID(cid)
    local p=Map.GetPlot(x,y)
    if c and p and isPort(c) and distance(c,p)>1 then
        local district=Players[pid]:GetDistricts():FindID(did)
        if district then CityManager.DestroyDistrict(district) end
    end
end)
local function scan(player,pay)
    local pid=player:GetID()
    local incoming,upkeep,ships,ports,decks=0,0,0,0,0
    local counts,sources,sitesByCity={},{},{}
    local capital=player:GetCities():GetCapitalCity()
    local function record(c,plot,remote)
        if not c or not active(plot) then return end
        local idx=plot:GetResourceType()
        if idx<0 then return end
        local id=c:GetID()
        if whaling[idx] then incoming=incoming+4 end
        if sealife[idx] then sitesByCity[id]=(sitesByCity[id] or 0)+1 end
        if remote then
            counts[id]=(counts[id] or 0)+1
            local resource=GameInfo.Resources[idx]
            if resource.ResourceClassType=="RESOURCECLASS_LUXURY" then
                sources[id]=sources[id] or {}
                sources[id][resource.ResourceType]=(sources[id][resource.ResourceType] or 0)+1
            elseif pay and resource.ResourceClassType=="RESOURCECLASS_STRATEGIC" then
                player:GetResources():ChangeResourceAmount(idx,1)
            end
        end
    end
    for _,c in player:GetCities():Members() do
        for _,p in ipairs(c:GetOwnedPlots() or {}) do
            if p:IsWater() and p:GetOwner()==pid and p:GetImprovementType()==boats then record(c,p,false) end
        end
        if isPort(c) then
            ports=ports+1
            for d=0,5 do
                local p=neighbor(at(c),d)
                if p and ((p:GetDistrictType()>=0 and p:GetOwner()==pid) or p:GetProperty("WingsUPortDeck")) then
                    local owner=Cities.GetPlotPurchaseCity(p)
                    if owner and owner:GetID()==c:GetID() and owner:GetOwner()==pid then decks=decks+1 end
                end
            end
        end
    end
    -- Keep pillaged stations in the registry so repairs by any civilization reactivate the concession.
    local sites=player:GetProperty("WingsUFisherSites") or {}
    for i=#sites,1,-1 do
        local p=Map.GetPlotByIndex(sites[i])
        if p:GetProperty("WingsUFisherOwner")~=pid or p:GetImprovementType()~=waterImprovement(p) then
            table.remove(sites,i)
        elseif p:GetOwner()~=pid then record(nearestCity(player,p) or capital,p,true) end
    end
    player:SetProperty("WingsUFisherSites",sites)
    for _,c in player:GetCities():Members() do
        local cid=c:GetID()
        local available=sitesByCity[cid] or 0
        local reserved=c:GetProperty("WingsUProcessedSites") or 0
        local production=math.min(available,reserved)
        marker(c,works,available>reserved)
        local supplied=sources[cid] or {}
        supplied.RESOURCE_WINGS_MERMAID_PRODUCT=production
        local previous=c:GetProperty("WingsUCitySupply") or {}
        for resource,amount in pairs(previous) do
            if not supplied[resource] or supplied[resource]~=amount then
                bits(c,"BUILDING_WINGS_U_SUPPLY_"..resource.."_",supplied[resource] or 0)
            end
        end
        for resource,amount in pairs(supplied) do
            if previous[resource]~=amount then bits(c,"BUILDING_WINGS_U_SUPPLY_"..resource.."_",amount) end
        end
        c:SetProperty("WingsUCitySupply",supplied)
        local haul=counts[cid] or 0
        if haul~=(c:GetProperty("WingsUHaul") or 0) then
            bits(c,"BUILDING_WINGS_U_HAUL_",haul)
            c:SetProperty("WingsUHaul",haul)
        end
        c:SetProperty("WingsUSealife",available)
    end
    for _,u in player:GetUnits():Members() do
        if GameInfo.Units[u:GetType()].Domain=="DOMAIN_SEA" then ships=ships+1 end
    end
    upkeep=ships*2+ports*5+decks
    player:SetProperty("WingsUBudget",{income=incoming,ships=ships,ports=ports,decks=decks,upkeep=upkeep})
    if pay then
        local stock=player:GetResources()
        local balance=stock:GetResourceAmount(oil)+incoming-upkeep
        stock:ChangeResourceAmount(oil,math.max(0,balance)-stock:GetResourceAmount(oil))
        -- Unpaid maintenance remains due so running an unfueled fleet is never free.
        local debt=(player:GetProperty("WingsUOilDebt") or 0)+math.max(0,-balance)
        local repayment=math.min(debt,math.max(0,balance),stock:GetResourceAmount(oil))
        if repayment>0 then stock:ChangeResourceAmount(oil,-repayment) end
        player:SetProperty("WingsUOilDebt",debt-repayment)
    end
end
-- An export contract follows the fishery through damage, repairs and changed borders.
local function refreshStation(x,y)
    local cached=Map.GetPlot(x,y)
    if not cached then return end
    local plot=Map.GetPlotByIndex(cached:GetIndex())
    local owner=plot:GetOwner()
    local foreign=plot:GetProperty("WingsUFisherOwner")
    if owner>=0 and isU(owner) and (whaling[plot:GetResourceType()] or sealife[plot:GetResourceType()] or foreign) then
        scan(Players[owner],false)
    end
    if foreign and foreign~=owner and Players[foreign] and Players[foreign]:IsAlive() then scan(Players[foreign],false) end
end
Events.ImprovementAddedToMap.Add(refreshStation)
Events.ImprovementRemovedFromMap.Add(refreshStation)
Events.ImprovementChanged.Add(refreshStation)

function WingsActionU(pid,key,args)
    if not isU(pid) then return false end
    local p=Players[pid]
    local unit=type(args.Unit)=="number" and p:GetUnits():FindID(args.Unit)
    local city=type(args.City)=="number" and p:GetCities():FindID(args.City)
    local ok=false
    if key=="uc.fish" then ok=maintainStation(p,unit)
    elseif key=="uc.port" then ok=foundPort(p,unit)
    elseif key=="uc.deck" then ok=buildDeck(city,args.Direction) end
    if ok then scan(p,false) end
    return ok
end
Events.CityProjectCompleted.Add(function(pid,cid,id,building,x,y,canceled)
    if canceled==true or canceled==1 or id~=project or not isU(pid) then return end
    local player=Players[pid]
    local c=player:GetCities():FindID(cid)
    if not c then return end
    scan(player,false)
    local count=c:GetProperty("WingsUProcessedSites") or 0
    if count<(c:GetProperty("WingsUSealife") or 0) then
        c:SetProperty("WingsUProcessedSites",count+1)
        scan(player,false)
    end
end)
local function pillage(plot)
    if plot and plot:IsWater() and not plot:IsCity() and active(plot) then ImprovementBuilder.SetImprovementPillaged(plot,true) end
end
local function closestPrey(unit)
    local nearest,rank,nearestDistance
    local origin=at(unit)
    for dx=-2,2 do
        for dy=-2,2 do
            local p=Map.GetPlotXYWithRangeCheck(origin:GetX(),origin:GetY(),dx,dy,2)
            if sea(p) and not p:IsCity() then
                local occupants=Map.GetUnitsAt(p)
                if occupants then
                    for victim in occupants:Units() do
                        local info=GameInfo.Units[victim:GetType()]
                        if victim:GetOwner()~=unit:GetOwner() and not victim:IsDead() and not victim:IsDelayedDeath()
                            and (info.Domain=="DOMAIN_SEA" or info.MakeTradeRoute==true or info.MakeTradeRoute==1) then
                            local d=distance(origin,p)
                            local priority=d*1000000+victim:GetOwner()*10000+victim:GetID()
                            if not rank or priority<rank then nearest,rank,nearestDistance=victim,priority,d end
                        end
                    end
                end
            end
        end
    end
    return nearest,nearestDistance
end
local function swim(unit,destination)
    UnitManager.PlaceUnit(unit,destination:GetX(),destination:GetY())
    pillage(at(unit))
end
local function whaleTurn(unit,whales)
    if unit:IsDelayedDeath() or unit:IsDead() then return end
    local origin=at(unit)
    pillage(origin)
    local prey,dist=closestPrey(unit)
    if prey then
        if dist==2 then
            local step
            for d=0,5 do
                local p=neighbor(origin,d)
                if ocean(p) and not p:IsCity() and p:GetUnitCount()==0 and distance(p,prey)<2 then step=p;break end
            end
            if not step then return end
            swim(unit,step)
        end
        -- A lunge uses this whale's activation. It cannot gain a second native barbarian attack.
        local target=GameInfo.Units[prey:GetType()]
        local resistance=math.max(0,target.Combat)
        local damage=math.max(10,math.min(90,math.floor(30*math.exp((unit:GetCombat()-resistance)/50))))
        if target.MakeTradeRoute==true or target.MakeTradeRoute==1 then damage=prey:GetMaxDamage() end
        if prey:GetDamage()+damage>=prey:GetMaxDamage() then Players[prey:GetOwner()]:GetUnits():Destroy(prey)
        else prey:ChangeDamage(damage) end
        UnitManager.FinishMoves(unit)
    else
        local best,score
        for d=0,5 do
            local p=neighbor(origin,d)
            if ocean(p) and not p:IsCity() and p:GetUnitCount()==0 then
                local spread=12
                for _,other in ipairs(whales) do
                    if other:GetID()~=unit:GetID() then spread=math.min(spread,distance(p,other)) end
                end
                local value=spread*3+(p:GetProperty("WingsUGreatLakes") and 2 or 0)+(active(p) and 8 or 0)
                    +Game.GetRandNum(5,"Wings whale drift")
                if not score or value>score then best,score=p,value end
            end
        end
        if best then swim(unit,best) end
        UnitManager.FinishMoves(unit)
    end
end
local function populationNear(plot)
    local population=0
    for _,player in ipairs(PlayerManager.GetAlive()) do
        for _,city in player:GetCities():Members() do
            if distance(city,plot)<=7 then population=population+city:GetPopulation() end
        end
    end
    return population
end
local function whaleSeason(barb,seedOnly)
    local turn=Game.GetCurrentGameTurn()
    if not seedOnly then
        if barb:GetProperty("WingsUWhaleSeason")==turn then return end
        barb:SetProperty("WingsUWhaleSeason",turn)
    end
    local whales={}
    for _,u in barb:GetUnits():Members() do if u:GetType()==whale then whales[#whales+1]=u end end
    table.sort(whales,function(a,b) return a:GetID()<b:GetID() end)
    if not seedOnly then
        for _,unit in ipairs(whales) do whaleTurn(unit,whales) end
    end
    for _,u in ipairs(PlayerManager.GetAliveMajors()) do
        local basin=u:GetProperty("WingsULakePlots")
        if isU(u:GetID()) and basin then
            local seed=u:GetProperty("WingsULakeSeed")
            local anchor=Map.GetPlotByIndex(seed)
            local population=populationNear(anchor)
            local cap=math.min(8,3+math.floor(population/7))
            local interval=math.max(3,11-math.floor(population/4))
            local nextTurn=u:GetProperty("WingsUNextWhale")
            local fielded=0
            for _,w in ipairs(whales) do if w:GetProperty("WingsUWhaleOrigin")==seed then fielded=fielded+1 end end
            if not nextTurn or turn>=nextTurn then
                local goal=nextTurn and math.min(cap,fielded+1) or math.min(3,cap)
                while fielded<goal do
                    local candidates={}
                    for _,idx in ipairs(basin) do
                        local p=Map.GetPlotByIndex(idx)
                        if ocean(p) and p:GetUnitCount()==0 and p:GetOwner()<0 and not p:IsCity() and distance(p,anchor)>=3 then
                            local far=true
                            for _,other in ipairs(whales) do if distance(p,other)<4 then far=false;break end end
                            if far then candidates[#candidates+1]=p end
                        end
                    end
                    if #candidates==0 then break end
                    local p=candidates[1+Game.GetRandNum(#candidates,"Wings whale spawning")]
                    local w=barb:GetUnits():Create(whale,p:GetX(),p:GetY())
                    if not w then break end
                    w:SetProperty("WingsUWhaleOrigin",seed)
                    Game:SetProperty("WingsUWhale_"..barb:GetID().."_"..w:GetID(),1)
                    whales[#whales+1]=w
                    fielded=fielded+1
                end
                u:SetProperty("WingsUNextWhale",turn+interval)
            end
        end
    end
end
-- Record a whale's identity before combat removes its unit object.
local function whaleIdKey(pid,uid) return "WingsUWhale_"..pid.."_"..uid end
Events.UnitAddedToMap.Add(function(pid,uid)
    local u=UnitManager.GetUnit(pid,uid)
    if u and u:GetType()==whale then Game:SetProperty(whaleIdKey(pid,uid),1) end
end)
Events.UnitKilledInCombat.Add(function(killedPlayer,killedUnit,killerPlayer)
    if type(killedPlayer)~="number" or type(killedUnit)~="number" or type(killerPlayer)~="number" then return end
    local key=whaleIdKey(killedPlayer,killedUnit)
    if Game:GetProperty(key) and Players[killerPlayer] then
        Game:SetProperty(key,nil)
        Players[killerPlayer]:GetResources():ChangeResourceAmount(oil,12)
    end
end)
GameEvents.OnUnitMoved.Add(function(pid,uid)
    local player=Players[pid]
    if not player then return end
    local unit=UnitManager.GetUnit(pid,uid)
    if not unit then return end
    if unit:GetType()==whale then pillage(at(unit))
    elseif isU(pid) and not player:IsHuman() and unit:GetType()==fisher then
        if maintainStation(player,unit) then scan(player,false) end
    end
end)
local function barbarianPlayer()
    -- PlayerTypes.BARBARIAN is a UI/configuration constant. Gameplay exposes the participating barbarian seats.
    for _,barb in ipairs(PlayerManager.GetAliveBarbarians()) do return barb end
    for _,player in ipairs(PlayerManager.GetAlive()) do if player:IsBarbarian() then return player end end
end
local function initialize()
    local hasLakes=false
    for _,p in ipairs(PlayerManager.GetAliveMajors()) do
        if isU(p:GetID()) then establishLakes(p);hasLakes=true end
    end
    local barb=hasLakes and barbarianPlayer()
    if barb then whaleSeason(barb,true) end
end
Events.LoadGameViewStateDone.Add(initialize)
GameEvents.OnGameTurnStarted.Add(initialize)
GameEvents.PlayerTurnStartComplete.Add(function(pid)
    local p=Players[pid]
    if not p then return end
    if p:IsBarbarian() then whaleSeason(p);return end
    if not isU(pid) then return end
    establishLakes(p)
    local turn=Game.GetCurrentGameTurn()
    if p:GetProperty("WingsUSettledTurn")==turn then return end
    p:SetProperty("WingsUSettledTurn",turn)
    if not p:IsHuman() then
        local budget=p:GetProperty("WingsUBudget")
        if not budget then scan(p,false);budget=p:GetProperty("WingsUBudget") end
        -- Check three turns of upkeep before committing to a larger fleet.
        local fuel=p:GetResources():GetResourceAmount(oil)-(p:GetProperty("WingsUOilDebt") or 0)
            +3*(budget.income-budget.upkeep)
        for _,c in p:GetCities():Members() do
            if fuel>=3 and isPort(c) then
                local developed=0
                for d=0,5 do
                    local site=neighbor(at(c),d)
                    if site and site:GetProperty("WingsUPortDeck") then developed=developed+1 end
                end
                if developed<math.min(6,c:GetPopulation()) then
                    for d=0,5 do if buildDeck(c,d) then fuel=fuel-3;break end end
                end
            end
        end
        local admirals={}
        for _,unit in p:GetUnits():Members() do
            if unit:GetType()==admiral then admirals[#admirals+1]=unit
            elseif unit:GetType()==fisher then maintainStation(p,unit) end
        end
        table.sort(admirals,function(a,b) return a:GetID()<b:GetID() end)
        for _,unit in ipairs(admirals) do
            if fuel>=15 and foundPort(p,unit) then fuel=fuel-15 end
        end
    end
    scan(p,true)
end)
