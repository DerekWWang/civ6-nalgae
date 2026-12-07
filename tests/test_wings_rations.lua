-- Exercise saved reservations, lease expiration and queue validation against the shipped orders.
local amounts={[1]=3,[2]=2}
local props,cityProps,buildings={}, {WingsHasNests=true},{}
local stock={GetResourceAmount=function(_,id)return amounts[id] end,
 ChangeResourceAmount=function(_,id,delta) amounts[id]=amounts[id]+delta end}
local queueType,progress=100,0
local queue={CurrentlyBuilding=function() return queueType end,
 AddProgress=function(_,n) progress=progress+n end,CreateBuilding=function(_,id) buildings[id]=true end}
local buildingApi={HasBuilding=function(_,id)return buildings[id]==true end,RemoveBuilding=function(_,id)buildings[id]=nil end}
local function property(t)
 return {GetProperty=function(_,k)return t[k] end,SetProperty=function(_,k,v)t[k]=v end}
end
local city=property(cityProps)
city.GetID=function()return 21 end
city.GetBuildings=function()return buildingApi end
city.GetBuildQueue=function()return queue end
local cities={Members=function()return ipairs({city}) end,FindID=function(_,id)if id==21 then return city end end}
local player=property(props)
player.GetResources=function()return stock end
player.GetCities=function()return cities end
player.IsMajor=function()return true end
player.IsHuman=function()return true end
player.GetID=function()return 0 end
Players={[0]=player}
local turn=10
Game=property({});Game.GetCurrentGameTurn=function()return turn end
local function events()
 return setmetatable({},{__index=function(t,k)
  local e={};e.Add=function(f)e.fire=f end;t[k]=e;return e end})
end
Events,GameEvents=events(),events()
WingsNest={powered=function()return true end}
GameInfo={Resources={RESOURCE_WINGS_AGRO_PRODUCT={Index=1},RESOURCE_WINGS_MERMAID_PRODUCT={Index=2}},Buildings={[100]={IsWonder=true,Hash=100}}}
for i=1,3 do for _,p in ipairs({"AGRO_PRODUCT","MERMAID_PRODUCT"}) do
 local key="BUILDING_WINGS_NEST_RATION_"..i.."_"..p
 GameInfo.Buildings[key]={Index=key}
end end
local dealActive=true
local other={GetID=function()return 1 end}
PlayerManager={GetAliveMajors=function()return {player,other} end}
DealItemTypes={RESOURCES=1};DealItemSubTypes={NONE=0}
local item={GetEnactedTurn=function()return 1 end,GetDuration=function()return 30 end,
 GetValueType=function()return 2 end,GetAmount=function()return 1 end}
local deal={FindItemsByType=function()return {item} end}
DealManager={GetPlayerDeals=function()return dealActive and {deal} or {} end}
ExposedMembers={WingsQueueQuote=function()return queueType,1290,progress end}
dofile("WingsOfTheCity/Scripts/WingsRations.lua")
local function order(key,i,p,cid)WingsRationOrder(0,"fd."..key,{cityID=cid or 21,slot=i,product=p}) end
order("assign",1,"AGRO_PRODUCT",99)
assert(not cityProps.WingsRation1)
for i=1,3 do order("assign",i,"AGRO_PRODUCT") end
assert(cityProps.WingsRation1 and cityProps.WingsRation2 and cityProps.WingsRation3)
amounts[1]=1;Events.PlayerResourceChanged.fire(0,1)
assert(cityProps.WingsRation1 and not cityProps.WingsRation2 and not cityProps.WingsRation3)
order("assign",2,"MERMAID_PRODUCT");order("assign",3,"MERMAID_PRODUCT")
order("wonder");assert(progress==0 and amounts[2]==2)
order("release",3);queueType=999;order("wonder");assert(amounts[2]==2 and progress==0)
queueType=100;order("wonder");assert(amounts[2]==1 and progress==65)
-- The resource engine removes a copy when the original import ends.
dealActive=false;amounts[2]=0;GameEvents.PlayerTurnStartComplete.fire(0)
assert(amounts[2]==1 and cityProps.WingsRation2=="MERMAID_PRODUCT")
order("release",2);order("wonder");assert(amounts[2]==0 and progress==130)
turn=39;GameEvents.PlayerTurnStartComplete.fire(0);assert(amounts[2]==0)
turn=40;GameEvents.PlayerTurnStartComplete.fire(0);assert(amounts[2]==1)
GameEvents.PlayerTurnStartComplete.fire(0);assert(amounts[2]==1)
print("Passed city supply reservations, stock loss, wonder validation, deal cancellation and domestic replenishment.")

local foreign=property({})
local emptyCities={Members=function()return ipairs({}) end,FindID=function()return nil end}
local partnerAmounts={[1]=0,[2]=0}
foreign.GetCities=function()return emptyCities end
foreign.GetResources=function()return {GetResourceAmount=function(_,i)return partnerAmounts[i] end} end
Players[1]=foreign
local gold={[0]=0,[1]=100}
for pid,p in pairs(Players) do
    p.IsAlive,p.IsMajor,p.IsHuman=function()return true end,function()return true end,function()return true end
    p.GetDiplomacy=function()return {HasMet=function()return true end,IsAtWarWith=function()return false end} end
    p.GetTreasury=function()return {GetGoldBalance=function()return gold[pid] end,ChangeGoldBalance=function(_,n)gold[pid]=gold[pid]+n end} end
end
PlayerConfigurations={[0]={GetCivilizationTypeName=function()return "CIVILIZATION_WINGS_S" end}}
order("release",1)
amounts[1]=2
WingsRationOrder(1,"fd.request",{partner=0})
local offer=Game:GetProperty("WingsFoodLeases")[1]
WingsRationOrder(1,"fd.accept",{contract=offer.id})
assert(not offer.active and gold[1]==100)
WingsRationOrder(0,"fd.accept",{contract=offer.id})
assert(offer.active and gold[1]==70 and gold[0]==30 and amounts[1]==1)
turn=turn+30
GameEvents.PlayerTurnStartComplete.fire(0)
assert(amounts[1]==2 and #Game:GetProperty("WingsFoodLeases")==0)
GameEvents.PlayerTurnStartComplete.fire(0);assert(amounts[1]==2)
GameInfo.Buildings.BUILDING_WINGS_NEST_EMERGENCY_FOOD={Index="delivery"}
order("deliver");order("deliver")
assert(amounts[1]==1 and buildings.delivery)
turn=turn+1;GameEvents.PlayerTurnStartComplete.fire(0);assert(not buildings.delivery)
print("Passed consent, payment, escrow return, duplicate settlement and one-turn emergency food.")

-- After an import arrives, use the actual wonder queue and feed a starving
-- city. Once the existing deficit clears, a stocked city keeps its last food.
city.GetGrowth=function()return {GetFoodSurplus=function()return -14 end} end
player.IsHuman=function()return false end
amounts[1],amounts[2]=5,2
turn=turn+1
local before=progress
GameEvents.PlayerTurnStartComplete.fire(0)
assert(progress==before+65 and amounts[2]==1,"one luxury spent on a queued wonder")
assert(cityProps.WingsRation1 and cityProps.WingsRation2 and cityProps.WingsRation3,"reserve all legal supply slots")
assert(amounts[1]==4 and cityProps.WingsFoodDeliveryEnds==turn+1,"surplus shipment paid for one emergency ration")
GameEvents.PlayerTurnStartComplete.fire(0)
assert(amounts[1]==4 and amounts[2]==1 and progress==before+65,"duplicate activation cannot spend twice")
city.GetGrowth=function()return {GetFoodSurplus=function()return 2 end} end
queueType=999
turn=turn+1
GameEvents.PlayerTurnStartComplete.fire(0)
assert(amounts[1]==4 and amounts[2]==1,"healthy city and ordinary queue keep stocks")
print("Passed AI purchased rations, paid emergency food, wonder construction and reserve decisions.")

