-- Extend the active Gathering Storm screen, retaining its native card editor.
include("GovernmentScreen_Expansion2")
local brand = "POLICY_WINGS_BRAND_OF_NOBI"
local function localS()
    local pid = Game.GetLocalPlayer()
    local cfg = pid >= 0 and PlayerConfigurations[pid]
    if cfg and cfg:GetCivilizationTypeName() == "CIVILIZATION_WINGS_S" then return Players[pid] end
end

local function blocked(typeName)
    local gov = GameInfo.Governments[typeName]
    return gov and (gov.Tier == "Tier3" or gov.Tier == "Tier4") and localS()
end

local showGovernment = RealizeGovernmentInstance
function RealizeGovernmentInstance(typeName, inst, pedia)
    local slots = showGovernment(typeName,inst,pedia)
    if blocked(typeName) then
        inst.Top:ClearCallback(Mouse.eLClick)
        inst.Disabled:SetHide(false)
        inst.UnlockedIcon:SetHide(false)
        inst.UnlockedIcon:SetToolTipString(Locale.Lookup("LOC_WINGS_S_MONARCHY_LIMIT"))
    end
    return slots
end
local selectGovernment = OnGovernmentSelected
function OnGovernmentSelected(typeName)
    if not blocked(typeName) then return selectGovernment(typeName) end
end

local reserved
local populate = PopulateLivePlayerData
local setCard = SetActivePolicyAtSlotIndex
local removeCard = RemoveActivePolicyAtSlotIndex
function PopulateLivePlayerData(pid)
    populate(pid)
    reserved = nil
    if pid ~= Game.GetLocalPlayer() or not localS() then return end
    local culture = Players[pid]:GetCulture()
    local previous
    for i=0,culture:GetNumPolicySlots()-1 do
        if not reserved and culture:GetSlotType(i) == GameInfo.GovernmentSlots.SLOT_WILDCARD.Index then reserved = i end
        local equipped = GameInfo.Policies[culture:GetSlotPolicy(i)]
        if equipped and equipped.PolicyType == brand then previous = i end
    end
    if reserved and previous ~= reserved then
        if previous then removeCard(previous) end
        setCard(reserved,brand)
    end
end
function SetActivePolicyAtSlotIndex(i,policy)
    if reserved and (i == reserved or policy == brand) then return end
    return setCard(i,policy)
end
function RemoveActivePolicyAtSlotIndex(i)
    if i ~= reserved then return removeCard(i) end
end
local realizeCard = RealizePolicyCard
function RealizePolicyCard(card,policy)
    realizeCard(card,policy)
    if card.Draggable and policy == brand and localS() then card.Draggable:SetDisabled(true) end
end
