-- Exercise the actual Operations controller with Civ-style recycled row instances.
local function control()
    local c={text="",height=18,x=0,y=0,width=100,wrap=400}
    function c:RegisterCallback(_,fn) self.click=fn end
    function c:SetHide(v) self.hidden=v end
    function c:ChangeParent(v) self.parent=v end
    function c:LocalizeAndSetText(v) self.text=v end
    function c:SetSelected(v) self.selected=v end
    function c:SetText(v) self.text=v end
    function c:SetIcon(v) self.icon=v end
    function c:SetColor(v) self.color=v end
    function c:SetSizeY(v) self.height=v end
    function c:SetOffsetY(v) self.y=v end
    function c:SetOffsetVal(x,y) self.x=x; self.y=y end
    function c:SetWrapWidth(v) self.wrap=v end
    function c:GetSizeX() return #self.text*7 end
    function c:GetSizeY() return self.height end
    function c:SetScrollValue(v) self.scroll=v end
    function c:CalculateSize() end
    function c:CalculateInternalSize() end
    return c
end
local function controls() return setmetatable({},{__index=function(t,k) local v=control();rawset(t,k,v);return v end}) end
Controls=controls()
local count,instances=0,{}
InstanceManager={new=function() return {
    ResetInstances=function() count=0 end,
    GetInstance=function() count=count+1;instances[count]=instances[count] or controls();return instances[count] end
} end}
include=function() end
Mouse={eLClick=1}
local listeners={}
Events=setmetatable({},{__index=function(_,k) return {Add=function(fn)
    listeners[k]=listeners[k] or {}
    table.insert(listeners[k],fn)
end} end})
local function fire(event,...)
    for _,fn in ipairs(listeners[event]) do fn(...) end
end
ContextPtr={SetUpdate=function() end}
Game={GetLocalPlayer=function() return 0 end}
local player={IsTurnActive=function() return true end}
Players={[0]=player}
PlayerConfigurations={[0]={GetCivilizationTypeName=function() return "CIVILIZATION_ROME" end}}
local submits=0
PlayerOperations={EXECUTE_SCRIPT=1}
UI={GetHeadSelectedUnit=function() end,GetHeadSelectedCity=function() end,GetColorValue=function(v) return v end,
    RequestPlayerOperation=function(_,_,args) assert(args.WingsKey=="kn.pack");submits=submits+1 end}
function WingsProductPanel(add,_,_,_,product,all,nav,_,picker,tab)
    if not product then
        add("Solution",function() nav("SOLUTION",all,nil,"trade") end,nil,"ICON_SOLUTION","3 / 12","product","Sell to K Corp")
        add("HP Bullets",function() nav("HP_BULLETS",all) end,nil,"ICON_BULLET","0 / 12","product","1 loaded")
        return
    end
    add(product,nil,nil,"ICON_"..product,"3 / 12","product-heading")
    if tab=="guide" then add("When to use it",nil,nil,nil,nil,"section");return end
    if tab=="trade" then add("Trade through diplomacy");return end
    if picker then add("Back",function() nav(product,all) end);return end
    add("Choose a unit",function() nav(product,all,"unit") end,nil,nil,nil,"target")
    add("Pack", "kn.pack",{})
end
dofile("WingsOfTheCity/UI/WingsOperations.lua")
Controls.Open.click()
assert(Controls.ProductNav.hidden and instances[1].Subtitle.text=="Sell to K Corp" and not instances[1].Subtitle.hidden)
assert(instances[1].Caption.y<instances[1].Subtitle.y and instances[1].Root.height>40)
instances[1].Hit.click()
assert(not Controls.ProductNav.hidden and Controls.TradeProduct.selected)
assert(Controls.DeskTitle.text=="SOLUTION" and Controls.DeskSub.text:match("3 / 12") and submits==0)
assert(instances[1].Subtitle.hidden and instances[1].Hit.hidden)
local fixedHeight=Controls.Sheet.height
Controls.GuideProduct.click()
assert(Controls.GuideProduct.selected and fixedHeight==Controls.Sheet.height and not instances[1].SectionRule.hidden)
Controls.UseProduct.click()
assert(Controls.UseProduct.selected and instances[1].SectionRule.hidden)
instances[1].Hit.click()
assert(instances[1].Caption.text=="Back" and submits==0)
instances[1].Hit.click()
instances[2].Hit.click()
assert(submits==1)
Controls.InventoryBack.click()
instances[2].Hit.click()
assert(Controls.UseProduct.selected and Controls.DeskTitle.text=="HP_BULLETS")
Controls.ProductsTab.click()
assert(Controls.ProductNav.hidden and not Controls.Selection.hidden)
print("Operations navigation, selected tabs, fixed panel height, two-line inventory rows, recycled controls and explicit spending passed.")

-- Normal entry point: the native city's action stack, no map unit selection.
local current,charge,electricity,nextOrder=nil,{},false,nil
Locale={Lookup=function(s) return s end}
Game.GetCurrentGameTurn=function() return 70 end
GameInfo={Resources={},Technologies={TECH_ELECTRICITY={Index=11}},Buildings={BUILDING_WINGS_GRID={Index=12}}}
for i,key in ipairs({"WHALE_OIL","ENKEPHALIN"}) do
    GameInfo.Resources["RESOURCE_WINGS_"..key]={Index=i,ResourceType="RESOURCE_WINGS_"..key,Name=key}
    charge[i]=1
end
function player:GetResources() return {GetResourceAmount=function(_,i) return charge[i] end} end
function player:GetTechs() return {HasTech=function() return electricity end} end
local function city(id,owner)
    return {GetID=function() return id end,GetOwner=function() return owner end,GetName=function() return "City "..id end,
        GetProperty=function() end,GetBuildings=function() return {HasBuilding=function() return false end} end}
end
UI.GetHeadSelectedCity=function() return current end
UI.RequestPlayerOperation=function(_,_,args) nextOrder=args end
local nativeStack=control()
function ContextPtr:LookUpControl(path) if path=="/InGame/CityPanel/ActionStack" then return nativeStack end return Controls.MockHud end
function ContextPtr:SetHide() end
ExposedMembers={}; dofile("WingsOfTheCity/UI/WingsPanelLT.lua")
dofile("WingsOfTheCity/UI/WingsProducts.lua")
current=city(44,0)
fire("LoadScreenClose")
assert(Controls.CityFuelAction.parent==nativeStack and not Controls.CityFuelAction.hidden and Controls.CityFuelFallback.hidden)
Controls.CityFuelButton.click()
assert(Controls.DeskTitle.text=="City 44" and not nextOrder)
local function fuelClick(key)
    for i=1,count do
        if not instances[i].Hit.hidden then
            instances[i].Hit.click()
            if nextOrder and nextOrder.product==key then return instances[i].Hit.click end
        end
    end
    error("Missing city action for "..key)
end
local oldClick=fuelClick("WHALE_OIL")
assert(nextOrder.WingsKey=="lt.fuel" and nextOrder.cityID==44)
fuelClick("ENKEPHALIN")
assert(nextOrder.WingsKey=="lt.fuel" and nextOrder.cityID==44)
nextOrder=nil
current=city(45,0)
oldClick()
assert(not nextOrder and Controls.DeskTitle.text=="City 45")
current=city(99,1)
fire("CitySelectionChanged")
assert(Controls.CityFuelAction.hidden and Controls.Sheet.hidden)
current=city(44,0)
charge[1]=0;charge[2]=0
fire("CitySelectionChanged")
assert(Controls.CityFuelAction.hidden)
print("Selected-city Fuel shortcut passed for native mounting, both pre-Electricity orders, stock, target changes and foreign cities.")
-- After the last copy is spent the city still exposes the running benefit.
function current:GetProperty(k)
    if k=="WingsWorkshopFuelEnds" then return 73 end
    if k=="WingsWorkshopFuel" then return "WHALE_OIL" end
end
fire("CitySelectionChanged")
assert(not Controls.CityFuelAction.hidden)
Controls.CityFuelButton.click()
local running=0
for i=1,count do
    if instances[i].Caption.text:find("3 turns left",1,true) then
        assert(instances[i].Hit.hidden)
        running=running+1
    end
end
assert(running==1)
print("The active city's fuel receipt stays visible with zero copies.")
