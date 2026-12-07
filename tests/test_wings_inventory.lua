-- Exercise the inventory through the same row callback the Operations sheet uses.
local quantities,properties,world={},{},{}
local civ="ROME"
local citySlots={}
local machine,electricity=false,false
local troops={}
local resources=setmetatable({},{__index=function(rows,key)
    local product=key:match("^RESOURCE_WINGS_(.+)$")
    local row={Index=product,Name=product,ResourceClassType="RESOURCECLASS_STRATEGIC"}
    rows[key]=row
    return row
end})
GameInfo={Resources=resources,Buildings={BUILDING_WINGS_OPERATING_MACHINE={Index=1}},Technologies={TECH_ELECTRICITY={Index=1}}}
Game={GetProperty=function(_,k) return world[k] end,GetCurrentGameTurn=function() return 40 end}
Locale={Lookup=function(text) return text end}
PlayerConfigurations={[0]={GetCivilizationTypeName=function() return "CIVILIZATION_WINGS_"..civ end}}
local function collection(objects)
    return {Members=function() return ipairs(objects) end}
end
local city={GetProperty=function(_,key) return citySlots[key] end,
    GetBuildings=function() return {HasBuilding=function() return machine end} end}
Players={[0]={
    GetUnits=function() return collection(troops) end,
    GetCities=function() return collection({city}) end,
    GetTechs=function() return {HasTech=function() return electricity end} end,
    GetProperty=function(_,key) return properties[key] end,
    GetResources=function() return {GetResourceAmount=function(_,key) return quantities[key] or 0 end} end,
}}
ExposedMembers={WingsResourceCapacity=function() return 12 end,
    WingsProductBids=function() return {{product="SUFFERING"}} end}
function WingsHasUnitAbility(u) return u.armed end
dofile("WingsOfTheCity/UI/WingsProducts.lua")
local function panel(catalog)
    local rows,selected={},nil
    WingsProductPanel(function(label,open,_,icon,value,role,subtitle)
        if role~="product" then return end
        local key=icon:match("^ICON_RESOURCE_WINGS_(.+)$")
        assert(type(subtitle)=="string" and #subtitle>0,key)
        open()
        assert(selected[1]==key and selected[2]==catalog,key)
        rows[key]={label=label,value=value,subtitle=subtitle}
    end,0,nil,nil,nil,catalog,function(...) selected={...} end)
    return rows
end
local function contains(text,sought) assert(text:find(sought,1,true),text.." should contain "..sought) end
local all=panel(true)
local count=0
for _ in pairs(all) do count=count+1 end
assert(count==15)
contains(all.SUFFERING.label,"LOC_WINGS_MARKET_BUYER")
contains(all.SOLUTION.subtitle,"Sell whole units to K Corp")
contains(all.BATTER.subtitle,"Sell to N Corp")
contains(all.PACKAGED_TIME.subtitle,"TT2 needed")
contains(all.PACKAGED_TIME.subtitle,"TT4 needed")
contains(all.COMMERCIAL_TIME.subtitle,"After T Corp completes TT4")
contains(all.ENKEPHALIN.subtitle,"After Electricity")
world.WingsTT2=true
civ="T"
contains(panel(true).PACKAGED_TIME.subtitle,"Convert 1")
civ="ROME"
contains(panel(true).PACKAGED_TIME.subtitle,"TT4 needed")
world.WingsTT4=true
contains(panel(true).COMMERCIAL_TIME.subtitle,"Spend 1")
world.WingsFoodLeases={{buyer=0,active=true,ends=41},{buyer=0,active=true,ends=42},{buyer=0,active=true,ends=40}}
citySlots.WingsRation1="AGRO_PRODUCT"
properties.WingsMermaidDebits={{expires=41}}
quantities.ENTERTAINMENT=4
machine=true
quantities.HEALING_PRODUCT=11
properties.WingsKNHalf_SUFFERING=1
local function soldier(damage)
    return {armed=true,GetCombat=function() return 20 end,GetDamage=function() return damage end,GetMaxDamage=function() return 100 end}
end
troops={soldier(50),soldier(51)}
local held=panel(false)
contains(held.AGRO_PRODUCT.value,"+2 leased")
contains(held.AGRO_PRODUCT.subtitle,"1 free to assign")
contains(held.MERMAID_PRODUCT.subtitle,"0 free, 1 spent")
contains(held.HP_BULLETS.label,"2 loaded")
contains(held.HP_BULLETS.subtitle,"1 ready to fire")
contains(held.ENTERTAINMENT.subtitle,"2 spare · +12 Amenities, +4 Gold next turn")
contains(held.ENTERTAINMENT.subtitle,"2 in machines give +8 Amenities, +4 Gold, +6 Tourism")
contains(held.HEALING_PRODUCT.subtitle,"100% of max HP")
contains(held.SUFFERING.value,"0.5")
civ="K"
local medical=panel(false)
contains(medical.SOLUTION.subtitle,"load a combat unit")
contains(medical.SUFFERING.subtitle,"2 Suffering into 1 Solution")
contains(medical.HEALING_PRODUCT.subtitle,"35%")
civ="U"
properties.WingsUBudget={income=3,upkeep=7}
contains(panel(false).WHALE_OIL.subtitle,"Fleet uses 7 Oil per turn. Whale harvest adds 3 per turn")
print("Inventory subtitles, navigation, half units, ration leases, exhausted imports, loaded bullets, machines and protocol gates passed.")
