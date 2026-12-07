-- Run from the project root with Lua 5.3. Raw grants deliberately bypass engine clipping.
local callbacks = {}
Events = setmetatable({}, {__index=function(_, name)
    return {Add=function(fn) callbacks[name]=fn end}
end})
GameEvents=Events
local serial=0
GameInfo=setmetatable({}, {__index=function(db,name)
    local rows=setmetatable({}, {__index=function(t,k)
        serial=serial+1
        local row={Index=serial}
        rawset(t,k,row)
        return row
    end})
    rawset(db,name,rows)
    return rows
end})
dofile("WingsOfTheCity/Scripts/KN.lua")
local function resource(name) return GameInfo.Resources["RESOURCE_WINGS_"..name].Index end
local solution,training,batter,suffering=resource("SOLUTION"),resource("TRAINING"),resource("BATTER"),resource("SUFFERING")
local cap={[solution]=12,[training]=6}
local turn=0
Game={GetCurrentGameTurn=function() return turn end}
Players,PlayerConfigurations={},{}
local function fixture(pid,wing)
    local amounts,props,cities={},{},{}
    local resources={
        GetResourceAmount=function(_,k) return amounts[k] or 0 end,
        GetResourceStockpileCap=function(_,k) return cap[k] or 999 end,
        ChangeResourceAmount=function(_,k,delta)
            amounts[k]=(amounts[k] or 0)+delta
            callbacks.PlayerResourceChanged(pid,k)
        end
    }
    local player={
        GetID=function() return pid end, IsAlive=function() return true end, IsHuman=function() return true end,
        GetUnits=function() return {Members=function() return ipairs({}) end} end,
        IsBarbarian=function() return false end, GetResources=function() return resources end,
        GetProperty=function(_,k) return props[k] end, SetProperty=function(_,k,v) props[k]=v end,
        GetTechs=function() return {HasTech=function() return true end} end,
        GetCities=function() return {
            FindID=function(_,id) return cities[id] end,
            GetCapitalCity=function() return cities[1] end,
            Members=function() return pairs(cities) end
        } end
    }
    Players[pid]=player
    PlayerConfigurations[pid]={GetCivilizationTypeName=function() return "CIVILIZATION_WINGS_"..wing end}
    local function addHome(id)
        local properties={}
        cities[id]={
            GetOriginalOwner=function()return pid end,GetPopulation=function()return 1 end,
            GetProperty=function(_,k)return properties[k]end,SetProperty=function(_,k,v)properties[k]=v end,
            GetBuildings=function()return {HasBuilding=function()return true end,IsPillaged=function()return false end}end
        }
    end
    return player,amounts,props,addHome
end
local k,ks,kp,home=fixture(0,"K")
local n,ns=fixture(1,"N")
local buyer,stock=fixture(2,"G")
PlayerManager={GetAliveIDs=function()return {0,1,2}end}
stock[training]=28
callbacks.LoadGameViewStateDone()
assert(stock[training]==28)
buyer:GetResources():ChangeResourceAmount(training,-7)
buyer:GetResources():ChangeResourceAmount(training,2)
callbacks.LoadGameViewStateDone()
assert(stock[training]==21,"legacy allowance must ratchet down across purchases and reloads")
buyer:GetResources():ChangeResourceAmount(training,-18)
buyer:GetResources():ChangeResourceAmount(training,14)
assert(stock[training]==6,"a spent legacy surplus cannot refill")
local function produce(id)
    callbacks.CityInitialized(0,id)
end
home(1);home(2);home(3)
ks[solution]=10;ks[suffering]=4
produce(1)
assert(ks[solution]==11 and kp.WingsKNHalf_SOLUTION==1)
local project=GameInfo.Projects.PROJECT_WINGS_REFINE_SUFFERING.Index
callbacks.CityProjectCompleted(0,1,project,nil,nil,nil,false)
assert(ks[suffering]==4 and ks[solution]==11,"half a slot cannot accept a whole refined dose")
produce(1)
assert(ks[solution]==11 and kp.WingsKNHalf_SOLUTION==1,"duplicate city settlement")
produce(2);produce(3)
assert(ks[solution]==12 and kp.WingsKNHalf_SOLUTION==0)
for t=1,50 do turn=t;produce(1);produce(2);produce(3) end
assert(ks[solution]==12 and kp.WingsKNHalf_SOLUTION==0,"blocked production must not bank")
k:GetResources():ChangeResourceAmount(solution,-2)
callbacks.CityProjectCompleted(0,1,project,nil,nil,nil,false)
assert(ks[solution]==11 and ks[suffering]==2)
turn=51;produce(1)
assert(ks[solution]==12 and kp.WingsKNHalf_SOLUTION==0)
-- Manufacturing is affordable here on every iteration.
ns[batter]=100
for i=1,25 do WingsActionKN(1,"kn.training",{}) end
assert(ns[training]==6 and ns[batter]==82)
n:GetResources():ChangeResourceAmount(training,-1)
assert(WingsActionKN(1,"kn.training",{}) and ns[batter]==79)
assert(not WingsCanStoreDelivery(n,"RESOURCE_WINGS_TRAINING",1))
assert(WingsCanStoreDelivery(n,"GOLD",9999))
cap[training]=16
assert(WingsCanStoreDelivery(n,"RESOURCE_WINGS_TRAINING",10))
assert(not WingsCanStoreDelivery(n,"RESOURCE_WINGS_TRAINING",11))
assert(WingsActionKN(1,"kn.training",{}) and ns[training]==7 and ns[batter]==76)
buyer:GetResources():ChangeResourceAmount(training,40)
assert(stock[training]==16,"imports must use the same expanded limit")
cap[training]=6
callbacks.LoadGameViewStateDone()
assert(stock[training]==6 and ns[training]==6,"capacity loss must not create a legacy reserve")
ks[solution]=11;kp.WingsKNHalf_SOLUTION=1
k:GetResources():ChangeResourceAmount(solution,1)
assert(ks[solution]==12 and kp.WingsKNHalf_SOLUTION==0,"import filling the last slot clears partial output")
print("Stockpiles passed saturation, multi-Home settlement, crafting costs, imports, infrastructure changes and old-save drawdown.")

ExposedMembers={}
Locale={Lookup=function(tag,...) return tag,... end}
dofile("WingsOfTheCity/UI/WingsPanelKN.lua")
local function operations(pid,city)
    local entries={}
    WingsPanelKN(function(label,order) entries[order or label]=true end,pid,city,nil)
    return entries
end
local selectedCity={GetOwner=function()return 1 end,GetID=function()return 1 end}
assert(not operations(1,selectedCity)["kn.training"])
n:GetResources():ChangeResourceAmount(training,-1)
assert(operations(1,selectedCity)["kn.training"])
assert(operations(2,nil).LOC_WINGS_KN_IMPORTED_TRAINING)
print("Operations shows imported stores and enables canning when space opens.")

local held={}
local entertainment=resource("ENTERTAINMENT")
local machine=GameInfo.Buildings.BUILDING_WINGS_SUICIDE_VENDING_MACHINE.Index
local operating=GameInfo.Buildings.BUILDING_WINGS_OPERATING_MACHINE.Index
local cityProps={}
local testCity={
 GetID=function()return 4 end,GetProperty=function(_,k)return cityProps[k] end,
 SetProperty=function(_,k,v)cityProps[k]=v end,
 GetBuildings=function()return {
   HasBuilding=function(_,k)return held[k]==true end,IsPillaged=function()return false end,
   RemoveBuilding=function(_,k)held[k]=nil end} end,
 GetBuildQueue=function()return {CreateBuilding=function(_,k)held[k]=true end} end
}
buyer.GetCities=function() return {GetCapitalCity=function()return testCity end,
    Members=function()return ipairs({testCity}) end} end
buyer.IsMajor=function()return true end
local gold=0
buyer.GetTreasury=function()return {ChangeGoldBalance=function(_,v)gold=gold+v end} end
stock[entertainment],stock[training]=5,5
callbacks.PlayerTurnStartComplete(2);callbacks.PlayerTurnStartComplete(2)
assert(gold==9 and stock[entertainment]==5 and stock[training]==5)
held[machine]=true;turn=turn+1;stock[entertainment]=3
callbacks.PlayerTurnStartComplete(2)
assert(gold==14 and held[operating] and cityProps.WingsKNAmenities==6)
turn=turn+1;stock[entertainment],stock[training]=0,1
callbacks.PlayerTurnStartComplete(2)
assert(gold==15 and not held[operating])
print("Domestic replay and instruction income passed retention, per-turn caps, vending reservations, export and duplicate-turn checks.")

dofile("WingsOfTheCity/Scripts/WingsTrainingRules.lua")
local inCamp,war,human=true,false,true
local troops={}
local function soldier(id,damage)
    local abilities={}
    local xp=0
    local unit={
        GetOwner=function()return 2 end,GetType=function()return 101 end,GetID=function()return id end,
        IsDead=function()return false end,IsDelayedDeath=function()return false end,
        GetCombat=function()return 20 end,GetMaxDamage=function()return 100 end,
        GetX=function()return 1 end,GetY=function()return 2 end,
        GetDamage=function()return damage end,SetDamage=function(_,d)damage=d end,
        GetExperience=function()return {
            CanPromote=function()return xp>=15 end,GetExperiencePoints=function()return xp end,
            GetExperienceForNextLevel=function()return 15 end,ChangeExperience=function(_,v)xp=xp+v end} end,
        GetAbility=function()return {GetAbilityCount=function(_,key)return abilities[key] or 0 end,
            ChangeAbilityCount=function(_,key,v)abilities[key]=(abilities[key] or 0)+v end} end
    }
    troops[#troops+1]=unit
    return unit,abilities
end
local healthy,healthyAbilities=soldier(5,0)
local injured,injuredAbilities=soldier(8,76)
buyer.GetUnits=function()return {Members=function()return ipairs(troops) end,FindID=function(_,id)
    for _,unit in ipairs(troops) do if unit:GetID()==id then return unit end end end} end
buyer.IsHuman=function()return human end
buyer.GetDiplomacy=function()return {IsAtWarWith=function()return war end} end
GameInfo.Districts[1]={DistrictType="DISTRICT_ENCAMPMENT"}
Map={GetPlot=function()return {GetOwner=function()return inCamp and 2 or 1 end,GetDistrictType=function()return 1 end} end}
local bullets=resource("HP_BULLETS")
stock[bullets],stock[training],stock[solution]=1,3,5
local function nextTurn() turn=turn+1;callbacks.PlayerTurnStartComplete(2) end
nextTurn()
assert(stock[bullets]==1 and stock[training]==3 and injured:GetDamage()==76,"humans choose when to spend")
human=false
nextTurn()
assert(injured:GetDamage()==15 and stock[bullets]==0 and stock[solution]==5,"foreign holder equips from its bullet and heals the worst casualty")
assert(injured:GetExperience():GetExperiencePoints()==15 and stock[training]==2,"surplus can bought a promotion")
nextTurn();assert(stock[training]==2 and not healthyAbilities.ABILITY_WINGS_HP_BULLET,"retain peacetime income and producer-only Solution")
inCamp=false;war=true
nextTurn();assert(stock[training]==2,"foreign district cannot train")
inCamp=true
nextTurn();assert(stock[training]==1 and injuredAbilities.ABILITY_WINGS_TRAINING==1,"wartime attack training")
callbacks.PlayerTurnStartComplete(2);assert(stock[training]==1,"one lesson per activation")
inCamp=false;nextTurn()
inCamp=true;callbacks.OnUnitMoved(2,5);callbacks.OnUnitMoved(2,5)
assert(stock[training]==0 and healthy:GetExperience():GetExperiencePoints()==15,"train when a unit actually enters its Encampment")
-- An AI K player can sell its packaged output and retain raw Solution even
-- when the rest of its army is healthy. The current fixture has no Homes.
local kTroops={healthy}
k.GetCities=function()return {GetCapitalCity=function()return nil end,Members=function()return ipairs({}) end} end
k.GetUnits=function()return {Members=function()return ipairs(kTroops) end,FindID=function()return healthy end} end
k.GetDiplomacy=buyer.GetDiplomacy;k.IsHuman=function()return false end;k.IsMajor=function()return true end
war=false;ks[solution],ks[bullets]=5,1
turn=turn+1;callbacks.PlayerTurnStartComplete(0)
assert(healthyAbilities.ABILITY_WINGS_HP_BULLET==1 and ks[solution]==3 and ks[bullets]==2,"K retains raw Solution, outfits a soldier, and packages one export")
turn=turn+1;callbacks.PlayerTurnStartComplete(0)
turn=turn+1;callbacks.PlayerTurnStartComplete(0)
assert(ks[solution]==2 and ks[bullets]==3,"do not run the domestic reserve down")
print("Passed AI foreign bullet triage, promotions, attack instruction, reserve income, territory, and human control.")
-- A buyer who spent the last imported charge can still inspect its destination.
human=true
injured.GetName=function() return "Medical Corps" end
injured.ChangeDamage=function(self,delta) self:SetDamage(self:GetDamage()+delta) end
healthy.ChangeDamage=injured.ChangeDamage
injuredAbilities.ABILITY_WINGS_HP_BULLET=0
stock[bullets]=3
for i=1,3 do
  injured:SetDamage(62)
  assert(WingsActionKN(2,"kn.equip",{unitID=8,source="HP_BULLETS"}))
  assert(WingsActionKN(2,"kn.heal",{unitID=8}))
end
local history=buyer:GetProperty("WingsKNBulletHistory")
assert(#history==4 and history[1].kind=="FIRED" and history[1].restored==47 and history[1].name=="Medical Corps")
assert(history[2].kind=="HP_BULLETS" and history[2].x==1 and history[2].y==2 and stock[bullets]==0)
assert(not WingsActionKN(2,"kn.heal",{unitID=8}) and #buyer:GetProperty("WingsKNBulletHistory")==4)
Map.GetPlot=function() return {GetOwner=function() return 2 end} end
stock[resource("HEALING_PRODUCT")]=2; injured:SetDamage(13);healthy:SetDamage(30);turn=turn+1
callbacks.OnPlayerTurnEnded(2);callbacks.OnPlayerTurnEnded(2)
local report=buyer:GetProperty("WingsKNHealingReceipt")
assert(report.units==2 and report.hp==33 and report.turn==turn and healthy:GetDamage()==10 and injured:GetDamage()==0)
print("HP Bullet usage retains the four most recent transactions; home healing receipts count actual restored HP once.")
