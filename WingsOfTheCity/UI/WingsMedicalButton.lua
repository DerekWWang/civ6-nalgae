-- Render a loaded charge from the unit ability that kn.equip and kn.heal mutate.
-- Stock held by the empire does not imply that a particular unit is equipped.
local bulletAbility = "ABILITY_WINGS_HP_BULLET"
local badgeByRoot = {}
local flagsDirty = true
local actionStack, parentStack
local function stock(player, name)
    return player:GetResources():GetResourceAmount(GameInfo.Resources["RESOURCE_WINGS_"..name].Index)
end

local function selectedAction()
    local pid = Game.GetLocalPlayer()
    local player = Players[pid]
    local unit = UI.GetHeadSelectedUnit()
    if not player or not unit or unit:GetOwner() ~= pid then return end
    if WingsHasUnitAbility(unit, bulletAbility) then
        if unit:GetDamage() > unit:GetMaxDamage()/2 then
            return unit, "kn.heal", nil, "LOC_WINGS_BULLET_FIRE"
        end
        return unit, nil, nil, "LOC_WINGS_BULLET_LOADED"
    end
    if unit:GetCombat() <= 0 and unit:GetRangedCombat() <= 0 and unit:GetBombardCombat() <= 0 then return end
    if stock(player,"HP_BULLETS") > 0 then
        return unit, "kn.equip", "HP_BULLETS", "LOC_WINGS_BULLET_LOAD_PACKED"
    end
    if PlayerConfigurations[pid]:GetCivilizationTypeName()=="CIVILIZATION_WINGS_K" and stock(player,"SOLUTION")>0 then
        return unit, "kn.equip", "SOLUTION", "LOC_WINGS_BULLET_LOAD_SOLUTION"
    end
end

local function updateAction()
    if not actionStack then return end
    local unit, key, source, hint = selectedAction()
    Controls.BulletAction:SetHide(unit == nil)
    if unit then
        local active = Players[unit:GetOwner()]:IsTurnActive()
        Controls.BulletButton:SetDisabled(not key or not active)
        local health = unit:GetMaxDamage()-unit:GetDamage()
        local tip = Locale.Lookup(hint,health,unit:GetMaxDamage())
        Controls.BulletButton:SetToolTipString(tip)
        Controls.BulletAction:SetToolTipString(tip)
        local label = source and "LOC_WINGS_BULLET_TAG_LOAD" or (key and "LOC_WINGS_BULLET_TAG_USE" or "LOC_WINGS_BULLET_TAG_LOADED")
        Controls.BulletStatus:LocalizeAndSetText(label)
    end
    actionStack:CalculateSize()
    if parentStack then parentStack:CalculateSize() end
end

Controls.BulletButton:RegisterCallback(Mouse.eLClick,function()
    local unit,key,source = selectedAction()
    if unit and key and Players[unit:GetOwner()]:IsTurnActive() then
        WingsSubmit(key,{unitID=unit:GetID(),source=source})
    end
end)

local function childNamed(parent,id)
    for _,control in pairs(parent:GetChildren()) do
        if control:GetID()==id then return control end
    end
end

local function updateFlags()
    flagsDirty = false
    local pid = Game.GetLocalPlayer()
    local player = Players[pid]
    local armed = {}
    if player then
        for _,unit in player:GetUnits():Members() do
            if WingsHasUnitAbility(unit,bulletAbility) then armed[unit:GetID()]=true end
        end
    end
    -- A Firaxis flag follows moves, fog, camera zoom and formations. Its button
    -- carries the current owner and unit IDs even when the instance is recycled.
    for _,badge in pairs(badgeByRoot) do badge.Root:SetHide(true) end
    if not next(armed) then return end
    for _,group in ipairs({"MilitaryFlags","NavalFlags","CivilianFlags","SupportFlags","TradeFlags"}) do
        local container=ContextPtr:LookUpControl("/InGame/UnitFlagManager/"..group)
        if container then
            for _,anchor in pairs(container:GetChildren()) do
                local root=childNamed(anchor,"FlagRoot")
                local button=root and childNamed(root,"NormalButton")
                if button and button:GetVoid1()==pid and armed[button:GetVoid2()] then
                    local badge=badgeByRoot[root]
                    if not badge then
                        badge={}
                        ContextPtr:BuildInstanceForControl("WingsBulletBadge",badge,root)
                        badgeByRoot[root]=badge
                    end
                    badge.Root:SetHide(false)
                end
            end
        end
    end
end

local function invalidate(pid)
    if pid==Game.GetLocalPlayer() then flagsDirty=true end
end
local function finishPlayback()
    if flagsDirty then updateFlags(); updateAction() end
end
local function mount()
    actionStack=ContextPtr:LookUpControl("/InGame/UnitPanel/StandardActionsStack")
    if actionStack then
        Controls.BulletAction:ChangeParent(actionStack)
        parentStack=ContextPtr:LookUpControl("/InGame/UnitPanel/ActionsStack")
    end
    updateAction()
    updateFlags()
end
Events.LoadGameViewStateDone.Add(mount)
Events.LoadScreenClose.Add(mount)
Events.UnitSelectionChanged.Add(updateAction)
Events.LocalPlayerChanged.Add(function() flagsDirty=true; finishPlayback() end)
Events.LocalPlayerTurnBegin.Add(function() flagsDirty=true; finishPlayback() end)
Events.LocalPlayerTurnEnd.Add(updateAction)
Events.UnitAbilityGained.Add(invalidate)
Events.UnitAddedToMap.Add(invalidate)
Events.UnitRemovedFromMap.Add(invalidate)
Events.UnitUpgraded.Add(invalidate)
Events.UnitDamageChanged.Add(invalidate)
Events.PlayerResourceChanged.Add(function(pid,index)
    if pid==Game.GetLocalPlayer() and (index==GameInfo.Resources.RESOURCE_WINGS_HP_BULLETS.Index or index==GameInfo.Resources.RESOURCE_WINGS_SOLUTION.Index) then
        flagsDirty=true
        updateAction()
    end
end)
Events.GameCoreEventPlaybackComplete.Add(finishPlayback)
