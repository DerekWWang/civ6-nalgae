-- Included in both gameplay and Operations. These queries never change game state.
WingsContainment = {}
local rules = WingsContainment
local definition = GameInfo.Improvements.IMPROVEMENT_WINGS_ABNORMALITY
local landmark = definition and definition.Index
rules.enabled = landmark ~= nil
local department = GameInfo.Buildings.BUILDING_WINGS_CONTAINMENT.Index
rules.capacity = 2

function rules.siteClass(plot)
    if not rules.enabled or not plot or plot:GetOwner() >= 0 or plot:GetImprovementType() ~= landmark then return nil end
    local rank = plot:GetProperty("WingsAbnormalityClass")
    if rank == 1 or rank == 2 or rank == 3 then return rank end
end

function rules.progress(plot, turn)
    local last = plot:GetProperty("WingsAbnormalityLastOrder")
    if not last or turn-last > 3 then return 0 end
    return plot:GetProperty("WingsAbnormalityProgress") or 0
end

function rules.occupancy(city)
    return city:GetProperty("WingsContainedAbnormalities") or 0
end

function rules.operating(city)
    local buildings = city:GetBuildings()
    return buildings:HasBuilding(department) and not buildings:IsPillaged(department)
end

function rules.receivingCity(player, plot)
    local best, distance
    for _,city in player:GetCities():Members() do
        if rules.operating(city) and rules.occupancy(city) < rules.capacity then
            local d = Map.GetPlotDistance(city:GetX(),city:GetY(),plot:GetX(),plot:GetY())
            if not best or d < distance or (d == distance and city:GetID() < best:GetID()) then
                best, distance = city, d
            end
        end
    end
    return best
end

function rules.teamStrength(unit)
    if not unit then return 0 end
    local row = GameInfo.Units[unit:GetType()]
    if row.Domain ~= "DOMAIN_LAND" or (row.Combat <= 0 and row.RangedCombat <= 0 and row.Bombard <= 0) then return 0 end
    return row.UnitType:match("^UNIT_WINGS_EGO_AGENT") and 2 or 1
end

function rules.ready(unit, plot, rank, turn)
    return unit and rules.teamStrength(unit) > 0 and not unit:IsEmbarked()
        and unit:GetMovesRemaining() > 0 and unit:GetProperty("WingsLastSuppression") ~= turn
        and unit:GetMaxDamage()-unit:GetDamage() > 5*rank
        and Map.GetPlotDistance(unit:GetX(),unit:GetY(),plot:GetX(),plot:GetY()) <= 1
end
