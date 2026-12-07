-- Gameplay context. All durable state lives on synchronized game objects.
local soldier = "UNIT_WINGS_GENETIC_SOLDIER"
local lord = "UNIT_WINGS_LORD_OF_FLIES"
local prince = "UNIT_WINGS_MAGGOT_PRINCE"
local moth = "UNIT_WINGS_MOTH_PRINCESS"
local packs = {"MAO","SI","WU","YOU","WEI"}
local packPrefix = "UNIT_WINGS_HEISHOU_"
local bolus = GameInfo.Resources.RESOURCE_WINGS_BOLUS.Index
local augment = GameInfo.Resources.RESOURCE_WINGS_AUGMENTATIONS.Index
local lab = GameInfo.Buildings.BUILDING_WINGS_BOLUS_LAB.Index
local plantation = GameInfo.Improvements.IMPROVEMENT_PLANTATION.Index
local plants = {}
local bonusPlantImprovements = {}
local plantIDs = {"BANANAS","CITRUS","COCOA","COFFEE","COTTON","DYES","INCENSE","OLIVES","RICE","SPICES","SUGAR","TEA","TOBACCO","WHEAT","WINE","CINNAMON","CLOVES","MAIZE"}
for _, name in ipairs(plantIDs) do
    local r = GameInfo.Resources["RESOURCE_" .. name]
    if r then
        plants[#plants+1] = r.Index
        if r.ResourceClassType == "RESOURCECLASS_BONUS" then bonusPlantImprovements[r.Index] = {} end
    end
end
for entry in GameInfo.Improvement_ValidResources() do
    local resource = GameInfo.Resources[entry.ResourceType]
    local improvement = GameInfo.Improvements[entry.ImprovementType]
    if resource and improvement and bonusPlantImprovements[resource.Index] then
        bonusPlantImprovements[resource.Index][improvement.Index] = true
    end
end

local function civ(pid, name)
    local cfg = PlayerConfigurations[pid]
    return cfg and cfg:GetCivilizationTypeName() == "CIVILIZATION_WINGS_" .. name
end

local function kind(u)
    return u and GameInfo.Units[u:GetType()].UnitType
end

local function branch(u)
    local id = kind(u)
    return id and id:match("^UNIT_WINGS_HEISHOU_(%u+)$")
end

local function turn() return Game.GetCurrentGameTurn() end
local function hasBit(value, bit) return math.floor(value / bit) % 2 == 1 end

local function setAbility(u, name, enabled)
    local ability = u:GetAbility()
    local id = "ABILITY_WINGS_" .. name
    local count = ability:GetAbilityCount(id)
    if enabled and count == 0 then ability:ChangeAbilityCount(id, 1)
    elseif not enabled and count > 0 then ability:ChangeAbilityCount(id, -count) end
end

local function eachNeighbor(x,y,visit)
    for direction=0,5 do
        local plot = Map.GetAdjacentPlot(x,y,direction)
        if plot then visit(plot) end
    end
end

local function eachUnit(plot, visit)
    local list = Map.GetUnitsAt(plot)
    if list then
        for u in list:Units() do visit(u) end
    end
end

local function spawn(pid, typeName, x, y)
    local info = GameInfo.Units[typeName]
    local center = Map.GetPlot(x,y)
    if not center then return nil end
    local candidates = {center}
    if info.Domain ~= "DOMAIN_AIR" then
        eachNeighbor(x,y,function(plot) candidates[#candidates+1] = plot end)
    end
    for _, plot in ipairs(candidates) do
        local available = info.Domain == "DOMAIN_AIR" or (not plot:IsWater() and not plot:IsImpassable())
        if plot:IsCity() and plot:GetOwner() ~= pid then available = false end
        eachUnit(plot,function(u)
            if not u:IsDelayedDeath() and not u:IsDead() then
                if u:GetOwner() ~= pid or GameInfo.Units[u:GetType()].FormationClass == info.FormationClass then available = false end
            end
        end)
        if available then
            local u = Players[pid]:GetUnits():Create(info.Index,plot:GetX(),plot:GetY())
            if u then return u end
        end
    end
end

local function syncTerritory(u, pack)
    local pid = u:GetOwner()
    local plot = Map.GetPlot(u:GetX(), u:GetY())
    if not plot then return end
    local home = plot:GetOwner() == pid
    local fast = pack == "MAO" or pack == "WU"
    setAbility(u,"HOME_1",home and not fast)
    setAbility(u,"HOME_2",home and fast)
    if pack == "MAO" then
        local hidden = home and u:GetProperty("WingsMaoRevealedTurn") ~= turn()
        if hidden then
            eachNeighbor(u:GetX(),u:GetY(),function(p)
                eachUnit(p,function(other)
                    if Players[pid]:GetDiplomacy():IsAtWarWith(other:GetOwner()) then hidden = false end
                end)
            end)
        end
        setAbility(u,"CLOAK",hidden)
    end
end

local function initialize(pid, uid)
    local u = UnitManager.GetUnit(pid,uid)
    if not u or u:GetProperty("WingsGHInitialized") then return end
    local id, pack = kind(u), branch(u)
    local copies = math.max(0, Players[pid]:GetResources():GetResourceAmount(bolus))
    local info = GameInfo.Units[u:GetType()]
    local hp = u:GetMaxDamage()
    if id == soldier then
        hp = math.floor(hp*0.92)
        u:SetMilitaryFormation(MilitaryFormationTypes.CORPS_FORMATION)
    elseif pack then
        if pack == "WU" then hp = hp + 8 end
        syncTerritory(u,pack)
        if pack == "WEI" then setAbility(u,"WALL",true) end
    elseif id == lord or id == moth then
        setAbility(u,"DOUBLE",true)
    elseif id == prince then
        hp = 10
        u:SetProperty("WingsMatures",turn()+2)
    end
    if id ~= prince and (info.Combat > 0 or info.RangedCombat > 0 or info.Bombard > 0) then hp = hp+4*copies end
    -- Firaxis PiratesScenario_PropKeys identifies this as a GameCore integer.
    -- Gathering Storm uses it for the unit's maximum damage and lethal threshold.
    -- Snapshot the training bonus once so a later trade does not change the unit.
    if hp ~= u:GetMaxDamage() then u:SetProperty("MaxHitPoints",math.floor(hp)) end
    u:SetProperty("WingsGHInitialized",1)
end

local function cityBranch(city)
    local pack = city:GetProperty("WingsPackBranch")
    if not pack then
        pack = packs[1 + Map.GetPlot(city:GetX(),city:GetY()):GetIndex() % #packs]
        city:SetProperty("WingsPackBranch",pack)
    end
    return pack
end

local function countPack(pid, city, excluded)
    local count = 0
    local home = Map.GetPlot(city:GetX(),city:GetY()):GetIndex()
    for _,u in Players[pid]:GetUnits():Members() do
        if u:GetID() ~= excluded and branch(u) and u:GetProperty("WingsPackHome") == home then count=count+1 end
    end
    return count
end

local function price(pid) return 80 + 40 * Players[pid]:GetEra() end

local function syncPackSchool(pid, city, excluded)
    local pack = cityBranch(city)
    local locked = city:GetProperty("WingsPackLocked") or city:GetProperty("WingsBranchChosen")
    local open = (locked or not Players[pid]:IsHuman()) and countPack(pid,city,excluded) < 2
    local buildings = city:GetBuildings()
    for _,name in ipairs(packs) do
        local index = GameInfo.Buildings["BUILDING_WINGS_HEISHOU_"..name.."_SCHOOL"].Index
        if open and name == pack then
            if not buildings:HasBuilding(index) then city:GetBuildQueue():CreateBuilding(index) end
        elseif buildings:HasBuilding(index) then
            buildings:RemoveBuilding(index)
        end
    end
end

local function trainedPack(pid, uid)
    initialize(pid,uid)
    local u = UnitManager.GetUnit(pid,uid)
    if not civ(pid,"H") or not branch(u) or u:GetProperty("WingsPackHome") then return end
    local homeID = u.GetHomeCityID and u:GetHomeCityID()
    local city = type(homeID)=="number" and Players[pid]:GetCities():FindID(homeID)
    if not city or cityBranch(city)~=branch(u) then
        local plot = Map.GetPlot(u:GetX(),u:GetY())
        city = plot and Cities.GetPlotPurchaseCity(plot)
    end
    if city and city:GetOwner()==pid and cityBranch(city)==branch(u) then
        u:SetProperty("WingsPackHome",Map.GetPlot(city:GetX(),city:GetY()):GetIndex())
        city:SetProperty("WingsPackLocked",1)
        syncPackSchool(pid,city)
    end
end

local function commission(pid,u)
    local home = u:GetProperty("WingsPackHome")
    local plot = Map.GetPlot(u:GetX(),u:GetY())
    local civics = Players[pid]:GetCulture()
    local treasury = Players[pid]:GetTreasury()
    local cost = price(pid)
    if not home or not plot or plot:GetOwner() ~= pid or not civics:HasCivic(GameInfo.Civics.CIVIC_NATIONALISM.Index) then return end
    if u:GetMilitaryFormation() ~= MilitaryFormationTypes.STANDARD_FORMATION or treasury:GetGoldBalance() < cost then return end
    treasury:ChangeGoldBalance(-cost)
    u:SetMilitaryFormation(MilitaryFormationTypes.CORPS_FORMATION)
end

local function chooseMutation(u, choice)
    if u:GetProperty("WingsMutation") or (choice ~= "CARAPACE" and choice ~= "MOLT") then return end
    u:SetProperty("WingsMutation",choice)
    if choice == "CARAPACE" then setAbility(u,"CARAPACE",true) end
end

function WingsActionGH(pid,key,args)
    if type(args) ~= "table" or not Players[pid] then return end
    local u = type(args.Unit) == "number" and UnitManager.GetUnit(pid,args.Unit) or nil
    local city = type(args.City) == "number" and Players[pid]:GetCities():FindID(args.City) or nil
    if key == "GH_MUTATE" and civ(pid,"G") and kind(u) == soldier then
        chooseMutation(u,args.Choice)
    elseif civ(pid,"H") then
        if key == "GH_BRANCH" and city and not city:GetProperty("WingsPackLocked") and not city:GetProperty("WingsBranchChosen") then
            for _,name in ipairs(packs) do
                if args.Choice == name then city:SetProperty("WingsPackBranch",name); city:SetProperty("WingsBranchChosen",1); syncPackSchool(pid,city); return end
            end
        elseif key == "GH_CORPS" and branch(u) then commission(pid,u)
        elseif key == "GH_CLOAK" and branch(u) == "SI" and u:GetMovesRemaining() >= 1 and u:GetProperty("WingsSiCloaked") ~= turn() then
            u:ChangeMovesRemaining(-1)
            setAbility(u,"CLOAK",true)
            u:SetProperty("WingsSiCloaked",turn())
        end
    end
end

local function matchesCombatUnit(id, unit)
    return id and id.type == ComponentType.UNIT and id.player == unit:GetOwner() and id.id == unit:GetID()
end

local function scatter(result)
    local attack = result[CombatResultParameters.ATTACKER]
    local attacker = attack and attack[CombatResultParameters.ID]
    if not attacker or attacker.type ~= ComponentType.UNIT or branch(UnitManager.GetUnit(attacker.player,attacker.id)) ~= "YOU" then return end
    -- A victorious pack may already occupy the defender's tile when combat resolves.
    local origin = attack[CombatResultParameters.LOCATION]
    local defense = result[CombatResultParameters.DEFENDER]
    local primary = defense and defense[CombatResultParameters.ID]
    local targets = {}
    eachNeighbor(origin.x,origin.y,function(p)
        eachUnit(p,function(u)
            if not matchesCombatUnit(primary,u) and not matchesCombatUnit(attacker,u) then
                targets[#targets+1] = u
            end
        end)
    end)
    for _,u in ipairs(targets) do
        if not u:IsDead() and not u:IsDelayedDeath() then u:ChangeDamage(20) end
    end
end

local function checkMetamorphosis(u)
    if kind(u) ~= lord or not (u:IsDead() or u:IsDelayedDeath() or u:GetDamage() >= u:GetMaxDamage()) or u:GetProperty("WingsShed") then return end
    u:SetProperty("WingsShed",1)
    local survivor = spawn(u:GetOwner(),prince,u:GetX(),u:GetY())
    if survivor then initialize(u:GetOwner(),survivor:GetID()) end
end

local function combat(ap,au,dp,du)
    local a = ap and ap >= 0 and au and au >= 0 and UnitManager.GetUnit(ap,au) or nil
    local d = dp and dp >= 0 and du and du >= 0 and UnitManager.GetUnit(dp,du) or nil
    checkMetamorphosis(a)
    checkMetamorphosis(d)
    if not a then return end
    local pack = branch(a)
    if pack == "MAO" then
        a:SetProperty("WingsMaoRevealedTurn",turn())
        setAbility(a,"CLOAK",false)
    elseif pack == "SI" then
        setAbility(a,"CLOAK",false)
        if d and not d:IsDead() and not d:IsDelayedDeath() then
            d:SetProperty("WingsPoisonTicks",3)
        end
    end
end

local function moved(pid,uid)
    local u = UnitManager.GetUnit(pid,uid)
    if not u then return end
    local b = branch(u)
    if b then syncTerritory(u,b) end
    -- Stealth itself uses Firaxis' adjacent-unit detection. Refresh the explicit
    -- home-territory exception when an enemy approaches or leaves.
    local plot = Map.GetPlot(u:GetX(),u:GetY())
    if not plot then return end
    local previous = u:GetProperty("WingsGHLastPlot")
    local function inspectRing(p)
        eachNeighbor(p:GetX(),p:GetY(),function(neighbor)
            eachUnit(neighbor,function(other) if branch(other) == "MAO" then syncTerritory(other,"MAO") end end)
        end)
    end
    if previous then local last = Map.GetPlotByIndex(previous); if last then inspectRing(last) end end
    inspectRing(plot)
    u:SetProperty("WingsGHLastPlot",plot:GetIndex())
end

local function markCity(city, family, value)
    value = math.min(1023, math.max(0,math.floor(value)))
    local key = "WingsMarker"..family
    local previous = city:GetProperty(key) or 0
    if previous == value then return end
    local buildings = city:GetBuildings()
    for _,bit in ipairs({1,2,4,8,16,32,64,128,256,512}) do
        local id = GameInfo.Buildings["BUILDING_WINGS_GH_"..family.."_"..bit].Index
        local wanted = hasBit(value,bit)
        if wanted and not buildings:HasBuilding(id) then city:GetBuildQueue():CreateBuilding(id)
        elseif not wanted and buildings:HasBuilding(id) then buildings:RemoveBuilding(id) end
    end
    city:SetProperty(key,value)
end

local function updatePlot(plot)
    local active = plot:GetImprovementType() == plantation and not plot:IsImprovementPillaged()
    if not active and not plot:GetProperty("WingsWasPlantation") then return end
    for y in GameInfo.Yields() do
        local key = "WINGS_H_"..y.YieldType
        local previous = plot:GetProperty(key) or 0
        local amount = 0
        if active then
            -- Only integral tile yields exist. Alternate the half-yield between turns.
            local base = math.max(0,plot:GetYield(y.Index) - previous)
            amount = math.min(255,math.floor((3*base + (turn()%2))/2))
        end
        if previous ~= amount then
            for _,bit in ipairs({1,2,4,8,16,32,64,128}) do
                if hasBit(previous,bit) ~= hasBit(amount,bit) then
                    plot:SetProperty(key.."_"..bit,hasBit(amount,bit) and 1 or 0)
                end
            end
            plot:SetProperty(key,amount)
        end
    end
    plot:SetProperty("WingsWasPlantation",active and 1 or nil)
end

local function connectedPlots(pid,capital)
    local first = Map.GetPlot(capital:GetX(),capital:GetY())
    local seen = {[first:GetIndex()] = true}
    local queue = {first}
    local i = 1
    while i <= #queue do
        local current = queue[i]
        eachNeighbor(current:GetX(),current:GetY(),function(other)
            local n = other:GetIndex()
            if not seen[n] and other:GetOwner() == pid then seen[n]=true; queue[#queue+1]=other end
        end)
        i=i+1
    end
    return seen
end

local function updateCities(pid)
    local player, cities = Players[pid], {}
    for _,c in player:GetCities():Members() do cities[#cities+1]=c end
    if #cities == 0 then return end
    table.sort(cities,function(a,b) return a:GetID()<b:GetID() end)
    local resources = player:GetResources()
    local h, plantCount, supplier = civ(pid,"H"), 0, nil
    local capital = player:GetCities():GetCapitalCity()
    local connected = h and capital and connectedPlots(pid,capital)
    local continent = capital and Map.GetPlot(capital:GetX(),capital:GetY()):GetContinentType()
    if h then
        local held = {}
        for _,idx in ipairs(plants) do
            if resources:GetResourceAmount(idx)>0 then held[idx]=true end
        end
        -- Bonus crops can be harvested on a map without ever entering a native stockpile.
        for _,city in ipairs(cities) do
            for _,plot in ipairs(city:GetOwnedPlots()) do
                local idx=plot:GetResourceType()
                local valid=bonusPlantImprovements[idx]
                if valid and (plot:IsCity() or (valid[plot:GetImprovementType()] and not plot:IsImprovementPillaged())) then held[idx]=true end
            end
        end
        for _ in pairs(held) do plantCount=plantCount+1 end
        for _,city in ipairs(cities) do
            local buildings = city:GetBuildings()
            if buildings:HasBuilding(lab) and not buildings:IsPillaged(lab) then supplier=city:GetID(); break end
        end
    end
    -- Put the additional tradeable stock in one working lab. Remove any previous
    -- lab's marker first if the supplier changes hands or gets pillaged.
    for _,c in ipairs(cities) do if c:GetID() ~= supplier then markCity(c,"PRODUCT",0) end end
    if supplier then markCity(player:GetCities():FindID(supplier),"PRODUCT",plantCount) end
    local stock = math.max(0,resources:GetResourceAmount(bolus))
    local aug = math.max(0,resources:GetResourceAmount(augment))
    for i,c in ipairs(cities) do
        markCity(c,"AUG",aug)
        markCity(c,"PLANT",plantCount)
        markCity(c,"BOLUS",math.floor(stock/#cities) + (i<=stock%#cities and 1 or 0))
        if h then
            syncPackSchool(pid,c)
            for _,owned in pairs(c:GetOwnedPlots()) do updatePlot(owned) end
            local plot = Map.GetPlot(c:GetX(),c:GetY())
            if connected and not connected[plot:GetIndex()] then
                local identity = c.GetCulturalIdentity and c:GetCulturalIdentity()
                local rate = identity and identity:GetLoyaltyPerTurn()
                if not rate and ExposedMembers.WingsGHReadLoyaltyRate then rate = ExposedMembers.WingsGHReadLoyaltyRate(pid,c:GetID()) end
                local multiple = plot:GetContinentType() == continent and 4 or 7
                if rate and rate < 0 then c:ChangeLoyalty(rate*(multiple-1)) end
            end
        end
    end
end

local function deliver(pid,city,typeName)
    local u = spawn(pid,typeName,city:GetX(),city:GetY())
    if u then initialize(pid,u:GetID()); return true end
    return false
end

local function project(pid,cid,index,building,x,y,canceled)
    if canceled == true or canceled == 1 or not civ(pid,"G") then return end
    local info = GameInfo.Projects[index]
    if not info then return end
    local which = ({PROJECT_WINGS_LORD_OF_FLIES=lord,PROJECT_WINGS_MOTH_PRINCESS=moth})[info.ProjectType]
    if which then
        local city = Players[pid]:GetCities():FindID(cid)
        if city and not deliver(pid,city,which) then Players[pid]:SetProperty("WingsPending"..which,cid) end
    end
end

local function onTurn(pid)
    local p = Players[pid]
    if not p or p:GetProperty("WingsGHTurn")==turn() then return end
    p:SetProperty("WingsGHTurn",turn())
    updateCities(pid)
    if civ(pid,"G") then
        for _,typeName in ipairs({lord,moth}) do
            local cid = p:GetProperty("WingsPending"..typeName)
            local city = cid and (p:GetCities():FindID(cid) or p:GetCities():GetCapitalCity())
            if city and deliver(pid,city,typeName) then p:SetProperty("WingsPending"..typeName,nil) end
        end
    end
    local ids = {}
    for _,u in p:GetUnits():Members() do ids[#ids+1]=u:GetID() end
    for _,uid in ipairs(ids) do
        local u = UnitManager.GetUnit(pid,uid)
        if u then
            local id, pack = kind(u),branch(u)
            if (pack or id == soldier or id == lord or id == prince or id == moth) and not u:GetProperty("WingsGHInitialized") then initialize(pid,uid) end
            if id == soldier then
                if not p:IsHuman() then chooseMutation(u,(uid%2==0) and "MOLT" or "CARAPACE") end
                if u:GetProperty("WingsMutation")=="MOLT" and u:GetDamage()>0 then u:ChangeDamage(-math.min(8,u:GetDamage())) end
            elseif pack then
                if not u:GetProperty("WingsPackHome") then trainedPack(pid,uid) end
                syncTerritory(u,pack)
                if pack=="SI" and u:GetProperty("WingsSiCloaked") ~= turn() then
                    setAbility(u,"CLOAK",false)
                    if not p:IsHuman() and u:GetMovesRemaining()>1 then WingsActionGH(pid,"GH_CLOAK",{Unit=uid}) end
                end
                if not p:IsHuman() and p:GetTreasury():GetGoldBalance()>=2*price(pid) then commission(pid,u) end
            end
            local ticks = u:GetProperty("WingsPoisonTicks") or 0
            if ticks>0 then
                u:SetProperty("WingsPoisonTicks",ticks-1)
                u:ChangeDamage(math.max(1,math.floor(u:GetMaxDamage()*0.03+0.5)))
            end
            if id==prince and not u:IsDead() and not u:IsDelayedDeath() and turn()>=(u:GetProperty("WingsMatures") or math.huge) then
                local reborn = spawn(pid,lord,u:GetX(),u:GetY())
                if reborn then initialize(pid,reborn:GetID()); p:GetUnits():Destroy(u) end
            end
        end
    end
end

GameEvents.UnitCreated.Add(trainedPack)
Events.UnitAddedToMap.Add(function(pid,uid)
    if civ(pid,"H") and branch(UnitManager.GetUnit(pid,uid)) then trainedPack(pid,uid) end
end)
GameEvents.OnUnitMoved.Add(moved)
GameEvents.OnCombatOccurred.Add(combat)
Events.Combat.Add(scatter)
GameEvents.PlayerTurnStartComplete.Add(onTurn)
Events.CityProjectCompleted.Add(project)
Events.CityInitialized.Add(function(pid,cid)
    if civ(pid,"H") then local c=Players[pid]:GetCities():FindID(cid); if c then syncPackSchool(pid,c) end end
end)

Events.UnitRemovedFromMap.Add(function(pid,uid)
    if civ(pid,"H") and Players[pid] then
        for _,city in Players[pid]:GetCities():Members() do syncPackSchool(pid,city,uid) end
    end
end)

Events.LoadGameViewStateDone.Add(function()
    for _,player in ipairs(PlayerManager.GetAliveMajors()) do
        local pid=player:GetID()
        if civ(pid,"H") then
            for _,city in player:GetCities():Members() do syncPackSchool(pid,city) end
        end
    end
end)
