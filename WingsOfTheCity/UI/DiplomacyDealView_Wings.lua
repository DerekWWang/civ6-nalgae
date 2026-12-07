-- Firaxis' documented DiplomacyDealView_ wildcard keeps this compatible with its GS deal screen.
local wingsShowDeal = OnShow
function OnShow(...)
    wingsShowDeal(...)
    local p = Game.GetLocalPlayer()
    local other = p >= 0 and GetOtherPlayer(Players[p])
    if other then
        LuaEvents.WingsShowDealContracts(other:GetID(), Controls.DealOptionsStack, Controls.TradePanelSlide)
    else
        LuaEvents.WingsHideDealContracts()
    end
end
local wingsHideDeal = OnHide
function OnHide(...)
    LuaEvents.WingsHideDealContracts()
    return wingsHideDeal(...)
end

