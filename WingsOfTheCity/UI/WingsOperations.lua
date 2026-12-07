include("WingsTrainingRules")
include("InstanceManager")
include("WingsPanelGH")
include("WingsPanelKN")
include("WingsPanelRW")
include("WingsPanelLT")
include("WingsPanelS")
include("WingsPanelU")
include("WingsProducts")
local desks={
 G={"Genetics Directorate","Augmentation inventory","Gene lab","COLOR_STANDARD_RED_LT"},
 H={"Bolus Apothecary","Treatment inventory","Heishou packs","COLOR_STANDARD_GREEN_LT"},
 K={"Ampule Dispensary","Solution reserves and HP Bullets","Medical orders","COLOR_STANDARD_GREEN_MD"},
 L={"Containment Control","Enkephalin reserves","Containment","COLOR_STANDARD_YELLOW_LT"},
 N={"Grand Magasin","Canned experiences and Experience Batter","Magasin orders","COLOR_STANDARD_RED_MD"},
 R={"Fourth Pack Command","Clone material and Hatchery registrations","Hatchery","COLOR_STANDARD_ORANGE_MD"},
 S={"Seohun Court","Garden harvests and food allocations","Land grants","COLOR_STANDARD_YELLOW_LT"},
 T={"Time Administration","Time deposits and industrial protocols","Time orders","COLOR_STANDARD_YELLOW_MD"},
 U={"Great Lake Port Authority","Whale Oil and marine products","Fleet orders","COLOR_STANDARD_BLUE_LT"},
 W={"WARP Dispatch","Station kits and transport contracts","Dispatch","COLOR_STANDARD_BLUE_MD"}
}
include("WingsNestPanel")
local rows = InstanceManager:new("WingsOperationRow","Root",Controls.Rows)
local open = false
local refreshTime = 0
local page,detail,showAll,picker = "products",nil,false,nil
local productTab = "use"
local function deskStatus(wing,p,city,unit)
    local function amount(id)
        return p:GetResources():GetResourceAmount(GameInfo.Resources["RESOURCE_WINGS_"..id].Index)
    end
    if wing=="S" then
        local count=p:GetProperty("WingsSWorkedBonus") or 0
        return count.." bonus tiles worked   ·   "..amount("AGRO_PRODUCT").." packaged products"
    elseif wing=="U" then
        local budget=p:GetProperty("WingsUBudget") or {}
        return amount("WHALE_OIL").." Whale Oil   ·   +"..(budget.income or 0).." harvest   /   "..(budget.upkeep or 0).." upkeep"
    elseif wing=="G" then return amount("AUGMENTATIONS").." augmentation copies   ·   +"..(2*amount("AUGMENTATIONS")).."% Production"
    elseif wing=="H" then
        local branch=city and city:GetProperty("WingsPackBranch")
        return amount("BOLUS").." Bolus Treatments"..(branch and "   ·   Local pack: "..tostring(branch) or "")
    elseif wing=="K" then
        local solution=amount("SOLUTION")+(p:GetProperty("WingsKNHalf_SOLUTION") or 0)/2
        return string.format("Empire stock · %g Solution   /   %d packaged HP Bullets",solution,amount("HP_BULLETS"))
    elseif wing=="N" then return amount("BATTER").." Experience Batter   ·   "..(amount("ENTERTAINMENT")+amount("TRAINING")).." canned memories"
    elseif wing=="R" then return (p:GetProperty("WingsMaterial") or 0).." cloning material available"
    elseif wing=="W" then return (p:GetProperty("WingsKits") or 0).." station kits ready for deployment"
    elseif wing=="T" then return amount("PACKAGED_TIME").." Packaged Time   ·   "..(Game:GetProperty("WingsTT4") and "TT4 online" or Game:GetProperty("WingsTT2") and "TT2 online" or "TT2 pending")
    elseif wing=="L" then
        local count=0
        for _,c in p:GetCities():Members() do count=count+(c:GetProperty("WingsContainedAbnormalities") or 0) end
        return count.." contained Abnormalities   ·   "..amount("ENKEPHALIN").." Enkephalin"
    end
end
local function navigate(nextPage,nextDetail,nextAll,nextPicker,tab)
    productTab=tab or "use"
    page,detail,showAll,picker=nextPage,nextDetail,nextAll or false,nextPicker
    WingsRefreshPanel()
    Controls.Scroll:SetScrollValue(0)
end
local cityActionStack
local function ownedSelectedCity()
    local city=UI.GetHeadSelectedCity()
    if city and city:GetOwner()==Game.GetLocalPlayer() then return city end
end
local function refreshCityFuelButton()
    local city=ownedSelectedCity()
    local visible=false
    if city then
        local resources=Players[city:GetOwner()]:GetResources()
        visible=resources:GetResourceAmount(GameInfo.Resources.RESOURCE_WINGS_WHALE_OIL.Index)>0
            or resources:GetResourceAmount(GameInfo.Resources.RESOURCE_WINGS_ENKEPHALIN.Index)>0
            or city:GetProperty("WingsWorkshopFuelEnds")~=nil or city:GetProperty("WingsGridExpiry")~=nil
    end
    Controls.CityFuelAction:SetHide(not visible or not cityActionStack)
    Controls.CityFuelFallback:SetHide(not visible or cityActionStack~=nil)
    if cityActionStack then cityActionStack:CalculateSize() end
end
local function openCityFuel()
    if not ownedSelectedCity() then return end
    open=true
    Controls.Sheet:SetHide(false)
    navigate("fuel")
end
Controls.CityFuelButton:RegisterCallback(Mouse.eLClick,openCityFuel)
Controls.CityFuelFallback:RegisterCallback(Mouse.eLClick,openCityFuel)
-- InGame loads every AddUserInterfaces context hidden under an unsized container.
-- Mount these map controls in the sized HUD so the player can open Operations.
local function mountOperations()
    local hud=ContextPtr:LookUpControl("/InGame/WorldViewControls")
    if hud then
        Controls.OperationsHUD:ChangeParent(hud)
        ContextPtr:SetHide(false)
        cityActionStack=ContextPtr:LookUpControl("/InGame/CityPanel/ActionStack")
        if cityActionStack then Controls.CityFuelAction:ChangeParent(cityActionStack) end
        refreshCityFuelButton()
    end
end
Events.LoadScreenClose.Add(mountOperations)
function WingsSubmit(key,args)
    local pid = Game.GetLocalPlayer()
    if pid < 0 or not Players[pid]:IsTurnActive() then return end
    args = args or {}
    args.OnStart = "WingsIssueOrder"
    args.WingsKey = key
    UI.RequestPlayerOperation(pid,PlayerOperations.EXECUTE_SCRIPT,args)
    refreshTime = 0.3
end
function WingsClosePanel()
    open = false
    Controls.Sheet:SetHide(true)
end
function WingsRefreshPanel()
    if not open then return end
    local pid = Game.GetLocalPlayer()
    if pid < 0 or not Players[pid] then WingsClosePanel() return end
    if page=="fuel" and not ownedSelectedCity() then WingsClosePanel();return end
    local productOpen = page=="products" and detail~=nil
    local selectedCity,unit = UI.GetHeadSelectedCity(),UI.GetHeadSelectedUnit()
    local city = selectedCity
    if unit and unit:GetOwner() ~= pid then unit=nil end
    if city and city:GetOwner() ~= pid then city=nil end
    if not city and unit then
        local tileCity = Cities.GetCityInPlot(unit:GetX(),unit:GetY())
        if tileCity and tileCity:GetOwner()==pid then city=tileCity end
    end
    local cfg=PlayerConfigurations[pid]
    local wing=cfg:GetCivilizationTypeName():match("^CIVILIZATION_WINGS_(%u)$")
    local desk=desks[wing] or {"Trade Office","Imported products and city allocations","Field orders","COLOR_STANDARD_WHITE_LT"}
    Controls.DeskSeal:SetIcon("ICON_"..cfg:GetCivilizationTypeName(),44)
    Controls.DeskTitle:SetText(desk[1])
    Controls.DeskSub:SetText(deskStatus(wing,Players[pid],city,unit) or desk[2])
    Controls.DeskAccent:SetColor(UI.GetColorValue(desk[4]))
    Controls.OrdersTab:SetText(desk[3])
    Controls.CitiesTab:SetSelected(page=="cities")
    Controls.ContractsTab:SetSelected(page=="contracts")
    rows:ResetInstances()
    local count = 0
    local function add(label,key,args,icon,value,role,subtitle)
        if role=="product-heading" then
            Controls.DeskTitle:SetText(label)
            Controls.DeskSub:SetText("Empire stock   "..value)
            Controls.DeskSeal:SetIcon(icon,38)
            return
        end
        local r = rows:GetInstance()
        local section=role=="section"
        local left=icon and 48 or (section and 14 or 10)
        r.SectionRule:SetHide(not section)
        if section then r.SectionRule:SetColor(UI.GetColorValue(desk[4])) end
        r.ProductIcon:SetHide(icon==nil)
        if icon then r.ProductIcon:SetIcon(icon,32) end
        r.Quantity:SetText(value or "")
        -- A leased quantity can be substantially wider than a simple balance.
        local quantityWidth=value and r.Quantity:GetSizeX()+12 or 0
        r.Caption:SetWrapWidth(math.max(130,465-left-quantityWidth))
        r.Caption:SetText(label)
        local titleHeight=r.Caption:GetSizeY()
        r.Subtitle:SetHide(not subtitle)
        local height
        if subtitle then
            r.Subtitle:SetWrapWidth(467-left)
            r.Subtitle:SetText(subtitle)
            r.Subtitle:SetOffsetVal(left,7+titleHeight+2)
            height=titleHeight+r.Subtitle:GetSizeY()+16
            r.Caption:SetOffsetVal(left,7)
            r.Quantity:SetOffsetY(math.floor((titleHeight-height)/2)+7)
        else
            height=math.max(icon and 40 or 32,titleHeight+12)
            r.Caption:SetOffsetVal(left,math.floor((height-titleHeight)/2))
            r.Quantity:SetOffsetY(0)
        end
        r.Root:SetSizeY(height)
        r.Hit:SetHide(key==nil)
        r.Hit:RegisterCallback(Mouse.eLClick,function()
            if type(key)=="function" then key()
            elseif key then
                if page=="fuel" then
                    local current=ownedSelectedCity()
                    if not current or current:GetID()~=args.cityID then WingsRefreshPanel();return end
                end
                WingsSubmit(key,args)
            end
        end)
        count=count+1
    end
    local context = {}
    if city then table.insert(context,"City · "..Locale.Lookup(city:GetName())) end
    if unit then table.insert(context,"Unit · "..Locale.Lookup(unit:GetName())) end
    Controls.ProductNav:SetHide(not productOpen)
    Controls.Selection:SetHide(productOpen)
    Controls.UseProduct:SetSelected(productTab=="use")
    Controls.TradeProduct:SetSelected(productTab=="trade")
    Controls.GuideProduct:SetSelected(productTab=="guide")
    Controls.Selection:SetText(page=="products" and (showAll and "All suppliers" or "Your products") or
        (#context>0 and table.concat(context,"  /  ") or "No city or unit selected"))
    Controls.ProductsTab:SetSelected(page=="products")
    Controls.OrdersTab:SetSelected(page=="orders")
    if page=="products" then
        WingsProductPanel(add,pid,city,unit,detail,showAll,
            function(key,all,mode,tab) navigate("products",key,all,mode,tab) end,
            function() navigate("orders") end,picker,productTab)
    elseif page=="fuel" then
        Controls.DeskTitle:SetText(Locale.Lookup(city:GetName()))
        Controls.DeskSub:LocalizeAndSetText("LOC_WINGS_CITY_FUEL")
        Controls.Selection:LocalizeAndSetText("LOC_WINGS_CITY_FUEL_STOCK")
        local shown={}
        local function fuelRow(label,key,args)
            if not key and shown[label] then return end
            shown[label]=true
            add(label,key,args)
        end
        for _,fuel in ipairs({"WHALE_OIL","ENKEPHALIN"}) do
            local res=GameInfo.Resources["RESOURCE_WINGS_"..fuel]
            local qty=Players[pid]:GetResources():GetResourceAmount(res.Index)
            add(Locale.Lookup(res.Name),nil,nil,"ICON_"..res.ResourceType,tostring(qty),"section")
            WingsCityFuelOptions(fuelRow,pid,city,fuel)
        end
    elseif page=="cities" then
        if city then WingsNestPanel(add,pid,city,unit)
        else add("Select a city to inspect its Nests, place a funded district or hire a Fixer.") end
    elseif page=="contracts" then
        WingsPanelRW(add,pid,city,unit)
    else
        local panels={G=WingsPanelGH,H=WingsPanelGH,K=WingsPanelKN,N=WingsPanelKN,
            R=WingsPanelRW,W=WingsPanelRW,T=WingsPanelLT,L=WingsPanelLT,S=WingsPanelS,U=WingsPanelU}
        if panels[wing] then panels[wing](add,pid,city,unit) end
        if wing=="K" then
            add("Manage HP Bullets and equipped units",function() navigate("products","HP_BULLETS") end)
        end
        if count==0 then add("Select one of your cities or units to see its available orders.") end
    end
    if count==0 then add("No corporate orders available for this selection.") end
    Controls.Rows:CalculateSize()
    local top=productOpen and 134 or 129
    local limit=502-top
    -- Keep the navigation stationary when switching between short and long pages.
    local visibleHeight=page=="products" and limit or math.max(90,math.min(limit,Controls.Rows:GetSizeY()+6))
    Controls.Scroll:SetOffsetY(top)
    Controls.Scroll:SetSizeY(visibleHeight)
    Controls.Sheet:SetSizeY(top+visibleHeight+17)
    Controls.Scroll:CalculateInternalSize()
end
Controls.InventoryBack:RegisterCallback(Mouse.eLClick,function() navigate("products",nil,showAll) end)
Controls.UseProduct:RegisterCallback(Mouse.eLClick,function() navigate("products",detail,showAll,nil,"use") end)
Controls.TradeProduct:RegisterCallback(Mouse.eLClick,function() navigate("products",detail,showAll,nil,"trade") end)
Controls.GuideProduct:RegisterCallback(Mouse.eLClick,function() navigate("products",detail,showAll,nil,"guide") end)
Controls.CitiesTab:RegisterCallback(Mouse.eLClick,function() navigate("cities") end)
Controls.ContractsTab:RegisterCallback(Mouse.eLClick,function() navigate("contracts") end)
Controls.ProductsTab:RegisterCallback(Mouse.eLClick,function() navigate("products") end)
Controls.OrdersTab:RegisterCallback(Mouse.eLClick,function() navigate("orders") end)
Controls.Open:RegisterCallback(Mouse.eLClick,function()
    if open then WingsClosePanel() else
        open=true
        Controls.Sheet:SetHide(false)
        if page=="fuel" then navigate("products") else WingsRefreshPanel() end
    end
end)
Controls.Close:RegisterCallback(Mouse.eLClick,WingsClosePanel)
Events.UnitSelectionChanged.Add(WingsRefreshPanel)
Events.CitySelectionChanged.Add(WingsRefreshPanel)
Events.CitySelectionChanged.Add(refreshCityFuelButton)
Events.LocalPlayerChanged.Add(refreshCityFuelButton)
Events.LocalPlayerTurnBegin.Add(refreshCityFuelButton)
Events.PlayerResourceChanged.Add(function(pid,index)
    if pid==Game.GetLocalPlayer() and (index==GameInfo.Resources.RESOURCE_WINGS_WHALE_OIL.Index or
            index==GameInfo.Resources.RESOURCE_WINGS_ENKEPHALIN.Index) then refreshCityFuelButton() end
end)
local function refreshLocalStock(pid)
    if open and pid==Game.GetLocalPlayer() then refreshTime=0.1 end
end
Events.UnitMoveComplete.Add(refreshLocalStock)
Events.UnitDamageChanged.Add(refreshLocalStock)
Events.UnitRemovedFromMap.Add(refreshLocalStock)
Events.PlayerResourceChanged.Add(refreshLocalStock)
Events.LocalPlayerTurnEnd.Add(WingsClosePanel)
Events.LocalPlayerTurnBegin.Add(WingsRefreshPanel)
ContextPtr:SetUpdate(function(delta)
    WingsTickBrand(delta)
    if open and refreshTime>0 then
        refreshTime=refreshTime-delta
        if refreshTime<=0 then WingsRefreshPanel() end
    end
end)
print("Wings of the City: operations loaded.")

include("WingsDealControls")
include("WingsLeaderScene")
include("WingsTrainingButton")
include("WingsMedicalButton")
