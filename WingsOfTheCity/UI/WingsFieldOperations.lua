include("WingsContainmentRules")
local rules = WingsContainment
local classes = {"ZAYIN","TETH","HE"}
local department = GameInfo.Buildings.BUILDING_WINGS_CONTAINMENT.Index

function WingsFieldOperations(add,pid,selected,unit)
    if not rules.enabled then return end
    local player, turn = Players[pid], Game.GetCurrentGameTurn()
    local stored, bays = 0, 0
    for _,city in player:GetCities():Members() do
        if rules.operating(city) then
            stored = stored+rules.occupancy(city)
            bays = bays+rules.capacity
        end
    end
    add(Locale.Lookup("LOC_WINGS_CONTAINMENT_TOTAL",stored,bays,stored))
    if selected and selected:GetBuildings():HasBuilding(department) then
        add(Locale.Lookup("LOC_WINGS_CONTAINMENT_CITY",Locale.Lookup(selected:GetName()),rules.occupancy(selected),rules.capacity))
        if not rules.operating(selected) then add(Locale.Lookup("LOC_WINGS_CONTAINMENT_PILLAGED")) end
    end
    local last = player:GetProperty("WingsLastContainment")
    local receiver = last and player:GetCities():FindID(last.cityID)
    if receiver and turn-last.turn <= 2 then
        add(Locale.Lookup("LOC_WINGS_CONTAINMENT_RECENT",classes[last.rank],Locale.Lookup(receiver:GetName())))
    end
    if bays==0 then add(Locale.Lookup("LOC_WINGS_CONTAINMENT_BUILD"))
    elseif stored==bays then add(Locale.Lookup("LOC_WINGS_CONTAINMENT_FULL")) end
    local visible = 0
    for _,idx in ipairs(Game:GetProperty("WingsAbnormalitySites") or {}) do
        local plot = Map.GetPlotByIndex(idx)
        if plot and PlayersVisibility[pid]:IsVisible(plot:GetX(),plot:GetY()) then
            local rank = rules.siteClass(plot)
            if rank then
                visible = visible+1
                local x,y = plot:GetX(),plot:GetY()
                local remaining = rank-rules.progress(plot,turn)
                add(Locale.Lookup("LOC_WINGS_ABNORMALITY_LOCATE",classes[rank],x,y,remaining),
                    function() UI.LookAtPlot(x,y) end)
                if stored<bays and rules.ready(unit,plot,rank,turn) then
                    local city = rules.receivingCity(player,plot)
                    add(Locale.Lookup("LOC_WINGS_ABNORMALITY_ORDER",classes[rank],
                        math.min(remaining,rules.teamStrength(unit)),5*rank,Locale.Lookup(city:GetName())),
                        "ab.subdue",{unitID=unit:GetID(),plot=idx})
                end
            end
        end
    end
    add(Locale.Lookup(visible==0 and "LOC_WINGS_ABNORMALITY_SEARCH" or "LOC_WINGS_ABNORMALITY_INSTRUCTIONS"))
end
