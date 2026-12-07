-- Keep the tooltip responsible for the active ruleset and game mode.
if Modding.IsModActive("521b8777-0977-4859-a5ee-3e411a732e5c") then
    include("DL_PlotToolTip")
else
    local clans = GameConfiguration.GetValue("GAMEMODE_BARBARIAN_CLANS")
    if clans == true or clans == 1 then
        include("PlotToolTip_Expansion2_BarbarianClansMode")
    else
        include("PlotToolTip_Expansion2")
    end
end

local baseFetchAdditionalData = FetchAdditionalData
function FetchAdditionalData(plot, data)
    baseFetchAdditionalData(plot, data)
    data.WingsGreatLakes=plot:GetProperty("WingsUGreatLakes")
    data.WingsPortship=plot:GetProperty("WingsUPortship")
    if not data.IsCity then return end

    -- These arrays share an index, including the one used for Great Work slots.
    for i = #data.BuildingTypes, 1, -1 do
        local building = GameInfo.Buildings[data.BuildingTypes[i]]
        local kind=building and building.BuildingType or ""
        if building and building.InternalOnly and (kind:match("^BUILDING_WINGS_NEST_") or
            kind:match("^BUILDING_WINGS_U_") or kind:match("^BUILDING_WINGS_WORKSHOP_") or kind=="BUILDING_WINGS_SEALIFE_WORKS") then
            table.remove(data.BuildingTypes, i)
            table.remove(data.BuildingNames, i)
            table.remove(data.BuildingsPillaged, i)
        end
    end

    -- A city center alone does not give a foreign observer sight of all its districts.
    local observer = Game.GetLocalObserver()
    if not data.OwnerCity or (observer ~= data.Owner and observer ~= PlayerTypes.OBSERVER) then return end

    local nest = GameInfo.Districts.DISTRICT_WINGS_NEST
    local count = 0
    for _, district in data.OwnerCity:GetDistricts():Members() do
        if district:GetType() == nest.Index and district:IsComplete() then
            count = count + 1
        end
    end
    data.WingsCompletedNests = count
end

local baseGetDetails = GetDetails
function GetDetails(data)
    local details = baseGetDetails(data)
    if data.WingsCompletedNests ~= nil then
        table.insert(details, Locale.Lookup("LOC_WINGS_PLOT_NEST_COUNT", data.WingsCompletedNests))
    end
    if data.WingsGreatLakes then table.insert(details,Locale.Lookup("LOC_WINGS_GREAT_LAKES_NAME")) end
    if data.WingsPortship then table.insert(details,Locale.Lookup("LOC_WINGS_PORTSHIP_NAME")) end
    return details
end
