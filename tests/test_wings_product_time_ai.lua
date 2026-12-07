-- Drive the shipped AI and order handlers with a foreign player's actual stocks.
local callbacks={}
Events=setmetatable({},{__index=function(_,k)return {Add=function(fn)callbacks[k]=fn end} end})
GameEvents=Events
local serial=0
GameInfo=setmetatable({},{__index=function(db,k)
    local rows=setmetatable({},{__index=function(t,name)
        if type(name)~="string" then return end
        serial=serial+1
        local row={Index=serial}
        t[name]=row
        return row
    end})
    db[k]=rows
    return rows
end})
dofile("WingsOfTheCity/Scripts/LT.lua")
local function resource(k)return GameInfo.Resources["RESOURCE_WINGS_"..k].Index end
local energy,time,tech=resource("ENKEPHALIN"),resource("PACKAGED_TIME"),resource("COMMERCIAL_TIME")
local grid=GameInfo.Buildings.BUILDING_WINGS_GRID.Index
local turn,lit,enemy,human=1,false,true,true
local queue,civ=101,"CIVILIZATION_ROME"
local props,cityProps,buildings,flags={},{WingsProductUnpowered=1},{},{}
local amounts={[energy]=1,[time]=3,[tech]=0}
local stock={GetResourceAmount=function(_,id)return amounts[id] or 0 end,
    ChangeResourceAmount=function(_,id,v)amounts[id]=amounts[id]+v end,
    GetResourceStockpileCap=function()return 12 end}
local progress,pillaged,moves,attacks=0,true,0,0
local plot={GetX=function()return 2 end,GetY=function()return 1 end,GetIndex=function()return 11 end,
    GetOwner=function()return 0 end,GetDistrictType=function()return -1 end,
    IsCity=function()return false end,IsImprovementPillaged=function()return pillaged end}
local city={GetID=function()return 4 end,GetOwner=function()return 0 end,GetPopulation=function()return 5 end,
    GetProperty=function(_,k)return cityProps[k] end,SetProperty=function(_,k,v)cityProps[k]=v end,
    GetBuildings=function()return {HasBuilding=function(_,i)return buildings[i]==true end,
        RemoveBuilding=function(_,i)buildings[i]=nil end} end,
    GetBuildQueue=function()return {CurrentlyBuilding=function()return queue end,
        AddProgress=function(_,v)progress=progress+v end,CreateBuilding=function(_,i)buildings[i]=true end} end,
    GetOwnedPlots=function()return {plot} end}
GameInfo.Buildings[101]={Hash=101,Cost=200}
GameInfo.Units[71]={UnitType="UNIT_SWORDSMAN",Combat=30,RangedCombat=0,Bombard=0}
local unit={GetID=function()return 2 end,GetOwner=function()return 0 end,GetType=function()return 71 end,
    GetProperty=function()end,GetDamage=function()return 20 end,GetMaxDamage=function()return 100 end,
    IsDead=function()return false end,IsDelayedDeath=function()return false end,
    GetMovesRemaining=function()return moves end,GetAttacksRemaining=function()return attacks end,
    GetX=function()return 0 end,GetY=function()return 1 end}
local function collection(o)
    return {Members=function()return ipairs({o}) end,FindID=function(_,id)if id==o:GetID() then return o end end}
end
local p={IsMajor=function()return true end,IsHuman=function()return human end,GetID=function()return 0 end,
    GetProperty=function(_,k)return props[k] end,SetProperty=function(_,k,v)props[k]=v end,
    GetUnits=function()return collection(unit) end,GetCities=function()return collection(city) end,
    GetResources=function()return stock end,GetTechs=function()return {HasTech=function()return lit end} end,
    GetDiplomacy=function()return {IsAtWarWith=function(_,pid)return pid==1 end} end}
Players={[0]=p}
PlayerConfigurations={[0]={GetCivilizationTypeName=function()return civ end}}
Game={GetCurrentGameTurn=function()return turn end,GetProperty=function(_,k)return flags[k] end}
ExposedMembers={WingsQueueQuote=function()return 101,200,progress end}
Map={GetPlotCount=function()return 12 end,GetPlotByIndex=function()return plot end,
    GetAdjacentPlot=function(_,_,dir)if dir==0 then return plot end end}
PlayersVisibility={[0]={IsVisible=function()return true end}}
local rival={GetOwner=function()return 1 end,IsDead=function()return false end,IsDelayedDeath=function()return false end}
Units={GetUnitsInPlot=function()return enemy and {rival} or {} end}
ImprovementBuilder={SetImprovementPillaged=function(_,value)pillaged=value end}
UnitManager={RestoreMovement=function()moves=2 end,RestoreUnitAttacks=function()attacks=1 end}
local function advance() turn=turn+1;callbacks.PlayerTurnActivated(0) end
advance()
assert(amounts[time]==3 and amounts[energy]==1 and not buildings[grid])
human=false
advance();callbacks.OnCombatOccurred(0,2)
assert(amounts[time]==3 and amounts[tech]==0 and amounts[energy]==0 and moves==0,"time gates and pre-Electricity fuel")
assert(cityProps.WingsWorkshopFuel=="ENKEPHALIN" and cityProps.WingsWorkshopFuelEnds==turn+3)
flags.WingsTT2=true
advance();assert(progress==20 and amounts[time]==2 and pillaged)
flags.WingsTT4,lit=true,true
amounts[energy]=8
advance();assert(progress==40 and amounts[time]==0 and amounts[tech]==0 and not pillaged,"repair conversion and TT2")
assert(buildings[grid] and amounts[energy]==4,"foreign energy holder powered its unserved city")
amounts[tech]=2;enemy=false
callbacks.OnCombatOccurred(0,2);assert(amounts[tech]==2 and moves==0)
enemy=true;moves,attacks=2,1
callbacks.OnCombatOccurred(0,2);assert(amounts[tech]==2,"never reset full attacks/movement")
moves,attacks=0,0
callbacks.OnCombatOccurred(0,2);assert(amounts[tech]==1 and moves==2 and attacks==1)
moves,attacks=0,0
callbacks.OnCombatOccurred(0,2);assert(amounts[tech]==1 and moves==0,"bounded even on repeat combat")
cityProps.WingsProductUnpowered=nil
queue=nil
for _=1,5 do advance() end
assert(not buildings[grid] and amounts[energy]==4,"no renewal in a supplied city")
local ability,expiry=0,nil
GameInfo.Units[71].UnitType="UNIT_WINGS_EGO_AGENT"
unit.GetAbility=function()return {ChangeAbilityCount=function(_,_,n)ability=ability+n end} end
unit.GetProperty=function()return expiry end
unit.SetProperty=function(_,_,v)expiry=v end
enemy=false;advance();assert(amounts[energy]==4 and ability==0)
enemy=true;advance();assert(amounts[energy]==2 and ability==1 and expiry==turn+3)
advance();assert(amounts[energy]==2 and ability==1,"no duplicate overcharge")
local oil=resource("WHALE_OIL")
amounts[oil]=3;queue=101
advance()
assert(amounts[energy]==2 and amounts[oil]==2 and cityProps.WingsWorkshopFuel=="WHALE_OIL","reserve next agent charge")
callbacks.PlayerTurnActivated(0);advance()
assert(amounts[oil]==2,"shared slot and duplicate callbacks")
enemy=false;amounts[energy]=0;queue=nil
for _=1,3 do advance() end
assert(amounts[oil]==2 and not cityProps.WingsWorkshopFuel,"idle city leaves stocks alone")
civ="CIVILIZATION_WINGS_U";queue=101
props.WingsUBudget={upkeep=4,income=2};props.WingsUOilDebt=2;amounts[oil]=8
advance();assert(amounts[oil]==8 and not cityProps.WingsWorkshopFuel,"fleet debt and next three turns of upkeep")
amounts[oil]=9
advance();assert(amounts[oil]==8 and cityProps.WingsWorkshopFuel=="WHALE_OIL","only surplus oil burned")
civ="CIVILIZATION_ROME";amounts[oil]=0;amounts[energy]=3;cityProps.WingsProductUnpowered=1
for _=1,3 do advance() end
assert(amounts[energy]==3 and not cityProps.WingsWorkshopFuel,"save toward a four-cell grid")
print("Passed foreign AI workshop, fleet and power reserves, grid, repair, queue acceleration, tactical reset, world gates and duplicate events.")
