-- Exercise the synchronized transport order that advances W Corp's city milestone.
local noop=function()end
Events=setmetatable({}, {__index=function() return {Add=noop} end});GameEvents=Events
Game={GetCurrentGameTurn=function()return 32 end}
GameInfo={Buildings={BUILDING_WINGS_WARP_STATION={Index=8}},Units={[1]={Domain="DOMAIN_LAND",UnitType="UNIT_WARRIOR"}}}
local function station()
    local state={WingsOperator=0}
    return {GetOwner=function()return 0 end,GetProperty=function(_,k)return state[k] end,
        SetProperty=function(_,k,v)state[k]=v end,GetBuildings=function()return {HasBuilding=function(_,id)return id==8 end} end}
end
local origin,dest=station(),station()
local blocked=false
local at,moves=0,4
local u={GetX=function()return at end,GetY=function()return 0 end,GetMovesRemaining=function()return moves end,
    GetType=function()return 1 end,GetProperty=function()end}
local plots={}
for i=0,1 do plots[i]={GetX=function()return i end,GetY=function()return 0 end,GetIndex=function()return i end,
    IsImpassable=function()return false end,IsWater=function()return false end} end
Map={GetPlotCount=function()return 2 end,GetPlotByIndex=function(i)return plots[i] end,GetPlot=function(i)return plots[i] end}
Players={[0]={GetUnits=function()return {FindID=function()return u end} end,
    GetDiplomacy=function()return {IsAtWarWith=function()return false end} end}}
CityManager={GetCityAt=function(x) return x==0 and origin or dest end}
Units={GetUnitsInPlot=function()return {} end}
UnitManager={PlaceUnit=function(_,x) if not blocked then at=x end end,ChangeMovesRemaining=function(_,delta)moves=moves+delta end}
dofile("WingsOfTheCity/Scripts/RW.lua")
local function jump() WingsActionRW(0,"rwJump",{id=4,plot=1}) end
blocked=true;jump();assert(at==0 and moves==4 and origin:GetProperty("WingsNestDepartureOwner")==nil)
blocked=false;jump();assert(at==1 and moves==3 and origin:GetProperty("WingsNestDepartureOwner")==0)
assert(dest:GetProperty("WingsNestDepartureOwner")==nil)
for i=2,3 do at=0;jump();assert(at==1) end
at=0;jump();assert(at==0 and moves==1 and origin:GetProperty("WingsDepartCount")==3)
print("Passed safe station travel, failed placement rollback, city-local milestone, movement cost and the three-departure limit.")
