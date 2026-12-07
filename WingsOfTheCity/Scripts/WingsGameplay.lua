include("WingsTrainingRules")
include("WingsEraEquipment")
include("GH")
include("KN")
include("RW")
include("LT")
include("WingsWilderness")
include("WingsSuppression")
include("WingsNestGameplay")
include("WingsS")
include("WingsU")
include("WingsRations")
include("WingsProductMarket")
local dispatch = {
    GH = WingsActionGH, kn = WingsActionKN, rw = WingsActionRW, lt = WingsActionLT, ab = WingsActionAbnormality, ns = WingsNestOrder, sc = WingsActionS, uc = WingsActionU, fd = WingsRationOrder, mk = WingsProductMarketOrder
}
-- The engine supplies the acting player on a synchronized player operation.
GameEvents.WingsIssueOrder.Add(function(pid, args)
    if not Players[pid] or not Players[pid]:IsAlive() or type(args) ~= "table" or type(args.WingsKey) ~= "string" then return end
    local key = args.WingsKey
    local handler = dispatch[string.sub(key, 1, 2)]
    if handler then handler(pid, key, args) end
end)
print("Wings of the City: gameplay loaded.")

