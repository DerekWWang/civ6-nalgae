-- Run from the workspace root with Lua 5.3. Use the native UI's ability-list interface.
local keys={"AUGMENTATIONS","BOLUS","SOLUTION","SUFFERING","HEALING_PRODUCT","HP_BULLETS","BATTER","ENTERTAINMENT","TRAINING","PACKAGED_TIME","COMMERCIAL_TIME","ENKEPHALIN","AGRO_PRODUCT","MERMAID_PRODUCT","WHALE_OIL"}
local amounts,caps,flags,active={},{},{},{}
GameInfo={Resources={},Resource_Consumption={},Districts={[1]={DistrictType="DISTRICT_ENCAMPMENT"}},Units={[1]={UnitType="UNIT_WINGS_EGO_AGENT",Combat=30}},UnitAbilities={[5]={UnitAbilityType="ABILITY_WINGS_HP_BULLET"},[6]={UnitAbilityType="ABILITY_WINGS_TRAINING"}},Buildings={BUILDING_WINGS_GRID={Index=1},BUILDING_WINGS_OPERATING_MACHINE={Index=2}},Technologies={TECH_ELECTRICITY={Index=1}},Improvements={[6]={Name="Farm"}}}
GameInfo.Projects={}
GameInfo.Buildings.BUILDING_WINGS_TEARFUL_HOME={Index=3}
for i,key in ipairs(keys) do
    local id="RESOURCE_WINGS_"..key
    local row={ResourceType=id,Index=i,Name=key,ResourceClassType="RESOURCECLASS_STRATEGIC"}
    GameInfo.Resources[id],GameInfo.Resources[i]=row,row
    amounts[i],caps[i]=5,12
end
local owner="ROME"
local power,charged,onCamp,damaged=false,false,true,55
local home,pillaged=false,false
local plot={GetX=function()return 4 end,GetY=function() return 5 end,GetOwner=function() return 0 end,
    GetDistrictType=function() return onCamp and 1 or -1 end,IsImprovementPillaged=function()return true end,GetImprovementType=function()return 6 end}
local unit={GetOwner=function()return 0 end,GetID=function()return 77 end,GetType=function()return 1 end,
    GetCombat=function()return 30 end,GetMaxDamage=function()return 100 end,GetDamage=function()return damaged end,
    GetX=plot.GetX,GetY=plot.GetY,GetName=function()return "Agent" end,GetProperty=function()return charged end,
    GetAbility=function()return {GetAbilities=function()return active end} end,
    GetExperience=function()return {GetExperiencePoints=function()return 5 end,GetExperienceForNextLevel=function()return 15 end} end}
local props={}
local city={GetOwner=unit.GetOwner,GetID=function()return 41 end,GetName=function()return "Nest" end,
    GetBuildings=function()return {HasBuilding=function(_,id)return id==1 and power or id==3 and home end,IsPillaged=function()return pillaged end} end,
    GetProperty=function(_,key)return props[key] end}
local function collection(obj)
    return {Members=function()return ipairs({obj}) end,FindID=function(_,id) if id==obj:GetID() then return obj end end,GetCapitalCity=function() return city end}
end
local stock={GetResourceAmount=function(_,i)return amounts[i] end,GetResourceStockpileCap=function(_,i)return caps[i] end}
Players={[0]={GetResources=function()return stock end,GetProperty=function()return nil end,GetCities=function()return collection(city) end,
    GetUnits=function()return collection(unit) end,GetTechs=function()return {HasTech=function()return true end} end}}
PlayerConfigurations={[0]={GetCivilizationTypeName=function()return owner=="ROME" and "CIVILIZATION_ROME" or "CIVILIZATION_WINGS_"..owner end}}
Map={GetPlot=function()return plot end,GetPlotByIndex=function()return plot end,GetCityPlots=function()return {GetPurchasedPlots=function()return {12} end} end}
CityManager={GetDistrictAt=function()return nil end}
Game={GetProperty=function(_,k)return flags[k] end}
ExposedMembers={};include=function() end
Locale={Lookup=function(key)return key end}
dofile("WingsOfTheCity/Scripts/WingsTrainingRules.lua")
dofile("WingsOfTheCity/UI/WingsPanelKN.lua")
dofile("WingsOfTheCity/UI/WingsPanelLT.lua")
dofile("WingsOfTheCity/UI/WingsProducts.lua")
ExposedMembers.WingsQueueQuote=function()return 17,100,3 end
PlayerManager={GetAliveMajors=function() return {} end}
Game.GetCurrentGameTurn=function() return 100 end
local chosen={}
local selectedUnit=unit
local showAll=true
local function panel(product,mode,tab)
    local rows,orders,icons={},{},{}
    WingsProductPanel(function(label,key,args,image,value)
        rows[label]=key or true
        if type(key)=="string" then orders[key]=args end
        if image then icons[image]=value end
    end,0,city,selectedUnit,product,showAll,function(...) chosen={...} end,function()end,mode,tab)
    return orders,rows,icons
end
local _,list,icons=panel(nil)
for _,key in ipairs(keys) do
    assert(icons["ICON_RESOURCE_WINGS_"..key]=="5 / 12")
    list[key=="HP_BULLETS" and "HP_BULLETS  ·  0 loaded" or key]();assert(chosen[1]==key)
    if key=="WHALE_OIL" then assert(chosen[4]=="use") end
    panel(key)
end
assert(not panel("SOLUTION")["kn.pack"])
owner="K"
assert(panel("SOLUTION")["kn.equip"].source=="SOLUTION" and panel("HP_BULLETS")["kn.equip"].source=="HP_BULLETS")
assert(panel("SOLUTION")["kn.pack"])
home=true
assert(type(select(2,panel("SUFFERING","city"))["Nest · Queue refining"])=="function" and select(2,panel("SUFFERING"))["Open production in Nest"])
pillaged=true
assert(select(2,panel("SUFFERING","city"))["Nest · Requires an operating Home of a Tearful Entity"]==true and not select(2,panel("SUFFERING"))["Open production in Nest"])
owner="ROME";active={5};amounts[6]=0
assert(panel("HP_BULLETS")["kn.heal"].unitID==77)
-- After the last packaged import is loaded, the roster remains accessible with no unit selected.
showAll,selectedUnit=false,nil
local _,inventory,held=panel(nil)
assert(held.ICON_RESOURCE_WINGS_HP_BULLETS=="0 / 12")
inventory["HP_BULLETS  ·  1 loaded"]();assert(chosen[1]=="HP_BULLETS")
local _,bulletRows=panel("HP_BULLETS")
bulletRows["View equipped units (1)"]();assert(chosen[3]=="loaded")
assert(not panel("HP_BULLETS")["kn.equip"])
local selected
UI={SelectCity=function(o) selected=o end,SelectUnit=function(o) selected=o end}
local _,roster=panel("HP_BULLETS","loaded")
roster["Agent  (4, 5)  45/100 HP · Loaded, ready to fire"]()
assert(selected==unit and chosen[1]=="HP_BULLETS")
selectedUnit,showAll=unit,true
damaged=50;assert(not panel("HP_BULLETS")["kn.heal"])
active={};assert(panel("TRAINING")["kn.drill"] and panel("TRAINING")["kn.attack"])
active={6};assert(not panel("TRAINING")["kn.attack"])
onCamp=false;assert(not panel("TRAINING")["kn.drill"])
owner="N";assert(panel("BATTER")["kn.entertainment"].cityID==41 and panel("BATTER")["kn.training"])
amounts[9]=12;assert(not panel("BATTER")["kn.training"])
owner="ROME";assert(not panel("PACKAGED_TIME")["lt.shorten"] and not panel("COMMERCIAL_TIME")["lt.reset"])
flags.WingsTT2=true;assert(panel("PACKAGED_TIME")["lt.shorten"].cityID==41 and not panel("PACKAGED_TIME")["lt.convert"])
flags.WingsTT4=true
assert(panel("PACKAGED_TIME")["lt.convert"] and panel("COMMERCIAL_TIME")["lt.reset"].unitID==77)
assert(panel("COMMERCIAL_TIME")["lt.repair"].plot==12)
assert(panel("ENKEPHALIN")["lt.grid"].cityID==41 and panel("ENKEPHALIN")["lt.charge"].unitID==77)
power,charged=true,103;assert(not panel("ENKEPHALIN")["lt.grid"] and not panel("ENKEPHALIN")["lt.charge"])
local _,cities=panel("COMMERCIAL_TIME","city");cities["Nest · Repair a pillaged tile"]();assert(selected==city)
local _,units=panel("HP_BULLETS","unit");assert(units["Agent  (4, 5)  50/100 HP · No HP_BULLETS in stock to load"]==true)
assert(not select(2,panel("HP_BULLETS","loaded"))["Agent  (4, 5)  50/100 HP · Empty"])
local _,empty=panel("TRAINING","unit");assert(empty["Agent  (4, 5)  50/100 HP · Move onto an Encampment you own"]==true)
GameInfo.Civilizations={CIVILIZATION_WINGS_K={Name="K Corp"}}
PlayerConfigurations[1]={GetCivilizationTypeName=function()return "CIVILIZATION_WINGS_K" end}
ExposedMembers.WingsProductBids=function(pid,detail)
    assert(pid==0)
    if detail=="SUFFERING" then return {{buyer=1,gold=36,quantity=2,issued=99}} end
end
local sale,offers=panel("SUFFERING",nil,"trade")
assert(offers["Sell 2 to K Corp for 36 Gold"] and sale["mk.sell"].buyer==1 and sale["mk.sell"].product=="SUFFERING" and sale["mk.sell"].issued==99)
assert(not panel("HP_BULLETS")["mk.sell"])
print("Passed fifteen products, actions, equipped-unit roster, imports, storage, protocols, target pickers and market offers.")
showAll=false
local oldProperty=Players[0].GetProperty
Players[0].GetProperty=function(self,key)
    if key=="WingsKNBulletHistory" then return {{turn=88,name="Medical Corps",kind="FIRED",x=4,y=5,restored=42}} end
    return oldProperty(self,key)
end
owner,active,selectedUnit="ROME",{},nil
amounts[6]=0
local _,_,recentStock=panel(nil)
assert(recentStock.ICON_RESOURCE_WINGS_HP_BULLETS=="0 / 12")
local _,recent=panel("HP_BULLETS")
assert(recent.LOC_WINGS_MEDICAL_HISTORY and recent.LOC_WINGS_MEDICAL_RECORD)
ExposedMembers.WingsLuxuryPremiums=function(pid,key)
    assert(pid==0)
    if key=="BOLUS" then return {terms="Bolus delivery terms",payments={{buyer=1,seller=0,gold=2,turn=99}}} end
end
local _,premium=panel("BOLUS",nil,"trade")
assert(premium["Bolus delivery terms"] and premium.LOC_WINGS_PREMIUM_RECEIVED)
print("Spent imports remain discoverable; actual medical history and luxury payments appear in product details.")

for _,product in ipairs(keys) do
    local useOrders,useRows=panel(product,nil,"use")
    assert(not useOrders["mk.sell"] and not useRows["Supply and effects"],product)
    local guideOrders,guide=panel(product,nil,"guide")
    assert(guide["When to use it"] and guide["Supply and effects"] and not next(guideOrders),product)
    local trades,trade=panel(product,nil,"trade")
    assert(trade["Trade whole copies through Diplomacy → Make Deal → Resources."] and not trade["Available now"],product)
end
print("All fifteen products have distinct Use, Trade and How it works pages.")

local function targetRows(product,mode)
    return select(2,panel(product,mode))
end
flags.WingsTT2,flags.WingsTT4=false,false
assert(not targetRows("PACKAGED_TIME")["Choose a city…"])
assert(not targetRows("COMMERCIAL_TIME")["Choose a city…"] and not targetRows("COMMERCIAL_TIME")["Choose a unit…"])
for _,product in ipairs({"BATTER","SUFFERING","SOLUTION"}) do
    local rows=targetRows(product)
    assert(not rows["Choose a city…"] and not rows["Choose a unit…"])
end

local energy=GameInfo.Resources.RESOURCE_WINGS_ENKEPHALIN.Index
amounts[energy]=2
assert(targetRows("ENKEPHALIN")["Choose a unit…"] and targetRows("ENKEPHALIN")["Choose a city…"])
assert(targetRows("ENKEPHALIN","unit")["Agent  (4, 5)  50/100 HP · Overcharge is already active"]==true)
charged=false
assert(type(targetRows("ENKEPHALIN","unit")["Agent  (4, 5)  50/100 HP · Overcharge"])=="function")
local electricity=false
Players[0].GetTechs=function() return {HasTech=function() return electricity end} end
local oil=GameInfo.Resources.RESOURCE_WINGS_WHALE_OIL.Index
amounts[energy],amounts[oil]=1,1
power=false
for _,product in ipairs({"WHALE_OIL","ENKEPHALIN"}) do
    local orders,rows=panel(product)
    assert(orders["lt.fuel"].cityID==41 and orders["lt.fuel"].product==product)
    assert(not orders["lt.grid"] and not orders["lt.charge"])
    rows["Choose a city…"]()
    assert(chosen[1]==product and chosen[3]=="city" and targetRows(product,"city")["Can use now"])
    selected=nil
    for label,action in pairs(targetRows(product,"city")) do
        if label:find("Nest · Burn 1",1,true) then
            action()
        end
    end
    assert(selected==city and chosen[1]==product and chosen[3]==nil)
end
owner="U"
assert(panel("WHALE_OIL")["lt.fuel"] and type(targetRows("WHALE_OIL")["Open fleet orders"])=="function")
owner="ROME"
props.WingsWorkshopFuel,props.WingsWorkshopFuelEnds="WHALE_OIL",101
local burning="Nest · Burning WHALE_OIL · +1 Production/turn · 1 turn left"
for _,product in ipairs({"WHALE_OIL","ENKEPHALIN"}) do
    assert(not panel(product)["lt.fuel"] and targetRows(product)[burning])
    assert(targetRows(product,"city")["Unavailable"])
end
amounts[oil]=0
assert(targetRows(nil)["WHALE_OIL  ·  Fueling 1 city"])
electricity,amounts[energy]=true,4
assert(panel("ENKEPHALIN")["lt.grid"].cityID==41 and not panel("ENKEPHALIN")["lt.fuel"])
assert(targetRows("ENKEPHALIN","city")["Can use now"])
power=true
assert(not panel("ENKEPHALIN")["lt.grid"] and targetRows("ENKEPHALIN","city")["Unavailable"])
props.WingsWorkshopFuelEnds=100
assert(panel("ENKEPHALIN")["lt.fuel"] and not panel("ENKEPHALIN")["lt.grid"])
assert(targetRows("ENKEPHALIN","city")["Can use now"] and not panel("WHALE_OIL")["lt.fuel"])
assert(targetRows("WHALE_OIL")["Nest · Requires 1 WHALE_OIL in stock for city fuel"])
props.WingsWorkshopFuel,props.WingsWorkshopFuelEnds=nil,nil

selectedUnit=unit
flags.WingsTT2,flags.WingsTT4=true,true
local moves,attacks=2,1
unit.GetMovementMovesRemaining=function() return moves end
unit.GetMaxMoves=function() return 2 end
unit.GetAttacksRemaining=function() return attacks end
assert(not panel("COMMERCIAL_TIME")["lt.reset"])
assert(targetRows("COMMERCIAL_TIME","unit")["Agent  (4, 5)  50/100 HP · Full movement and attacks available"]==true)
moves=1
assert(panel("COMMERCIAL_TIME")["lt.reset"] and targetRows("COMMERCIAL_TIME","unit")["Can use now"])
moves,attacks=2,0
assert(panel("COMMERCIAL_TIME")["lt.reset"] and targetRows("COMMERCIAL_TIME","unit")["Can use now"])
plot.IsImprovementPillaged=function() return false end
assert(targetRows("COMMERCIAL_TIME","city")["Nest · No pillaged improvements or districts"]==true)
CityManager.GetDistrictAt=function() return {IsPillaged=function()return true end} end
assert(type(targetRows("COMMERCIAL_TIME","city")["Nest · Repair a pillaged tile"])=="function")
CityManager.GetDistrictAt=function() return nil end

props.WingsTT2_17=5
assert(targetRows("PACKAGED_TIME","city")["Nest · Current item already accelerated five times"]==true)
props.WingsTT2_17=4
assert(type(targetRows("PACKAGED_TIME","city")["Nest · Advance production"])=="function")
ExposedMembers.WingsQueueQuote=function()return nil,0,0 end
assert(targetRows("PACKAGED_TIME","city")["Nest · No unfinished production"]==true)

local agro=GameInfo.Resources.RESOURCE_WINGS_AGRO_PRODUCT.Index
local mermaid=GameInfo.Resources.RESOURCE_WINGS_MERMAID_PRODUCT.Index
amounts[agro],amounts[mermaid]=1,0
props.WingsRation1="AGRO_PRODUCT"
assert(targetRows("AGRO_PRODUCT")["Choose a city…"] and panel("AGRO_PRODUCT")["fd.release"])
assert(type(targetRows("AGRO_PRODUCT","city")["Nest · Release allocation"])=="function")
assert(not targetRows("MERMAID_PRODUCT")["Choose a city…"])
props.WingsRation2="AGRO_PRODUCT"
amounts[agro],amounts[mermaid]=3,1
assert(targetRows("AGRO_PRODUCT","city")["Nest · Release allocation / Deliver food"])
assert(targetRows("MERMAID_PRODUCT","city")["Nest · Slots full and no unfinished wonder"]==true)
GameInfo.Buildings[17]={Name="Wonder",IsWonder=true}
ExposedMembers.WingsQueueQuote=function()return 17,100,3 end
assert(type(targetRows("MERMAID_PRODUCT","city")["Nest · Advance wonder"])=="function")
print("Target pickers respect protocols, action costs, current unit state, city repairs, queue limits and releasable allocations.")
