-- Mounted beside Fortify and Skip Turn so a traded can is usable from any civilization's unit panel.
local actionStack
local parentStack
local menuPlayer,menuUnit
local function closeMenu()
    menuPlayer,menuUnit=nil,nil
    Controls.MemoryMenu:SetHide(true)
end
local function selected()
    local pid=Game.GetLocalPlayer()
    local p=Players[pid]
    local unit=UI.GetHeadSelectedUnit()
    if not p or not p:IsTurnActive() or not unit or unit:GetOwner()~=pid then return end
    if unit:GetCombat()<=0 and unit:GetRangedCombat()<=0 and unit:GetBombardCombat()<=0 then return end
    if p:GetResources():GetResourceAmount(GameInfo.Resources.RESOURCE_WINGS_TRAINING.Index)<1 then return end
    return unit,pid
end
local function refresh()
    if not actionStack then return end
    local unit,pid=selected()
    local hidden=unit==nil
    if hidden~=Controls.MemoryAction:IsHidden() then
        Controls.MemoryAction:SetHide(hidden)
        actionStack:CalculateSize()
        if parentStack then parentStack:CalculateSize() end
    end
    if not unit then closeMenu() return end
    local attack,xp,inCamp=WingsTrainingChoices(unit)
    local available=attack or xp>0
    Controls.MemoryButton:SetDisabled(not available)
    Controls.MemoryIcon:SetAlpha(available and 1 or 0.55)
    local hint="LOC_WINGS_MEMORY_CHOOSE"
    if not inCamp then hint="LOC_WINGS_MEMORY_CAMP"
    elseif not available then hint="LOC_WINGS_MEMORY_SPENT" end
    Controls.MemoryButton:SetToolTipString(Locale.Lookup("LOC_WINGS_MEMORY_USE").."[NEWLINE]"..Locale.Lookup(hint))
    Controls.MemoryAttack:SetDisabled(not attack)
    Controls.MemoryDrill:SetDisabled(xp==0)
    if not available or menuPlayer~=pid or menuUnit~=unit:GetID() then closeMenu() end
end
local function choose(key)
    local unit,pid=selected()
    if unit and pid==menuPlayer and unit:GetID()==menuUnit then
        local attack,xp=WingsTrainingChoices(unit)
        if (key=="kn.attack" and attack) or (key=="kn.drill" and xp>0) then
            WingsSubmit(key,{unitID=menuUnit})
        end
    end
    closeMenu()
    refresh()
end
Controls.MemoryButton:RegisterCallback(Mouse.eLClick,function()
    refresh()
    local unit,pid=selected()
    if not unit then return end
    local attack,xp=WingsTrainingChoices(unit)
    if menuUnit or (not attack and xp==0) then closeMenu() return end
    menuPlayer,menuUnit=pid,unit:GetID()
    Controls.MemoryMenu:SetHide(false)
end)
Controls.MemoryAttack:RegisterCallback(Mouse.eLClick,function() choose("kn.attack") end)
Controls.MemoryDrill:RegisterCallback(Mouse.eLClick,function() choose("kn.drill") end)
local function mount()
    local stack=ContextPtr:LookUpControl("/InGame/UnitPanel/StandardActionsStack")
    if stack and stack~=actionStack then
        Controls.MemoryAction:ChangeParent(stack)
        actionStack=stack
        parentStack=ContextPtr:LookUpControl("/InGame/UnitPanel/ActionsStack")
    end
    refresh()
end
Events.LoadGameViewStateDone.Add(mount)
Events.LoadScreenClose.Add(mount)
Events.UnitSelectionChanged.Add(refresh)
Events.UnitMoveComplete.Add(refresh)
Events.UnitPromoted.Add(refresh)
Events.UnitRemovedFromMap.Add(refresh)
Events.LocalPlayerTurnBegin.Add(refresh)
Events.LocalPlayerTurnEnd.Add(function() closeMenu(); Controls.MemoryAction:SetHide(true)
    if actionStack then actionStack:CalculateSize() end
    if parentStack then parentStack:CalculateSize() end
end)
Events.PlayerResourceChanged.Add(function(pid)
    if pid==Game.GetLocalPlayer() then refresh() end
end)
