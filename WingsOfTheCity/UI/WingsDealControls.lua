-- These controls belong to the Operations UI context. Firaxis supplies the active
-- diplomacy partner and the two native controls into which these children are placed.
local dealPartner
local dealRows=InstanceManager:new("WingsRow","Root",Controls.DealRows)
local function wing(id,code)
    return PlayerConfigurations[id] and PlayerConfigurations[id]:GetCivilizationTypeName()=="CIVILIZATION_WINGS_"..code
end
local function cityName(c) return Locale.Lookup(c:GetName()) end
local function cityLabel(pid,id)
    local c=id and Players[pid]:GetCities():FindID(id)
    return c and cityName(c) or nil
end
local function add(label,click)
    local r=dealRows:GetInstance()
    r.Caption:SetText(label)
    r.Root:SetDisabled(click==nil)
    r.Root:SetSizeY(math.max(32,r.Caption:GetSizeY()+12))
    r.Root:RegisterCallback(Mouse.eLClick,function() if click then click() end end)
end
local function send(label,key,args)
    add(label,function()
        WingsSubmit(key,args)
        Controls.DealSheet:SetHide(true)
    end)
end
local function beginPage(title,help)
    dealRows:ResetInstances()
    Controls.DealHeading:SetText(title)
    Controls.DealHelp:SetText(help)
end
local function finishPage()
    Controls.DealRows:CalculateSize()
    Controls.DealScroll:CalculateInternalSize()
    Controls.DealScroll:SetScrollValue(0)
    Controls.DealSheet:SetHide(false)
end
local function showStations()
    local p=Game.GetLocalPlayer()
    local w=wing(p,"W") and p or dealPartner
    local host=w==p and dealPartner or p
    local station=GameInfo.Buildings.BUILDING_WINGS_WARP_STATION.Index
    beginPage("WARP station contracts","Both parties approve the site. W Corp supplies the station kit.")
    local pending={}
    local choices=false
    for _,item in ipairs(Game:GetProperty("WingsStationOrders") or {}) do
        if item.host==host and item.w==w then
            pending[item.city]=true
            add("Awaiting station kit / "..(cityLabel(host,item.city) or "former city"))
            choices=true
        end
    end
    for _,o in ipairs(Game:GetProperty("WingsOffers") or {}) do
        if o.kind=="station" and o.host==host and o.w==w then
            pending[o.city]=true
            local label=cityLabel(host,o.city) or "former city"
            if o.receiver==p then
                send("Approve construction in "..label,"rwAnswer",{serial=o.serial,accept=1})
                send("Decline construction in "..label,"rwAnswer",{serial=o.serial,accept=0})
            else add("Awaiting approval / "..label) end
            choices=true
        end
    end
    for _,c in Players[host]:GetCities():Members() do
        if not pending[c:GetID()] and not c:GetBuildings():HasBuilding(station)
            and (host==p or PlayersVisibility[p]:IsRevealed(c:GetX(),c:GetY())) then
            send("Propose station in "..cityName(c),"rwStation",{w=w,host=host,city=c:GetID()})
            choices=true
        end
    end
    if not choices then add("No available station sites or proposals.") end
    finishPage()
end

local showLeases
local function leasePage(title,help,back)
    beginPage(title,help)
    add("Back",back or showLeases)
end
local function chooseCity(title,help,pid,choose,back)
    leasePage(title,help,back)
    for _,c in Players[pid]:GetCities():Members() do
        local id=c:GetID()
        add(cityName(c),function() choose(id) end)
    end
    finishPage()
end
local function leaseTerms(owner,recipient,k,label)
    local p=Game.GetLocalPlayer()
    local lending=p==owner
    local function duration()
        leasePage(label,"Choose the duration of the lease.")
        for _,term in ipairs({10,20,30}) do
            add(term.." turns",function()
                local purpose=lending and "Return city" or "Deployment city"
                local help=lending and "Choose where the surviving unit returns when the lease ends." or "Choose where you will receive the leased unit."
                chooseCity(purpose,help,p,function(id)
                    local location=cityLabel(p,id)
                    if not location then showLeases();return end
                    leasePage("Lease payment",label.." / "..term.." turns / "..(lending and "return to " or "deploy at ")..location,duration)
                    WingsLeasePrices(owner,k,term,function(resource,name,amount)
                        local args={owner=owner,recipient=recipient,k=k,term=term,resource=resource}
                        if lending then args.returnCity=id else args.city=id end
                        send((lending and "Offer for " or "Request for ")..amount.." "..name,"rwLease",args)
                    end)
                    finishPage()
                end,duration)
            end)
        end
        finishPage()
    end
    duration()
end
local function chooseUnit(owner,recipient,pending)
    local p=Game.GetLocalPlayer()
    local lending=p==owner
    leasePage(lending and "Offer an R Corp unit" or "Request an R Corp unit","Choose a unit to lease.")
    local count=0
    WingsLeaseCandidates(owner,p,function(k,label)
        if not pending[tostring(owner).."/"..k] then
            add(label,function() leaseTerms(owner,recipient,k,label) end)
            count=count+1
        end
    end)
    if count==0 then add("No eligible units are available.") end
    finishPage()
end
local function details(o)
    local result=WingsTreatyDetails(o)
    local destination=cityLabel(o.recipient,o.city)
    local home=cityLabel(o.owner,o.returnCity)
    if destination then result=result.." / deploy at "..destination end
    if home then result=result.." / return to "..home end
    return result
end
local function answer(o)
    local p=Game.GetLocalPlayer()
    local lending=p==o.owner
    chooseCity(lending and "Return city" or "Deployment city",details(o),p,function(id)
        -- Only the receiving player chooses deployment; only the lender chooses return.
        local args={serial=o.serial,accept=1}
        if lending then args.returnCity=id else args.city=id end
        local location=cityLabel(p,id)
        if not location then showLeases();return end
        leasePage("Confirm unit lease",details(o))
        if WingsLeaseStorageAvailable(o.owner,o.resource,o.cost) then
            send("Accept and "..(lending and "return to " or "deploy at ")..location,"rwAnswer",args)
        else
            add(Locale.Lookup("LOC_WINGS_KN_LEASE_STORAGE"))
        end
        finishPage()
    end)
end
showLeases=function()
    local p=Game.GetLocalPlayer()
    local q=dealPartner
    if not q then return end
    beginPage("R Corp unit leases","Choose an offer or a request. The borrower pays once when both parties agree.")
    local pending={}
    for _,o in ipairs(Game:GetProperty("WingsOffers") or {}) do
        if o.kind=="lease" and ((o.sender==p and o.receiver==q) or (o.sender==q and o.receiver==p)) then
            pending[tostring(o.owner).."/"..o.k]=true
            if o.receiver==p then
                add("Review / "..details(o),function() answer(o) end)
                send("Decline / "..details(o),"rwAnswer",{serial=o.serial,accept=0})
            else add("Awaiting approval / "..details(o)) end
        end
    end
    for _,owner in ipairs({p,q}) do
        if wing(owner,"R") then
            local recipient=owner==p and q or p
            add(owner==p and "Offer one of your units" or "Request an R Corp unit",function() chooseUnit(owner,recipient,pending) end)
            local roster=Players[owner]:GetProperty("WingsRoster") or {}
            local active={}
            for _,r in pairs(roster) do if r.state=="active" and r.holder==recipient and r.expires then active[#active+1]=r end end
            table.sort(active,function(a,b) return a.k<b.k end)
            for _,r in ipairs(active) do
                local unitName=r.data.name
                if not unitName or unitName=="" then unitName=GameInfo.Units[r.data.kind].Name end
                local home=cityLabel(owner,r.returnCity)
                if not home then
                    local capital=Players[owner]:GetCities():GetCapitalCity()
                    home=capital and cityName(capital) or "the lender"
                end
                add(Locale.Lookup(unitName).." #"..r.k.." / returns to "..home.." on turn "..r.expires)
            end
        end
    end
    finishPage()
end
local function hide()
    Controls.DealSheet:SetHide(true)
    Controls.StationDeals:SetHide(true)
    Controls.LeaseDeals:SetHide(true)
    dealPartner=nil
end
LuaEvents.WingsShowDealContracts.Add(function(partner,buttons,layer)
    hide()
    local p=Game.GetLocalPlayer()
    if p<0 or not buttons or not layer or not Players[p] or not Players[partner] or p==partner then return end
    if Players[p]:GetDiplomacy():IsAtWarWith(partner) then return end
    local stations=wing(p,"W") or wing(partner,"W")
    local leases=wing(p,"R") or wing(partner,"R")
    if not stations and not leases then return end
    dealPartner=partner
    Controls.StationDeals:ChangeParent(buttons)
    Controls.LeaseDeals:ChangeParent(buttons)
    Controls.StationDeals:SetHide(not stations)
    Controls.LeaseDeals:SetHide(not leases)
    Controls.DealSheet:ChangeParent(layer)
    buttons:CalculateSize()
    buttons:ReprocessAnchoring()
end)
LuaEvents.WingsHideDealContracts.Add(hide)
Controls.StationDeals:RegisterCallback(Mouse.eLClick,function() if dealPartner then showStations() end end)
Controls.LeaseDeals:RegisterCallback(Mouse.eLClick,function() if dealPartner then showLeases() end end)
Controls.CloseDeals:RegisterCallback(Mouse.eLClick,function() Controls.DealSheet:SetHide(true) end)
