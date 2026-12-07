-- Exercise the registered gameplay handlers with a human city's saved permit.
local function events()
    return setmetatable({}, {__index=function(t,k)
        local e={}
        function e.Add(callback) e.fire=callback end
        t[k]=e
        return e
    end})
end
Events,GameEvents=events(),events()
Game={GetCurrentGameTurn=function() return 435 end}
GameInfo={Civics={CIVIC_URBANIZATION={Index=1}},Buildings=setmetatable({},{
    __index=function(_,key) return {Index=key} end})}
local props,buildings,plots={},{},{}
local function plot(index,ring)
    local p={ring=ring,available=true,district=-1}
    function p:GetIndex() return index end
    function p:GetDistrictType() return self.district end
    return p
end
plots={plot(10,2),plot(20,1),plot(30,1),plot(40,2)}
local queue={
    CreateBuilding=function(_,k) buildings[k]=true end,
    CreateIncompleteDistrict=function(_,kind,idx)
        for _,p in ipairs(plots) do
            if p:GetIndex()==idx and p.available and not p.blocked then p.district=kind end
        end
    end
}
local city={
    GetID=function() return 11 end, GetOwner=function() return 0 end,
    GetProperty=function(_,k) return props[k] end,
    SetProperty=function(_,k,v) props[k]=v end,
    GetBuildQueue=function() return queue end,
    GetBuildings=function() return {
        HasBuilding=function(_,k) return buildings[k]==true end,
        IsPillaged=function() return false end,
        RemoveBuilding=function(_,k) buildings[k]=nil end} end
}
local cities={FindID=function(_,id) if id==11 then return city end end,
    Members=function() return ipairs({city}) end}
Players={[0]={GetCities=function() return cities end,
    IsMajor=function() return true end,IsAlive=function() return true end,IsHuman=function() return true end,
    GetCulture=function() return {HasCivic=function() return true end} end,
    GetUnits=function() return {Members=function() return ipairs({}) end} end}}
PlayerManager={GetAliveIDs=function() return {0} end}
WingsNest={district=7,project=8,level=function() return 0 end,
    yields=function() return 3,2,3 end,plots=function() return plots end,
    ring=function(_,p) return p.ring end,active=function(p) return p.district==7 end,
    site=function(_,p) return p.available and p.district<0 end,
    center=function() return false end}
include=function() end
dofile("WingsOfTheCity/Scripts/WingsNestGameplay.lua")
local function finish(canceled) Events.CityProjectCompleted.fire(0,11,8,nil,nil,nil,canceled) end
finish(true)
assert(not props.WingsNestPermit and plots[2].district<0)
finish(false)
assert(plots[2].district==7 and props.WingsNestPermit==nil,"human production finished without placing its Nest")
props.WingsNestPermit=0
Events.LoadGameViewStateDone.fire()
assert(plots[3].district==7 and props.WingsNestPermit==nil,"old funded permit was stranded on load")
Events.LoadGameViewStateDone.fire()
assert(plots[1].district<0 and plots[4].district<0,"reload duplicated a Nest")
WingsNestOrder(0,"ns.plan",{cityID=11,plot=40})
finish(false)
assert(plots[4].district==7 and plots[1].district<0,"selected site ignored")
plots[1].blocked=true
finish(false)
assert(props.WingsNestPermit==0 and plots[1].district<0,"failed placement spent the permit")
plots[1].blocked=false
GameEvents.PlayerTurnStartComplete.fire(0)
assert(plots[1].district==7 and props.WingsNestPermit==nil,"funded site never retried")
props.WingsNestPermit=9
Events.LoadGameViewStateDone.fire()
assert(props.WingsNestPermit==nil,"captured permit changed owners")
print("Nest completion, saved permits, site choice, blocked-site retry and reload passed.")
