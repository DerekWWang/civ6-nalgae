-- Keep Firaxis's production and Heroes controls, including queue insertion modes.
local heroes=GameConfiguration.GetValue("GAMEMODE_HEROES")
if heroes==true or heroes==1 then
    include("ProductionPanel_Babylon_Heroes")
else
    include("ProductionPanel")
end

local baseGetData=GetData
local baseZoneDistrict=ZoneDistrict
function GetData()
    local data=baseGetData()
    if not data or not data.ProjectItems then return data end
    local selected=UI.GetHeadSelectedCity()
    if selected and Map.GetPlot(selected:GetX(),selected:GetY()):GetProperty("WingsUPortship") then
        for _,entry in ipairs(data.DistrictItems or {}) do
            if entry.Type=="DISTRICT_CITY_CENTER" then
                entry.Name="LOC_WINGS_PORTSHIP_NAME"
                entry.ToolTip=Locale.Lookup("LOC_WINGS_U_PORT_HELP")
            end
        end
    end
    local district=GameInfo.Districts.DISTRICT_WINGS_NEST
    for i,project in ipairs(data.ProjectItems) do
        if project.Type=="PROJECT_NEST_DEVELOPMENT" then
            -- The funding order retains its actual queue cost, turns and failure
            -- reasons. Operations validates the chosen site in synchronized Lua.
            table.remove(data.ProjectItems,i)
            local tooltip=project.ToolTip
            local projectHeading="[NEWLINE]"..Locale.Lookup("LOC_PROJECT_NAME").."[NEWLINE]"
            local start,finish=tooltip:find(projectHeading,1,true)
            if start then
                tooltip=tooltip:sub(1,start-1).."[NEWLINE]"..Locale.Lookup("LOC_DISTRICT_NAME").."[NEWLINE]"..tooltip:sub(finish+1)
            end
            local row={
                Type=district.DistrictType, Name=district.Name, Hash=district.Hash,
                Kind=district.Kind, ToolTip=tooltip, TurnsLeft=project.TurnsLeft,
                Disabled=project.Disabled, Cost=project.Cost, Progress=project.Progress,
                Repair=false, Contaminated=false, ContaminatedTurns=0,
                HasBeenBuilt=false, IsComplete=false, NestFunding=project
            }
            -- Some production panels enumerate internal districts already.
            -- Retain the native entry when it is needed for a repair.
            for j=#data.DistrictItems,1,-1 do
                local existing=data.DistrictItems[j]
                if existing.Type==row.Type and not existing.Repair then table.remove(data.DistrictItems,j) end
            end
            local position=1
            for index,existing in ipairs(data.DistrictItems) do
                if existing.Type=="DISTRICT_CITY_CENTER" then position=index+1; break end
            end
            table.insert(data.DistrictItems,position,row)
            break
        end
    end
    -- A completely built-up city may have no construction permit left to
    -- offer. Its existing district still needs a drawer for Nest buildings.
    for _,entry in ipairs(data.DistrictItems) do
        if entry.Type==district.DistrictType then return data end
    end
    for _,building in ipairs(data.BuildingItems or {}) do
        if building.PrereqDistrict==district.DistrictType then
            table.insert(data.DistrictItems,{
                Type=district.DistrictType, Name=district.Name, Hash=district.Hash,
                Kind=district.Kind, ToolTip=Locale.Lookup(district.Description), TurnsLeft="–",
                Disabled=true, Cost=0, Progress=0, Repair=false, Contaminated=false,
                ContaminatedTurns=0, HasBeenBuilt=true, IsComplete=true, NestDrawerOnly=true
            })
            break
        end
    end
    return data
end

function ZoneDistrict(city,entry)
    if entry.NestDrawerOnly then return end
    if entry.NestFunding then
        AdvanceProject(city,entry.NestFunding)
        CloseAfterNewProduction()
    else
        baseZoneDistrict(city,entry)
    end
end
