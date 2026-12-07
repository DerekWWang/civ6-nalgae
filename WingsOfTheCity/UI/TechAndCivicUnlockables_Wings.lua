-- Firaxis loads this extension from the shared technology and civic unlock list.
local owners = {}
for rule in GameInfo.WingsProjectOwners() do owners[rule.ProjectType] = rule end
local previousCanUnlock = CanEverUnlock
function CanEverUnlock(traits, item)
    if traits and item.ProjectType then
        local rule = owners[item.ProjectType]
        if rule then
            local holdsTrait = traits[rule.TraitType] == true
            if holdsTrait == (rule.Inverse == 1) then return false end
        end
    end
    return previousCanUnlock(traits, item)
end
