include("WingsNestRules")
local n=WingsNest
local preview
local choosing
function WingsNestPanel(add,pid,city,unit)
    if unit and unit:GetType()==n.fixer then
        local expires=unit:GetProperty("WingsFixerExpires")
        if expires then add("Fixer contract · "..math.max(0,expires-Game.GetCurrentGameTurn()).." turns remaining") end
    end
    if not city then return end
    if not Players[pid]:GetCulture():HasCivic(GameInfo.Civics.CIVIC_URBANIZATION.Index)
        and not city:GetProperty("WingsHasNests") and city:GetProperty("WingsNestFixer")==nil then
        add("Research the Urbanization civic to build a Nest in this city.")
        return
    end
    local level,hint=n.level(city)
    local count,g,p,h=0,0,0,0
    local sites={}
    local permit=city:GetProperty("WingsNestPermit")==pid
    for _,plot in ipairs(n.plots(city)) do
        local ring=n.ring(city,plot)
        if n.active(plot) then
            local a,b,c=n.yields(ring,level)
            count,g,p,h=count+1,g+a,p+b,h+c
        elseif n.site(city,plot) then sites[#sites+1]=plot end
    end
    add("Nests in "..Locale.Lookup(city:GetName()).." · "..count.." intact · Singularity "..level.."/2")
    add(hint)
    if count>0 then
        add("Workforce food upkeep   −"..string.format("%g",1.5*city:GetPopulation()).." Food per turn ("..city:GetPopulation().." citizens)")
        local powered=n.powered(city)
        add(count.." Power required by Nests · "..(powered and "city fully powered" or "city power shortage"))
        if powered then
            add("District totals   +"..g.." Gold   +"..p.." Production   +"..h.." Housing")
        else
            add("District totals   +"..(2*count).." Housing · full city power restores Gold, Production and bonus Housing")
        end
        add("City Production · one Shopping Mall or Grocery Store, plus one Logistics Center or Business Center per city")
        local copies=powered and (city:GetProperty("WingsNestCommerce") or 0) or 0
        if n.center(city,"LOGISTICS") then
            add("Logistics · "..copies.."/4 exported luxury copies · +"..(2*copies).." Gold per turn")
            add("Outgoing international routes earn +3 Gold each while this city is fully powered.")
        elseif n.center(city,"BUSINESS") then
            add("Business · "..copies.."/4 retained domestic luxury copies · +"..(2*copies).." Gold, +"..copies.." Production per turn")
        end
    end
    local plan=city:GetProperty("WingsNestPlan")
    local preferred=plan and plan.owner==pid and plan.plot
    if #sites==0 then
        if permit then add("Nest already paid for. It will be placed when a site becomes available.")
        else add("This city needs a site before Nest appears in Districts and Buildings.") end
        add("Clear or acquire land assigned to this city within three tiles of its center, beside a friendly district. The tile must have no resource, feature, improvement, wonder or district.")
    elseif permit then
        add("Nest already paid for. Choose a site now, or let the city place it at the start of your turn.")
    else
        add("Build Nest in Districts and Buildings. The city places it on completion, using the closest legal site unless you choose one.")
        for _,plot in ipairs(sites) do
            if plot:GetIndex()==preferred then add("Planned site ("..plot:GetX()..", "..plot:GetY()..")") end
        end
        add("Choose a site for the next Nest",function()
            choosing={pid=pid,city=city:GetID()}
            WingsRefreshPanel()
        end)
    end
    if permit or (choosing and choosing.pid==pid and choosing.city==city:GetID()) then
        for _,plot in ipairs(sites) do
            local idx=plot:GetIndex()
            local a,b,c=n.yields(n.ring(city,plot),level)
            if preview and preview.pid==pid and preview.city==city:GetID() and preview.plot==idx then
                add((permit and "Place Nest at (" or "Use site (")..plot:GetX()..", "..plot:GetY()..") · +"..a.." Gold, +"..b.." Production, +"..c.." Housing at full power",permit and "ns.place" or "ns.plan",{cityID=city:GetID(),plot=idx})
            else
                add("Inspect site ("..plot:GetX()..", "..plot:GetY()..") · +"..a.." Gold, +"..b.." Production, +"..c.." Housing at full power",function()
                    preview={pid=pid,city=city:GetID(),plot=idx}
                    UI.LookAtPlot(plot:GetX(),plot:GetY())
                    WingsRefreshPanel()
                end)
            end
        end
    end
    local contracted=n.contract(city)
    local fee=n.fee(pid)
    if contracted then add("Fixer under contract · "..math.max(0,contracted:GetProperty("WingsFixerExpires")-Game.GetCurrentGameTurn()).." turns remaining")
    elseif count<3 then add("Fixer office · "..count.."/3 operating Nests required")
    elseif Players[pid]:GetTreasury():GetGoldBalance()<fee then add("Hiring a Fixer requires "..fee.." Gold.")
    else
        add("Hire Fixer · "..fee.." Gold for six turns","ns.hire",{cityID=city:GetID()})
        add("Deployment needs a free military tile in the city center or on adjacent friendly land.")
    end
end
