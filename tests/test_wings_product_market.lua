-- Runs under standalone Lua. Exercise the synchronized entry points and UI quote function.
local keys={"AGRO_PRODUCT","WHALE_OIL","SOLUTION","SUFFERING","HP_BULLETS","BATTER","TRAINING","PACKAGED_TIME","COMMERCIAL_TIME","ENKEPHALIN"}
local prices={16,3,7,3,10,4,12,12,12,4}
local turn,alive,props,think,payPremium
GameInfo={Resources={},Resource_Consumption={},Buildings={
    BUILDING_WINGS_TEARFUL_HOME={Index=1},BUILDING_WINGS_GRID={Index=2},BUILDING_WINGS_OPERATING_MACHINE={Index=4},[3]={Hash=333}
},Units={[1]={Combat=12,RangedCombat=0,Bombard=0,UnitType="UNIT_WARRIOR"}},
    Technologies={TECH_ELECTRICITY={Index=1}},Districts={},Projects={},GameSpeeds={standard={CostMultiplier=100}}}
for i,k in ipairs(keys) do
    GameInfo.Resources["RESOURCE_WINGS_"..k]={Index=i}
    GameInfo.Resource_Consumption["RESOURCE_WINGS_"..k]={StockpileCap=60}
end
GameConfiguration={GetGameSpeedType=function() return "standard" end}
Game={GetCurrentGameTurn=function() return turn end,GetProperty=function(_,k) return props[k] end}
PlayerManager={GetAliveMajors=function() return alive end}
GameEvents={PlayerTurnStartComplete={Add=function(f) think=f end},OnPlayerTurnEnded={Add=function(f) payPremium=f end}}
ExposedMembers={}
WingsHasUnitAbility=function() return false end
local function collection(items)
    return {Members=function() return ipairs(items) end,GetCount=function() return #items end}
end
local function mkPlayer(id,human,civ)
    local p={props={},stock={},cap={},gold=120,alive=true,known=true,war=false,civ=civ,troops={},buildings={},rations={},power=false,queue=nil}
    p.GetID=function() return id end
    p.IsHuman=function() return human end
    p.IsMajor=function() return true end
    p.IsAlive=function() return p.alive end
    p.GetProperty=function(_,k) return p.props[k] end
    p.SetProperty=function(_,k,v) p.props[k]=v end
    p.GetDiplomacy=function() return {IsAtWarWith=function() return p.war end,HasMet=function() return p.known end} end
    p.GetTreasury=function() return {GetGoldBalance=function() return p.gold end,ChangeGoldBalance=function(_,d) p.gold=p.gold+d end} end
    p.GetResources=function() return {
        GetResourceAmount=function(_,i) return p.stock[i] or 0 end,
        GetResourceStockpileCap=function(_,i) return p.cap[i] or 60 end,
        ChangeResourceAmount=function(_,i,d)
            local n=(p.stock[i] or 0)+d
            assert(n>=0 and (d<0 or n<=(p.cap[i] or 60)))
            p.stock[i]=n
        end} end
    p.GetTechs=function() return {HasTech=function() return p.power end} end
    p.GetUnits=function() return collection(p.troops) end
    p.GetCities=function() return collection({{
        GetProperty=function(_,k) return p.rations[k] end,GetBuildings=function() return {
            HasBuilding=function(_,i) return p.buildings[i] end,IsPillaged=function() return false end} end,
        GetBuildQueue=function() return {CurrentlyBuilding=function() return p.queue end} end,
        GetPower=function() return {GetRequiredPower=function() return 4 end,IsFullyPowered=function() return false end} end,
        GetOwnedPlots=function() return {} end}}) end
    return p
end
local function reset(key,civ,aiSeller)
    local buyer=mkPlayer(0,false,civ or "ROME")
    local seller=mkPlayer(1,not aiSeller,"ROME")
    Players={[0]=buyer,[1]=seller}
    PlayerConfigurations={}
    for id,p in pairs(Players) do PlayerConfigurations[id]={GetCivilizationTypeName=function() return "CIVILIZATION_WINGS_"..p.civ end} end
    alive,turn,props={seller,buyer},10,{}
    local index=GameInfo.Resources["RESOURCE_WINGS_"..key].Index
    seller.stock[index]=10
    return buyer,seller,index
end
local function soldier()
    return {GetType=function() return 1 end,IsDead=function() return false end,IsDelayedDeath=function() return false end}
end
-- LT owns the common fuel reserve and city-selection rules.
local unusedEvent={Add=function() end}
Events=setmetatable({},{__index=function() return unusedEvent end})
setmetatable(GameEvents,{__index=function() return unusedEvent end})
for i,key in ipairs({"SYNCHRONIZATION_CLOCK","CONTAINMENT","WORKSHOP_WHALE_OIL","WORKSHOP_ENKEPHALIN"}) do
    GameInfo.Buildings["BUILDING_WINGS_"..key]={Index=5+i}
end
dofile("WingsOfTheCity/Scripts/LT.lua")
dofile("WingsOfTheCity/Scripts/WingsProductMarket.lua")
local wings={"ROME","U","K","K","ROME","N","ROME","ROME","ROME","ROME"}
for i,key in ipairs(keys) do
    local b,s,index=reset(key,wings[i])
    b.troops={soldier()};b.queue=3;b.power=true;b.buildings[1]=true
    props.WingsTT2=true;props.WingsTT4=true
    think(0)
    local quote=assert(ExposedMembers.WingsProductBids(1,key)[1],key)
    assert(quote.buyer==0 and quote.issued==10 and quote.gold==quote.quantity*prices[i])
    local cmd={buyer=0,product=key,issued=quote.issued,gold=99999,quantity=99999}
    WingsProductMarketOrder(1,"mk.sell",cmd)
    assert(s.stock[index]==10-quote.quantity and b.stock[index]==quote.quantity)
    assert(s.gold==120+quote.gold and b.gold==120-quote.gold)
    WingsProductMarketOrder(1,"mk.sell",cmd)
    think(0);assert(b.stock[index]==quote.quantity and not b.props.WingsProductBid)
end
local b,s,idx=reset("TRAINING")
think(0)
local args={buyer=0,product="TRAINING",issued=turn}
local function cannotSell()
    WingsProductMarketOrder(1,"mk.sell",args)
    assert(s.stock[idx]==10 and not b.stock[idx] and s.gold==120)
end
b.war=true;cannotSell();b.war=false
b.known=false;cannotSell();b.known=true
b.alive=false;cannotSell();b.alive=true
b.cap[idx]=0;cannotSell();b.cap[idx]=60
b.gold=55;cannotSell();b.gold=120
args.issued=9;cannotSell();args.issued=10
args.product="SOLUTION";cannotSell();args.product="TRAINING"
args.buyer=999;cannotSell();args.buyer=0
-- An AI buyer cannot silently debit a human or sell on their behalf.
turn=11;think(0);assert(s.gold==120 and not b.stock[idx])
turn=15;cannotSell();assert(#ExposedMembers.WingsProductBids(1,"TRAINING")==0)
-- Native timed luxury deals and map bonus resources never enter the spot market.
assert(#ExposedMembers.WingsProductBids(1,"BOLUS")==0 and #ExposedMembers.WingsProductBids(1,"UNNATURAL_WHALES")==0)
b,s,idx=reset("TRAINING","ROME",true);s.stock[idx]=4
think(0);assert(b.props.WingsProductBid);turn=11;think(0);think(0)
assert(b.stock[idx]==1 and s.stock[idx]==3 and b.gold+s.gold==240)
b,s,idx=reset("TRAINING","ROME",true);s.stock[idx]=3;think(0);assert(not b.props.WingsProductBid)
b,s,idx=reset("AGRO_PRODUCT");s.stock[idx]=1;s.rations.WingsRation1="AGRO_PRODUCT"
think(0);assert(not b.props.WingsProductBid)
b,s,idx=reset("AGRO_PRODUCT");s.stock[idx]=1;think(0);s.rations.WingsRation1="AGRO_PRODUCT"
assert(#ExposedMembers.WingsProductBids(1,"AGRO_PRODUCT")==0)
for _,key in ipairs({"COMMERCIAL_TIME","PACKAGED_TIME","BATTER","WHALE_OIL","SUFFERING","SOLUTION","ENKEPHALIN","HP_BULLETS"}) do
    b,s,idx=reset(key);think(0);assert(not b.props.WingsProductBid,key)
end
local oil,energy=GameInfo.Resources.RESOURCE_WINGS_WHALE_OIL.Index,GameInfo.Resources.RESOURCE_WINGS_ENKEPHALIN.Index
for _,key in ipairs({"WHALE_OIL","ENKEPHALIN"}) do
    b,s,idx=reset(key);b.queue=3;think(0)
    local bid=assert(b.props.WingsProductBid,key)
    assert(bid.product==key and bid.quantity==1 and bid.gold==(key=="WHALE_OIL" and 3 or 4))
    b.stock[key=="WHALE_OIL" and energy or oil]=1
    assert(#ExposedMembers.WingsProductBids(1,key)==0,"existing alternative covers shared slot")
    b.stock={};b.rations.WingsWorkshopFuelEnds=turn+1
    assert(#ExposedMembers.WingsProductBids(1,key)==0,"active workshop")
    b.rations.WingsWorkshopFuelEnds=turn;b.gold=79
    assert(#ExposedMembers.WingsProductBids(1,key)==0,"discretionary fuel leaves cash for other work")
    b.gold=80;assert(#ExposedMembers.WingsProductBids(1,key)==1,"exclusive expiry")
    b.queue=nil;assert(#ExposedMembers.WingsProductBids(1,key)==0,"production ended")
end
b,s,idx=reset("WHALE_OIL");b.queue=3;s.stock[energy]=4;think(0)
assert(b.props.WingsProductBid.product=="ENKEPHALIN","prefer more production per Gold")
b,s,idx=reset("WHALE_OIL");b.queue=3;s.stock[GameInfo.Resources.RESOURCE_WINGS_TRAINING.Index]=1;think(0)
assert(b.props.WingsProductBid.product=="TRAINING","ordinary strategic shortage outranks workshop fuel")
b,s,idx=reset("WHALE_OIL","ROME",true);b.queue=3;s.queue=3;s.stock[oil]=1;think(0)
assert(not b.props.WingsProductBid,"supplier retains its own fuel")
print("PASS: all ten strategic orders, opportunity gates, surplus, gold, cap, peace, consent, stale bids and replay protection")

local luxuries={"MERMAID_PRODUCT","AUGMENTATIONS","BOLUS","HEALING_PRODUCT","ENTERTAINMENT"}
for i,key in ipairs(luxuries) do GameInfo.Resources["RESOURCE_WINGS_"..key]={Index=10+i,Hash=200+i} end
DealItemTypes={RESOURCES=11};DealItemSubTypes={NONE=0}
local bilateral={}
DealManager={GetPlayerDeals=function(pid,sid) assert(pid==0);return bilateral[sid] end}
local function trade(sid,key,started,length,amount,supplier)
    local index=GameInfo.Resources["RESOURCE_WINGS_"..key].Index
    local item={GetValueType=function() return index end,GetAmount=function() return amount end,
        GetDuration=function() return length end,GetEnactedTurn=function() return started end}
    local deal={FindItemsByType=function(_,kind,sub,from)
        assert(kind==11 and sub==0)
        return from==(supplier or sid) and {item} or {}
    end}
    bilateral[sid]=bilateral[sid] or {}
    table.insert(bilateral[sid],deal)
end
local function prepare(key)
    bilateral={}
    local buyer,seller=reset("TRAINING")
    local index=GameInfo.Resources["RESOURCE_WINGS_"..key].Index
    buyer.stock[index]=1
    buyer.rations.WingsRation1="MERMAID_PRODUCT"
    buyer.queue=1
    buyer.props.WingsKNHealingReceipt={turn=turn,hp=10}
    return buyer,seller,index
end
for i,key in ipairs(luxuries) do
    b,s,idx=prepare(key)
    trade(1,key,8,30,1)
    payPremium(0);payPremium(0)
    dofile("WingsOfTheCity/Scripts/WingsProductMarket.lua");payPremium(0)
    local rate=({2,1,2,2,1})[i]
    assert(b.gold==120-rate and s.gold==120+rate and b.stock[idx]==1,key)
    local receipt=ExposedMembers.WingsLuxuryPremiums(1,key).payments[1]
    assert(receipt.gold==rate and receipt.buyer==0 and receipt.seller==1 and receipt.turn==turn)
    assert(#ExposedMembers.WingsLuxuryPremiums(8,key).payments==0)
    turn=38;payPremium(0);assert(b.gold==120-rate,key.." expiry")
end
for _,mode in ipairs({"domestic","export","future","instant","zero","no-use","empty","war","dead","unmet","reserve","human","unavailable"}) do
    b,s,idx=prepare("HEALING_PRODUCT")
    if mode~="domestic" then trade(1,"HEALING_PRODUCT",mode=="future" and 11 or 9,mode=="instant" and 0 or 30,
        mode=="zero" and 0 or 1,mode=="export" and 0 or 1) end
    if mode=="no-use" then b.props.WingsKNHealingReceipt.turn=9
    elseif mode=="empty" then b.stock[idx]=0
    elseif mode=="war" then b.war=true
    elseif mode=="dead" then s.alive=false
    elseif mode=="unmet" then b.known=false
    elseif mode=="reserve" then b.gold=51
    elseif mode=="human" then b.IsHuman=function() return true end end
    local native=DealManager
    if mode=="unavailable" then DealManager=nil end
    local gold=b.gold
    payPremium(0);assert(b.gold==gold and s.gold==120,mode)
    DealManager=native
end
b,s,idx=prepare("MERMAID_PRODUCT")
local third=mkPlayer(2,true,"ROME");Players[2]=third;alive={third,s,b}
trade(2,"MERMAID_PRODUCT",8,30,1);trade(1,"MERMAID_PRODUCT",9,30,1)
b.props.WingsMermaidDebits={{lease="2_8_38",expires=38}}
payPremium(0);assert(third.gold==120 and s.gold==122,"exhausted import")
b.props.WingsMermaidDebits=nil;b.stock[idx]=2;turn=11
payPremium(0);assert(third.gold==122 and s.gold==122,"oldest supplier")
trade(1,"MERMAID_PRODUCT",8,30,1);turn=12
payPremium(0);assert(third.gold==122 and s.gold==124,"one supplier on tied or duplicate deals")
b,s,idx=prepare("TRAINING")
for _,key in ipairs(luxuries) do
    b.stock[GameInfo.Resources["RESOURCE_WINGS_"..key].Index]=1
    trade(1,key,1,30,1)
end
b.gold=54;payPremium(0);assert(b.gold>=52 and s.gold>120 and b.gold+s.gold==174)
turn=11;b.gold=200;b.props.WingsKNHealingReceipt.turn=11
local sellerGold=s.gold
payPremium(0);assert(s.gold-sellerGold<=5 and b.gold+s.gold==200+sellerGold)
print("PASS: five native luxury premiums, actual dated receipts, directional deals, need, duplicate and end-of-deal accounting")
