include("WingsNestRules")
local n=WingsNest
local civic=GameInfo.Civics.CIVIC_URBANIZATION.Index
local function marker(city,key,on)
    local id=GameInfo.Buildings["BUILDING_WINGS_NEST_"..key].Index
    local buildings=city:GetBuildings()
    if buildings:HasBuilding(id)==on then
        if not on or not buildings:IsPillaged(id) then return end
        buildings:RemoveBuilding(id)
    end
    if on then city:GetBuildQueue():CreateBuilding(id) else city:GetBuildings():RemoveBuilding(id) end
end
local function amountMarkers(city,kind,amount,maxBit)
    for k=0,maxBit do
        local bit=2^k
        marker(city,kind.."_"..string.format("%d",bit),math.floor(amount/bit)%2==1)
    end
end
local function sync(city)
    local pid=city:GetOwner()
    if not Players[pid]:GetCulture():HasCivic(civic) and not city:GetProperty("WingsHasNests")
        and not city:GetDistricts():HasDistrict(n.district) then return 0,{} end
    local level=n.level(city)
    local count,sites,gold,prod,housing=0,{},0,0,0
    for _,plot in ipairs(n.plots(city)) do
        if n.active(plot) then
            local g,p,h=n.yields(n.ring(city,plot),level)
            count,gold,prod,housing=count+1,gold+g,prod+p,housing+h-2
        elseif n.site(city,plot) then sites[#sites+1]=plot end
    end
    local previously=city:GetProperty("WingsHasNests")
    city:SetProperty("WingsHasNests",count>0 and true or nil)
    if previously and count==0 and WingsRefreshRations then WingsRefreshRations(pid) end
    marker(city,"WORKFORCE",count>0)
    amountMarkers(city,"POWER",count,8)
    amountMarkers(city,"GOLD",gold,8)
    amountMarkers(city,"PRODUCTION",prod,8)
    amountMarkers(city,"HOUSING",housing,8)
    marker(city,"SITE",#sites>0 and city:GetProperty("WingsNestPermit")~=city:GetOwner()
        and Players[city:GetOwner()]:GetCulture():HasCivic(civic))
    return count,sites
end

local function commerce(pid)
    local player=Players[pid]
    if not player or not player:IsMajor() then return end
    local centers={EXPORT={},STOCK={}}
    local cities={}
    for _,city in player:GetCities():Members() do
        local logistics=n.center(city,"LOGISTICS")
        local business=n.center(city,"BUSINESS")
        if logistics or business or city:GetProperty("WingsNestCommerce") then cities[#cities+1]=city end
        if (logistics or business) and city:GetProperty("WingsHasNests") and n.powered(city) then
            local list=logistics and centers.EXPORT or centers.STOCK
            list[#list+1]=city:GetID()
        end
    end
    if #cities==0 then return end
    local exports,held=0,0
    if #centers.EXPORT+#centers.STOCK>0 then
        exports,held=n.commerceStock(pid,#centers.STOCK>0)
    end
    local allocations={EXPORT={},STOCK={}}
    for _,kind in ipairs({"EXPORT","STOCK"}) do
        local list=centers[kind]
        table.sort(list)
        if #list>0 then
            local copies=math.min(kind=="EXPORT" and exports or held,4*#list)
            for i,cid in ipairs(list) do
                allocations[kind][cid]=math.floor(copies/#list)+(i<=copies%#list and 1 or 0)
            end
        end
    end
    for _,city in ipairs(cities) do
        local cid=city:GetID()
        local exported=allocations.EXPORT[cid] or 0
        local retained=allocations.STOCK[cid] or 0
        amountMarkers(city,"EXPORT",exported,2)
        amountMarkers(city,"STOCK",retained,2)
        city:SetProperty("WingsNestCommerce",exported+retained>0 and exported+retained or nil)
    end
end
local function place(city,site)
    if city:GetProperty("WingsNestPermit")~=city:GetOwner() then return false end
    -- Membership in this city's purchased plots matters when two cities touch.
    for _,plot in ipairs(n.plots(city)) do
        if plot:GetIndex()==site and n.site(city,plot) then
            city:GetBuildQueue():CreateIncompleteDistrict(n.district,site,100)
            if plot:GetDistrictType()~=n.district then return false end
            city:SetProperty("WingsNestPermit",nil)
            city:SetProperty("WingsNestPlan",nil)
            sync(city)
            commerce(city:GetOwner())
            return true
        end
    end
    return false
end
local function finishPermit(city,sites)
    local plan=city:GetProperty("WingsNestPlan")
    local preferred=plan and plan.owner==city:GetOwner() and plan.plot
    table.sort(sites,function(a,b)
        local ai,bi=a:GetIndex(),b:GetIndex()
        if (ai==preferred)~=(bi==preferred) then return ai==preferred end
        local ar,br=n.ring(city,a),n.ring(city,b)
        return ar==br and ai<bi or ar<br
    end)
    for _,plot in ipairs(sites) do
        if place(city,plot:GetIndex()) then return end
    end
end
local function hire(city)
    local pid=city:GetOwner()
    local treasury=Players[pid]:GetTreasury()
    local fee=n.fee(pid)
    if n.contract(city) or treasury:GetGoldBalance()<fee or sync(city)<3 then return end
    local center=Map.GetPlot(city:GetX(),city:GetY())
    local plots={center}
    for dir=0,5 do
        local p=Map.GetAdjacentPlot(center:GetX(),center:GetY(),dir)
        if p and p:GetOwner()==pid and not p:IsWater() and not p:IsImpassable() then plots[#plots+1]=p end
    end
    for _,plot in ipairs(plots) do
        local free=true
        local occupants=Map.GetUnitsAt(plot)
        if occupants then
            for occupant in occupants:Units() do
                if occupant:GetOwner()~=pid or GameInfo.Units[occupant:GetType()].FormationClass=="FORMATION_CLASS_LAND_COMBAT" then free=false end
            end
        end
        if free then
            local u=UnitManager.InitUnit(pid,"UNIT_WINGS_FIXER",plot:GetX(),plot:GetY())
            if u then
                u:SetProperty("WingsFixerExpires",Game.GetCurrentGameTurn()+6)
                u:SetProperty("WingsFixerHome",city:GetID())
                city:SetProperty("WingsNestFixer",u:GetID())
                treasury:ChangeGoldBalance(-fee)
                return
            end
        end
    end
end
function WingsNestOrder(pid,key,args)
    local city=type(args.cityID)=="number" and Players[pid]:GetCities():FindID(args.cityID)
    if not city then return end
    if key=="ns.place" then place(city,args.plot)
    elseif key=="ns.plan" and Players[pid]:GetCulture():HasCivic(civic) then
        for _,plot in ipairs(n.plots(city)) do
            if plot:GetIndex()==args.plot and n.site(city,plot) then
                city:SetProperty("WingsNestPlan",{owner=pid,plot=args.plot})
                break
            end
        end
    elseif key=="ns.hire" then hire(city) end
end
local function refreshPlayer(pid,allowAI)
    local p=Players[pid]
    if not p or not p:IsAlive() or not p:IsMajor() then return end
    local turn=Game.GetCurrentGameTurn()
    local expired={}
    for _,unit in p:GetUnits():Members() do
        if unit:GetType()==n.fixer and (unit:GetProperty("WingsFixerExpires") or turn)<=turn then expired[#expired+1]=unit end
    end
    for _,unit in ipairs(expired) do UnitManager.Kill(unit) end
    for _,city in p:GetCities():Members() do
        if city:GetProperty("WingsNestPermit")~=nil and city:GetProperty("WingsNestPermit")~=pid then city:SetProperty("WingsNestPermit",nil) end
        local count,sites=sync(city)
        if city:GetProperty("WingsNestPermit")==pid then
            finishPermit(city,sites)
        elseif allowAI and not p:IsHuman() then
            if count>=3 and p:GetTreasury():GetGoldBalance()>=2*n.fee(pid) then
                for _,other in ipairs(PlayerManager.GetAliveIDs()) do
                    if other~=pid and Players[other]:IsMajor() and p:GetDiplomacy():IsAtWarWith(other) then hire(city);break end
                end
            end
        end
    end
    commerce(pid)
end
Events.CityProjectCompleted.Add(function(pid,cid,project,building,x,y,canceled)
    if canceled==true or canceled==1 then return end
    local p=Players[pid]
    local city=p and p:GetCities():FindID(cid)
    if not city then return end
    if project==n.project then
        city:SetProperty("WingsNestPermit",pid)
        local _,sites=sync(city)
        finishPermit(city,sites)
        return
    elseif (project==GameInfo.Projects.PROJECT_WINGS_LORD_OF_FLIES.Index or project==GameInfo.Projects.PROJECT_WINGS_MOTH_PRINCESS.Index) and PlayerConfigurations[pid]:GetCivilizationTypeName()=="CIVILIZATION_WINGS_G" then
        p:SetProperty("WingsNestDecisive",1)
    elseif project==GameInfo.Projects.PROJECT_WINGS_CLONE_MATERIAL.Index and PlayerConfigurations[pid]:GetCivilizationTypeName()=="CIVILIZATION_WINGS_R" then
        city:SetProperty("WingsNestCloneOwner",pid)
    else return end
    sync(city)
end)
GameEvents.PlayerTurnStartComplete.Add(function(pid) refreshPlayer(pid,true) end)
Events.LoadGameViewStateDone.Add(function()
    for _,pid in ipairs(PlayerManager.GetAliveIDs()) do refreshPlayer(pid,false) end
end)
Events.CivicCompleted.Add(function(pid,id) if id==civic then refreshPlayer(pid,false) end end)

local function refreshCity(pid,cid)
    local p=Players[pid]
    if p and p:IsMajor() then
        local city=p:GetCities():FindID(cid)
        if city then
            sync(city)
            commerce(pid)
        end
    end
end
Events.CityInitialized.Add(refreshCity)
Events.DistrictPillaged.Add(function(pid,did,cid) refreshCity(pid,cid) end)
Events.CityPowerChanged.Add(refreshCity)
Events.BuildingChanged.Add(function(x,y,index,pid,cid)
    local b=GameInfo.Buildings[index]
    if b and b.PrereqDistrict=="DISTRICT_WINGS_NEST" then refreshCity(pid,cid) end
end)
GameEvents.BuildingPillageStateChanged.Add(function(pid,cid,index)
    local b=GameInfo.Buildings[index]
    if b and b.PrereqDistrict=="DISTRICT_WINGS_NEST" then refreshCity(pid,cid) end
end)
Events.DiplomacyDealEnacted.Add(function()
    for _,pid in ipairs(PlayerManager.GetAliveIDs()) do commerce(pid) end
end)
Events.PlayerResourceChanged.Add(function(pid,index)
    local row=GameInfo.Resources[index]
    if row and row.ResourceClassType=="RESOURCECLASS_LUXURY" then commerce(pid) end
end)
Events.CityRemovedFromMap.Add(function(pid) commerce(pid) end)
