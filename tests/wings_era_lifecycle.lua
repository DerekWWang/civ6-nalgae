local start, world = 0, 0
GameInfo.TypeTags = function() return each(tagRows) end
GameInfo.Units, GameInfo.Eras = {}, {}
for i, row in ipairs(unitRows) do
    row.Index = i
    GameInfo.Units[i], GameInfo.Units[row.UnitType] = row, row
end
for i=0,8 do GameInfo.Eras[i]={Index=i} end
GameConfiguration = {GetStartEra=function() return start end}
Game = {GetEras=function() return {GetCurrentEra=function() return world end} end}
local callbacks = {}
Events = setmetatable({}, {__index=function(_,key)
    return {Add=function(fn) callbacks[key]=fn end}
end})
GameEvents=Events
PlayerManager={GetAliveIDs=function() return {0,1} end}
Players={}
for id=0,1 do
    Players[id] = {
        era=0, roster={}, GetEra=function(p) return p.era end,
        GetUnits=function(p) return {Members=function() return ipairs(p.roster) end} end,
    }
end
UnitManager={GetUnit=function(pid,uid) return Players[pid].roster[uid] end}
local fits=0
function WingsRefreshTrainingStrength() fits=fits+1 end
assert(load(equipmentSource))()

local function spawn(id,kind)
    local counts, props = {}, {}
    local ability = {
        GetAbilityCount=function(_,key) return counts[key] or 0 end,
        ChangeAbilityCount=function(_,key,delta) counts[key]=(counts[key] or 0)+delta end,
    }
    local unit={
        GetType=function() return GameInfo.Units[kind].Index end,
        GetOwner=function() return id end,
        GetAbility=function() return ability end,
        GetProperty=function(_,k) return props[k] end,
        kind=kind, counts=counts, props=props,
    }
    table.insert(Players[id].roster,unit)
    callbacks.UnitAddedToMap(id,#Players[id].roster)
    return unit
end

local units={}
for row in each(tagRows) do
    if GameInfo.Units[row.Type] then units[#units+1]=spawn(0,row.Type) end
end
assert(#units==16)
local ordinary=spawn(0,"UNIT_WARRIOR")
local armyBenchmarks={20,35,45,55,65,75,76,85,87}
local function check(unit,tier)
    local bonus,active=0,0
    for key,value in pairs(bonuses) do
        local count=unit.counts[key] or 0
        assert(count==(key=="ABILITY_WINGS_ERA_"..tier and 1 or 0))
        bonus=bonus+value*count
        active=active+count
    end
    assert(active==(tier==0 and 0 or 1))
    local strength=GameInfo.Units[unit.kind].Combat+bonus
    local baseline=armyBenchmarks[tier+1]
    if unit.kind=="UNIT_WINGS_INQUISITOR" then assert(strength+7==baseline+4)
    elseif unit.kind:find("RABBIT") then assert(strength==baseline+5)
    elseif unit.kind:find("HEISHOU") then assert(strength>=baseline+6 and strength<=baseline+10)
    elseif unit.kind:find("EXCISION") then assert(strength==baseline+2)
    else assert(strength==baseline-2) end
end
for tier=0,8 do
    world=tier
    callbacks.GameEraChanged()
    for _,unit in ipairs(units) do check(unit,tier) end
    check(spawn(0,"UNIT_WINGS_INQUISITOR"),tier)
end
assert(not next(ordinary.counts))
start,world=5,0
local mao=spawn(0,"UNIT_WINGS_HEISHOU_MAO")
check(mao,5)
mao.counts.ABILITY_WINGS_GH_ERA_4=1
mao.counts.ABILITY_WINGS_ERA_5=2
mao.counts.ABILITY_WINGS_ERA_1=1
callbacks.LoadGameViewStateDone()
callbacks.LoadGameViewStateDone()
check(mao,5)
assert(mao.counts.ABILITY_WINGS_GH_ERA_4==0)
Players[0].era=7
callbacks.ResearchCompleted(0)
check(mao,7)
local leased=spawn(1,"UNIT_WINGS_RABBIT_INFANTRY")
check(leased,5)
leased.props.WingsRecordOwner=0
leased.props.WingsTrained=true
WingsFitEraEquipment(leased)
check(leased,7)
assert(fits==1)
Players[0].era=8
callbacks.PlayerEraChanged(0,8)
check(leased,8)
callbacks.PlayerTurnStartComplete(1)
check(leased,8)
assert(fits==2)
print("Passed nine era tiers for sixteen unit types, late starts, veterans, recruits, reloads and leased Rabbits.")
