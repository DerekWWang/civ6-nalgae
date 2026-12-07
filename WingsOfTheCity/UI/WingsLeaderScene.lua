-- The custom diplomacy background already contains the static Wing leader.
-- Keep Firaxis' fallback registered so its leader-loaded callback completes.
local activeAnchor
local originalAlpha

local function RestoreWingLeaderAnchor()
    if activeAnchor then
        activeAnchor:SetAlpha(originalAlpha)
        activeAnchor = nil
        originalAlpha = nil
    end
end

local function OnShowWingLeader(leaderType)
    if type(leaderType) ~= "string" or not leaderType:match("^LEADER_WINGS_[GHKLNRSTUW]$") then
        RestoreWingLeaderAnchor()
        return
    end
    if not activeAnchor then
        local anchor = ContextPtr:LookUpControl("/InGame/DiplomacyActionView/LeaderAnchor")
        if anchor then
            originalAlpha = anchor:GetAlpha()
            activeAnchor = anchor
            anchor:SetAlpha(0)
        end
    end
end

Events.ShowLeaderScreen.Add(OnShowWingLeader)
Events.HideLeaderScreen.Add(RestoreWingLeaderAnchor)
LuaEvents.DiploScene_SceneClosed.Add(RestoreWingLeaderAnchor)
