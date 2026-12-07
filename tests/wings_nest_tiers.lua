-- Exercise the same city-level rules used by Operations and by the turn handler.
local offices={G="GENETIC_RESEARCH_LAB",H="BOLUS_LAB",K="TEARFUL_HOME",L="CONTAINMENT",
    S="SEOHUN_GARDEN",U="PORTSHIP",N="GRAND_MAGISIN",R="HATCHERY",T="SYNCHRONIZATION_CLOCK",W="WARP_STATION"}
local wing,tech,project,props,occupied,damaged
Game={GetProperty=function(_,k) return k=="WingsTT2" and project end}
PlayerConfigurations={[0]={GetCivilizationTypeName=function() return "CIVILIZATION_WINGS_"..wing end}}
Players={[0]={
    GetProperty=function(_,k) return props[k] end,
    GetTechs=function() return {HasTech=function() return tech end} end
}}
local city={GetOwner=function()return 0 end,GetProperty=function(_,k)return props[k] end,
    GetBuildings=function() return {
        HasBuilding=function(_,i) return occupied[i]==true end,
        IsPillaged=function(_,i) return damaged[i]==true end
    } end}
local advanced={
    G=function()props.WingsNestDecisive=1 end,H=function()props.WingsPackLocked=1 end,
    K=function()tech=true end,L=function()props.WingsContainedAbnormalities=1 end,
    N=function()props.WingsKNLevel=2 end,R=function()props.WingsNestCloneOwner=0 end,
    S=function()props.WingsGardenFirstHarvestOwner=0 end,U=function()props.WingsUProcessedSites=1 end,
    T=function()project=true end,W=function()props.WingsNestDepartureOwner=0 end
}
for code,office in pairs(offices) do
    wing,tech,project,props,occupied,damaged=code,false,false,{},{},{}
    local id=GameInfo.Buildings["BUILDING_WINGS_"..office].Index
    assert(WingsNest.level(city)==0,code)
    occupied[id]=true
    assert(WingsNest.level(city)==1,code)
    advanced[code]()
    assert(WingsNest.level(city)==2,code)
    damaged[id]=true
    assert(WingsNest.level(city)==(code=='U' and 1 or 0),code)
end
wing="ROME";assert(WingsNest.level(city)==0)
for ring,expected in ipairs({{3,2,3},{2,2,2},{1,1,2}}) do
    for tier=0,2 do
        local g,p,h=WingsNest.yields(ring,tier)
        assert(g==expected[1]+tier and p==expected[2]+tier and h==expected[3]+tier)
    end
end
print("Passed all ten Wing Nest milestones, pillaged offices, ordinary cities and all nine ring/tier yield combinations.")
