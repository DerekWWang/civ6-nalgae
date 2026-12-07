-- Dispatch the shipping callbacks, including foreign completions from stale queues.
local callbacks={}
Events=setmetatable({}, {__index=function(_,k)
    return {Add=function(fn)
        callbacks[k]=callbacks[k] or {}
        table.insert(callbacks[k],fn)
    end}
end})
GameEvents=Events
local function fire(key,...)
    for _,fn in ipairs(callbacks[key]) do fn(...) end
end
local serial=0
GameInfo=setmetatable({}, {__index=function(db,k)
    local rows=setmetatable({}, {
        __call=function() return function() end end,
        __index=function(t,key)
            serial=serial+1
            local row={Index=serial,UnitType=key,ProjectType=key}
            t[key]=row
            return row
        end,
    })
    db[k]=rows
    return rows
end})
GameInfo.Projects[1]={ProjectType="PROJECT_WINGS_CLONE_MATERIAL",Cost=60}
GameInfo.Projects[2]={ProjectType="PROJECT_WINGS_LORD_OF_FLIES"}
GameInfo.Projects[3]={ProjectType="PROJECT_WINGS_MOTH_PRINCESS"}
ExposedMembers={}
Map={GetPlot=function() return nil end}
local building=true
local city={GetX=function() return 1 end,GetY=function() return 2 end,
    GetBuildings=function() return {HasBuilding=function() return building end} end}
Players,PlayerConfigurations={},{}
for id,wing in ipairs({"R","G","H","K","L","N","T","W","ROME"}) do
    local props={}
    Players[id]={
        props=props,GetCities=function() return {FindID=function() return city end} end,
        GetProperty=function(_,k) return props[k] end,SetProperty=function(_,k,v) props[k]=v end,
    }
    PlayerConfigurations[id]={GetCivilizationTypeName=function() return "CIVILIZATION_WINGS_"..wing end}
end
assert(load(ghSource))()
assert(load(rwSource))()
local function complete(pid,project,canceled)
    fire("CityProjectCompleted",pid,10,project,nil,nil,nil,canceled)
end
for id=1,9 do
    for project=1,3 do
        complete(id,project,true)
        complete(id,project,1)
    end
    assert(not next(Players[id].props))
end
for id=1,9 do
    for project=1,3 do complete(id,project,0) end
    local result=Players[id].props
    assert((result.WingsMaterial or 0)==(id==1 and 60 or 0))
    assert((result.WingsPendingUNIT_WINGS_LORD_OF_FLIES==10)==(id==2))
    assert((result.WingsPendingUNIT_WINGS_MOTH_PRINCESS==10)==(id==2))
end
building=false
complete(1,1,false)
assert(Players[1].props.WingsMaterial==60)
print("Passed cloning and both Decisive Weapon callbacks for owners, captured buildings, foreign queues and canceled projects.")

callbacks={}
assert(load(knSource))()
local count,war=0,false
local inquisitor={
    GetType=function() return GameInfo.Units.UNIT_WINGS_INQUISITOR.Index end,
    GetAbility=function() return {
        GetAbilityCount=function() return count end,
        ChangeAbilityCount=function(_,_,change) count=count+change end,
    } end,
}
PlayerManager={GetAliveIDs=function() return {5,6} end}
for _,id in ipairs({5,6}) do
    local roster=id==6 and {inquisitor} or {}
    Players[id].GetID=function() return id end
    Players[id].GetUnits=function() return {Members=function() return ipairs(roster) end} end
    Players[id].IsBarbarian=function() return false end
    Players[id].GetDiplomacy=function() return {IsAtWarWith=function() return war end} end
end
war=true
fire("DiplomacyDeclareWar",5,6)
fire("DiplomacyDeclareWar",6,5)
assert(count==1)
war=false
fire("DiplomacyMakePeace",6,5)
assert(count==0)
print("Passed Inquisitor wartime bonus on declaration, duplicate notification and peace.")
