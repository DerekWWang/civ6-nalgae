-- Exercise the shipped LT order and lifecycle with a foreign Ancient-era city.
local handlers = {}
Events = setmetatable({}, {__index=function(_, key)
    return {Add=function(fn) handlers[key]=fn end}
end})
GameEvents = Events
local nextIndex = 0
local function tableWithIDs()
    return setmetatable({}, {__index=function(db, key)
        nextIndex = nextIndex + 1
        db[key] = {Index=nextIndex}
        return db[key]
    end})
end
GameInfo = {Buildings=tableWithIDs(), Resources=tableWithIDs(), Technologies=tableWithIDs()}
local function id(kind) return GameInfo.Buildings["BUILDING_WINGS_"..kind].Index end
local oil, boxes = GameInfo.Resources.RESOURCE_WINGS_WHALE_OIL.Index, GameInfo.Resources.RESOURCE_WINGS_ENKEPHALIN.Index
local lamp, furnace, grid = id("WORKSHOP_WHALE_OIL"), id("WORKSHOP_ENKEPHALIN"), id("GRID")
local turn, owner, hasElectricity, failGrant = 10, 0, false, false
local held, props, stocks = {}, {}, {[oil]=2, [boxes]=8}
local buildings = {HasBuilding=function(_, index) return held[index] == true end,
    IsPillaged=function() return false end, RemoveBuilding=function(_, index) held[index]=nil end}
local queue = {CreateBuilding=function(_, index) if not failGrant then held[index]=true end end}
local city = {GetID=function() return 7 end, GetOwner=function() return owner end,
    GetProperty=function(_,k) return props[k] end, SetProperty=function(_,k,v) props[k]=v end,
    GetBuildings=function() return buildings end, GetBuildQueue=function() return queue end}
local stock = {GetResourceAmount=function(_,index) return stocks[index] or 0 end,
    ChangeResourceAmount=function(_,index,delta) stocks[index]=stocks[index]+delta end}
local function makePlayer(pid)
    local pprops={}
    return {GetID=function() return pid end, IsMajor=function() return true end, IsHuman=function() return true end,
        GetProperty=function(_,k) return pprops[k] end, SetProperty=function(_,k,v) pprops[k]=v end,
        GetCities=function() return {FindID=function(_,i) if i==7 and owner==pid then return city end end,
            Members=function() return ipairs(owner==pid and {city} or {}) end} end,
        GetUnits=function() return {Members=function() return ipairs({}) end} end,
        GetTechs=function() return {HasTech=function() return hasElectricity end} end, GetResources=function() return stock end}
end
Players = {[0]=makePlayer(0), [1]=makePlayer(1)}
PlayerConfigurations = {[0]={GetCivilizationTypeName=function() return "CIVILIZATION_ROME" end},
    [1]={GetCivilizationTypeName=function() return "CIVILIZATION_GREECE" end}}
PlayerManager = {GetAliveIDs=function() return {0,1} end}
Game = {GetCurrentGameTurn=function() return turn end, GetProperty=function() end}
local function fuel(product,pid,cityID) WingsActionLT(pid or owner, "lt.fuel", {cityID=cityID or 7,product=product}) end
local function generator() WingsActionLT(owner,"lt.grid",{cityID=7}) end
dofile("WingsOfTheCity/Scripts/LT.lua")
fuel("WHALE_OIL",1)
fuel("WHALE_OIL",0,44)
fuel("UNKNOWN")
failGrant=true
fuel("WHALE_OIL")
assert(stocks[oil]==2 and not props.WingsWorkshopFuelEnds,"invalid targets and failed building grants")
failGrant=false
fuel("WHALE_OIL")
assert(held[lamp] and stocks[oil]==1 and props.WingsWorkshopFuel=="WHALE_OIL" and props.WingsWorkshopFuelEnds==13,"Ancient Whale Oil workshop")
fuel("WHALE_OIL")
fuel("ENKEPHALIN")
assert(stocks[oil]==1 and stocks[boxes]==8 and not held[furnace],"one fuel per city")
dofile("WingsOfTheCity/Scripts/LT.lua")
handlers.LoadGameViewStateDone()
fuel("WHALE_OIL")
assert(stocks[oil]==1 and held[lamp] and props.WingsWorkshopFuelEnds==13,"reload preserves one paid duration")
held[lamp]=nil
handlers.LoadGameViewStateDone()
assert(stocks[oil]==1 and held[lamp] and props.WingsWorkshopFuelEnds==13,"restore paid marker without extending the effect")
for t=11,12 do turn=t; handlers.PlayerTurnActivated(0); assert(held[lamp] and not held[furnace]) end
turn=13
handlers.PlayerTurnActivated(0)
assert(not held[lamp] and not props.WingsWorkshopFuel and not props.WingsWorkshopFuelEnds,"expired on exclusive end turn")
fuel("ENKEPHALIN")
assert(held[furnace] and stocks[boxes]==7 and props.WingsWorkshopFuelEnds==16,"Enkephalin workshop")
generator()
assert(not held[grid] and stocks[boxes]==7,"grid still needs Electricity")
hasElectricity,failGrant=true,true
generator()
assert(not props.WingsGridExpiry and stocks[boxes]==7,"failed grid grant")
failGrant=false
generator()
assert(held[grid] and held[furnace] and stocks[boxes]==3 and props.WingsGridExpiry==18,"independent city systems")
generator()
assert(stocks[boxes]==3,"repeated generator order")
owner=1
handlers.CityTransfered(1,7)
assert(not held[furnace] and not props.WingsWorkshopFuel and not props.WingsWorkshopFuelEnds and stocks[boxes]==3,"transfer ends paid workshop")
stocks[oil]=0
fuel("WHALE_OIL")
assert(not held[lamp] and not props.WingsWorkshopFuelEnds and stocks[oil]==0,"empty stock")
print("Passed workshop fuel grants, stock, expiry, repeat orders, reload, capture and independent generator spending.")
