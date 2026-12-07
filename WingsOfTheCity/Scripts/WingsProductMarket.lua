-- Spot orders are paid from the buyer's treasury. Timed luxuries continue to
-- use the native deal system, including its expiration and resource accounting.
local products={
    {key="AGRO_PRODUCT",price=16,lot=1}, {key="WHALE_OIL",price=3,lot=4},
    {key="SOLUTION",price=7,lot=2}, {key="SUFFERING",price=3,lot=2},
    {key="HP_BULLETS",price=10,lot=1}, {key="BATTER",price=4,lot=3},
    {key="TRAINING",price=12,lot=1}, {key="PACKAGED_TIME",price=12,lot=1},
    {key="COMMERCIAL_TIME",price=12,lot=1}, {key="ENKEPHALIN",price=4,lot=4}
}
local byKey={}
for _,product in ipairs(products) do
    product.resource=GameInfo.Resources["RESOURCE_WINGS_"..product.key].Index
    byKey[product.key]=product
end
local function amount(p,key)
    return p:GetResources():GetResourceAmount(byKey[key].resource)
end
local function budget(p)
    local gold=p:GetTreasury():GetGoldBalance()
    return math.max(0,math.min(math.floor(gold/4),math.floor(gold)-50))
end
local function capacity(p,product)
    local r=p:GetResources()
    if r.GetResourceStockpileCap then return r:GetResourceStockpileCap(product.resource) end
    return GameInfo.Resource_Consumption["RESOURCE_WINGS_"..product.key].StockpileCap
end
local function partners(buyer,seller)
    if not buyer or not seller or buyer==seller or buyer:IsHuman() or not buyer:IsMajor() or not seller:IsMajor()
        or not buyer:IsAlive() or not seller:IsAlive() then return false end
    local diplomacy=buyer:GetDiplomacy()
    return diplomacy:HasMet(seller:GetID()) and not diplomacy:IsAtWarWith(seller:GetID())
end
local function foodLeases(p)
    local leases=0
    for _,o in ipairs(Game:GetProperty("WingsFoodLeases") or {}) do
        if o.buyer==p:GetID() and o.active and o.ends>Game.GetCurrentGameTurn() then leases=leases+1 end
    end
    return leases
end
local function foodUse(p)
    local reserved,empty=0,0
    for _,c in p:GetCities():Members() do
        local slots=c:GetProperty("WingsHasNests") and WingsNest.powered(c) and 3 or 2
        for i=1,slots do
            local key=c:GetProperty("WingsRation"..i)
            if key=="AGRO_PRODUCT" then reserved=reserved+1 elseif not key then empty=empty+1 end
        end
    end
    local leases=foodLeases(p)
    return math.max(0,reserved-leases),math.max(0,reserved+empty-leases)
end
local function targets(p)
    local civ=PlayerConfigurations[p:GetID()]:GetCivilizationTypeName()
    local k,t=civ=="CIVILIZATION_WINGS_K",civ=="CIVILIZATION_WINGS_T"
    local canReset=t or Game:GetProperty("WingsTT4")
    local tt2=Game:GetProperty("WingsTT2")
    local armies,unarmed=0,0
    for _,u in p:GetUnits():Members() do
        local row=GameInfo.Units[u:GetType()]
        if not u:IsDead() and not u:IsDelayedDeath() and (row.Combat>0 or row.RangedCombat>0 or row.Bombard>0) then
            armies=armies+1
            if not WingsHasUnitAbility(u,"ABILITY_WINGS_HP_BULLET") then unarmed=unarmed+1 end
        end
    end
    local home,queue,repair=false,false,false
    for _,c in p:GetCities():Members() do
        local buildings=c:GetBuildings()
        local id=GameInfo.Buildings.BUILDING_WINGS_TEARFUL_HOME.Index
        if k and buildings:HasBuilding(id) and not buildings:IsPillaged(id) then home=true end
        if tt2 then
            local item=c:GetBuildQueue():CurrentlyBuilding()
            local row=item and (GameInfo.Buildings[item] or GameInfo.Units[item] or GameInfo.Districts[item] or GameInfo.Projects[item])
            if row and (c:GetProperty("WingsTT2_"..row.Hash) or 0)<5 then queue=true end
        end
        if canReset and not repair and armies==0 then
            for _,plot in ipairs(c:GetOwnedPlots() or {}) do
                if plot:GetOwner()==p:GetID() then
                    local district=plot:GetDistrictType()>=0 and CityManager.GetDistrictAt(plot:GetX(),plot:GetY())
                    if plot:IsImprovementPillaged() or district and district:IsPillaged() then repair=true;break end
                end
            end
        end
    end
    local _,food=foodUse(p)
    local workshop,oilReserve,energyReserve=WingsWorkshopAIPlan(p)
    local desired={
        AGRO_PRODUCT=food,
        WHALE_OIL=oilReserve,
        SOLUTION=k and 3 or 0,
        SUFFERING=home and amount(p,"SOLUTION")<capacity(p,byKey.SOLUTION) and 2 or 0,
        HP_BULLETS=math.min(unarmed,2)+(k and 2 or 0),
        BATTER=civ=="CIVILIZATION_WINGS_N" and 6 or 0,
        -- Three cans can earn income even before there is an eligible trainee.
        TRAINING=3, PACKAGED_TIME=queue and (t and 3 or 2) or canReset and (armies>0 or repair) and 1 or 0,
        COMMERCIAL_TIME=canReset and (armies>0 or repair) and 1 or 0,
        ENKEPHALIN=energyReserve
    }
    local workshopBids={}
    if workshop then
        -- Hold one available fuel for the shared city slot. Only bid for a
        -- workshop delivery if neither fuel can be spared, with cash to spare.
        if amount(p,"ENKEPHALIN")>energyReserve then desired.ENKEPHALIN=energyReserve+1
        elseif amount(p,"WHALE_OIL")>oilReserve then desired.WHALE_OIL=oilReserve+1
        elseif p:GetTreasury():GetGoldBalance()>=80 then
            for key,reserve in pairs({WHALE_OIL=oilReserve,ENKEPHALIN=energyReserve}) do
                if amount(p,key)==reserve then
                    desired[key]=reserve+1
                    workshopBids[key]=true
                end
            end
        end
    end
    return desired,workshopBids
end
local function surplus(p,key,desired)
    local reserve=desired and desired[key] or 0
    if key=="AGRO_PRODUCT" then reserve=math.max(reserve,(foodUse(p))) end
    return amount(p,key)-reserve
end
local function demand(p,product,desired)
    local stock=amount(p,product.key)
    return math.min(desired[product.key],capacity(p,product))-stock
end
local function validBid(buyer,bid,turn)
    if type(bid)~="table" or not byKey[bid.product] or type(bid.issued)~="number" or type(bid.ends)~="number"
        or type(bid.quantity)~="number" or bid.quantity~=math.floor(bid.quantity) or not buyer or buyer:IsHuman() or not buyer:IsAlive() or not buyer:IsMajor()
        or turn<bid.issued or turn>=bid.ends then return false end
    local product=byKey[bid.product]
    return bid.quantity>0 and bid.quantity<=product.lot and bid.gold==product.price*bid.quantity
        and budget(buyer)>=bid.gold and demand(buyer,product,targets(buyer))>=bid.quantity
end
local function canSupply(buyer,seller,bid,desired)
    return partners(buyer,seller) and surplus(seller,bid.product,desired)>=bid.quantity
end
-- The UI reads a quote; only the synchronized order callback may fulfill it.
function ExposedMembers.WingsProductBids(pid,key)
    local quotes={}
    if key and not byKey[key] then return quotes end
    local seller=Players[pid]
    for _,buyer in ipairs(PlayerManager.GetAliveMajors()) do
        local bid=buyer:GetProperty("WingsProductBid")
        if type(bid)=="table" and byKey[bid.product] and (not key or bid.product==key) and partners(buyer,seller)
            and validBid(buyer,bid,Game.GetCurrentGameTurn()) and canSupply(buyer,seller,bid) then
            quotes[#quotes+1]={product=bid.product,buyer=buyer:GetID(),quantity=bid.quantity,gold=bid.gold,issued=bid.issued}
        end
    end
    table.sort(quotes,function(a,b) return a.buyer<b.buyer end)
    return quotes
end
local function settle(buyer,seller,bid)
    local index=byKey[bid.product].resource
    -- Remove the bid before raising any stock-change events. Replayed orders
    -- and a second seller can never collect the same payment.
    buyer:SetProperty("WingsProductBid",nil)
    seller:GetResources():ChangeResourceAmount(index,-bid.quantity)
    buyer:GetResources():ChangeResourceAmount(index,bid.quantity)
    buyer:GetTreasury():ChangeGoldBalance(-bid.gold)
    seller:GetTreasury():ChangeGoldBalance(bid.gold)
end
function WingsProductMarketOrder(pid,key,args)
    local seller=Players[pid]
    if key~="mk.sell" or not seller or not seller:IsHuman() or type(args)~="table"
        or type(args.buyer)~="number" then return end
    local buyer
    for _,p in ipairs(PlayerManager.GetAliveMajors()) do
        if p:GetID()==args.buyer then buyer=p;break end
    end
    if not partners(buyer,seller) then return end
    local bid=buyer:GetProperty("WingsProductBid")
    if bid and bid.product==args.product and bid.issued==args.issued and validBid(buyer,bid,Game.GetCurrentGameTurn())
        and canSupply(buyer,seller,bid) then settle(buyer,seller,bid) end
end
local function think(pid)
    local buyer=Players[pid]
    if not buyer or buyer:IsHuman() or not buyer:IsMajor() or not buyer:IsAlive() then return end
    local turn=Game.GetCurrentGameTurn()
    if buyer:GetProperty("WingsProductMarketTurn")==turn then return end
    buyer:SetProperty("WingsProductMarketTurn",turn)
    local bid=buyer:GetProperty("WingsProductBid")
    local nextTurn=buyer:GetProperty("WingsProductMarketNext") or 0
    if not bid and turn<nextTurn then return end
    local sellers={}
    for _,p in ipairs(PlayerManager.GetAliveMajors()) do
        if partners(buyer,p) then sellers[#sellers+1]=p end
    end
    table.sort(sellers,function(a,b) return a:GetID()<b:GetID() end)
    -- Give human sellers a full round to respond before seeking an AI seller.
    if validBid(buyer,bid,turn) and turn>bid.issued then
        for _,seller in ipairs(sellers) do
            if not seller:IsHuman() and canSupply(buyer,seller,bid,targets(seller)) then
                settle(buyer,seller,bid);return
            end
        end
    elseif bid then buyer:SetProperty("WingsProductBid",nil) end
    if turn<nextTurn or #sellers==0 or budget(buyer)==0 or buyer:GetCities():GetCount()==0 then return end
    local speed=GameInfo.GameSpeeds[GameConfiguration.GetGameSpeedType()]
    local interval=math.max(2,math.floor(5*(speed and speed.CostMultiplier or 100)/100+0.5))
    buyer:SetProperty("WingsProductMarketNext",turn+interval)
    local desired,workshopBids=targets(buyer)
    local sellerNeeds={}
    for _,seller in ipairs(sellers) do
        if not seller:IsHuman() then sellerNeeds[seller:GetID()]=targets(seller) end
    end
    -- Rotate equal shortages so a recurring need does not starve other uses.
    local best,priority
    for i=1,#products do
        local product=products[1+(i+pid+math.floor(turn/interval))%#products]
        local need=demand(buyer,product,desired)
        if need>0 then
            local available=0
            for _,seller in ipairs(sellers) do
                available=math.max(available,surplus(seller,product.key,sellerNeeds[seller:GetID()]))
            end
            local quantity=math.min(need,available,product.lot,math.floor(budget(buyer)/product.price))
            local score=need/desired[product.key]
            if workshopBids[product.key] then
                -- Score the three turns of Production per Gold below urgent
                -- strategic shortages. Prefer six Production for 4 Gold.
                local production=product.key=="ENKEPHALIN" and 6 or 3
                score=production/(4*product.price)
            end
            if quantity>0 and (not priority or score>priority) then
                best={product=product.key,quantity=quantity,gold=quantity*product.price,issued=turn,ends=turn+interval}
                priority=score
            end
        end
    end
    buyer:SetProperty("WingsProductBid",best)
end
GameEvents.PlayerTurnStartComplete.Add(think)

local luxuryOrder={"MERMAID_PRODUCT","AUGMENTATIONS","BOLUS","HEALING_PRODUCT","ENTERTAINMENT"}
local luxuryTerms={
    MERMAID_PRODUCT="An AI pays its supplier 2 extra Gold for a turn when an imported copy supplies a city ration.",
    AUGMENTATIONS="An AI pays 1 extra Gold for a turn when an import boosts active city production, or 2 Gold with three or more producing cities.",
    BOLUS="An AI pays 2 extra Gold when it imports treatments while training combat units, or 1 Gold when a city needs Amenities.",
    HEALING_PRODUCT="An AI pays 2 extra Gold when the imported treatment heals its units at home this turn.",
    ENTERTAINMENT="An AI pays 2 extra Gold when an import helps supply a vending machine or a city needs Amenities, or 1 Gold when the can earns domestic sales income."
}
local function luxuryImports(buyer,turn)
    local stock=buyer:GetResources()
    local wanted,imports={},{}
    for _,key in ipairs(luxuryOrder) do
        local row=GameInfo.Resources["RESOURCE_WINGS_"..key]
        local copies=stock:GetResourceAmount(row.Index)
        if copies>0 then
            wanted[row.Index]=key
            if row.Hash then wanted[row.Hash]=key end
            imports[key]={stock=copies,total=0}
        end
    end
    if not next(wanted) then return {} end
    local spent={}
    for _,debit in ipairs(buyer:GetProperty("WingsMermaidDebits") or {}) do
        if debit.lease and debit.expires>turn then spent[debit.lease]=(spent[debit.lease] or 0)+1 end
    end
    -- ReportScreen reads incoming timed items by filtering the bilateral deals
    -- on the OTHER (providing) player's ID. WingsRations keys spent Mermaid
    -- copies by that same seller, enacted turn and expiration.
    for _,seller in ipairs(PlayerManager.GetAliveMajors()) do
        if partners(buyer,seller) then
            local sid=seller:GetID()
            for _,deal in ipairs(DealManager.GetPlayerDeals(buyer:GetID(),sid) or {}) do
                for _,item in ipairs(deal:FindItemsByType(DealItemTypes.RESOURCES,DealItemSubTypes.NONE,sid) or {}) do
                    local key=wanted[item:GetValueType()]
                    local start,duration=item:GetEnactedTurn(),item:GetDuration()
                    if key and duration>0 and start<=turn and turn<start+duration then
                        local n=item:GetAmount()
                        if key=="MERMAID_PRODUCT" then
                            local lease=sid.."_"..start.."_"..(start+duration)
                            local used=math.min(n,spent[lease] or 0)
                            spent[lease]=(spent[lease] or 0)-used
                            n=n-used
                        end
                        local entry=imports[key]
                        if n>0 then
                            entry.total=entry.total+n
                            if not entry.start or start<entry.start or start==entry.start and sid<entry.seller then
                                entry.start,entry.seller=start,sid
                            end
                        end
                    end
                end
            end
        end
    end
    return imports
end
local function premiumRates(buyer,imports,turn)
    local cities,producing,recruiting,machines,rations=0,0,false,0,0
    local needsAmenity=false
    for _,city in buyer:GetCities():Members() do
        cities=cities+1
        local item=city:GetBuildQueue():CurrentlyBuilding()
        local unit=item and GameInfo.Units[item]
        if item and (unit or GameInfo.Buildings[item] or GameInfo.Districts[item] or GameInfo.Projects[item]) then
            producing=producing+1
            if unit and (unit.Combat>0 or unit.RangedCombat>0 or unit.Bombard>0) then recruiting=true end
        end
        local growth=city.GetGrowth and city:GetGrowth()
        if growth and growth.GetAmenities and growth.GetAmenitiesNeeded and growth:GetAmenities()<=growth:GetAmenitiesNeeded() then
            needsAmenity=true
        end
        if city:GetBuildings():HasBuilding(GameInfo.Buildings.BUILDING_WINGS_OPERATING_MACHINE.Index) then machines=machines+1 end
        for slot=1,3 do
            if city:GetProperty("WingsRation"..slot)=="MERMAID_PRODUCT" then rations=rations+1 end
        end
    end
    if cities==0 then return {} end
    local function domestic(key)
        local entry=imports[key]
        return entry and math.max(0,entry.stock-entry.total) or 0
    end
    local healed=buyer:GetProperty("WingsKNHealingReceipt")
    local clinic=PlayerConfigurations[buyer:GetID()]:GetCivilizationTypeName()~="CIVILIZATION_WINGS_K"
        and healed and healed.turn==turn and healed.hp>0 and domestic("HEALING_PRODUCT")<10
    local cans=domestic("ENTERTAINMENT")
    return {
        MERMAID_PRODUCT=rations>domestic("MERMAID_PRODUCT") and 2 or 0,
        AUGMENTATIONS=producing>=3 and 2 or producing>0 and 1 or 0,
        BOLUS=recruiting and 2 or needsAmenity and 1 or 0,
        HEALING_PRODUCT=clinic and 2 or 0,
        ENTERTAINMENT=(needsAmenity or cans<2*machines) and 2 or cans<2*machines+3 and 1 or 0
    }
end
local function payLuxuryPremiums(pid)
    local buyer,turn=Players[pid],Game.GetCurrentGameTurn()
    if not buyer or buyer:IsHuman() or not buyer:IsMajor() or not buyer:IsAlive()
        or buyer:GetProperty("WingsLuxuryPaidTurn")==turn then return end
    if not DealManager or not DealManager.GetPlayerDeals or not DealItemTypes or not DealItemSubTypes then return end
    local gold=buyer:GetTreasury():GetGoldBalance()
    local remaining=math.min(5,math.floor(gold/20),math.floor(gold)-50)
    buyer:SetProperty("WingsLuxuryPaidTurn",turn)
    if remaining<1 then return end
    local imports=luxuryImports(buyer,turn)
    local hasImport=false
    for _,entry in pairs(imports) do if entry.seller then hasImport=true;break end end
    if not hasImport then return end
    local rates=premiumRates(buyer,imports,turn)
    local receipts=buyer:GetProperty("WingsLuxuryPayments") or {}
    -- Rotate products under a tight budget. Among suppliers of a product the
    -- oldest active delivery wins, then the lowest player ID breaks a tie.
    for i=1,#luxuryOrder do
        local key=luxuryOrder[1+(turn+pid+i)%#luxuryOrder]
        local entry,rate=imports[key],rates[key] or 0
        if entry and entry.seller and rate>0 and remaining>=rate then
            buyer:GetTreasury():ChangeGoldBalance(-rate)
            Players[entry.seller]:GetTreasury():ChangeGoldBalance(rate)
            receipts[key]={buyer=pid,seller=entry.seller,gold=rate,turn=turn}
            remaining=remaining-rate
        end
    end
    buyer:SetProperty("WingsLuxuryPayments",receipts)
end
GameEvents.OnPlayerTurnEnded.Add(payLuxuryPremiums)

function ExposedMembers.WingsLuxuryPremiums(pid,key)
    if not luxuryTerms[key] then return nil end
    local result={terms=luxuryTerms[key].." Bonuses share a 5-Gold turn limit and leave 50 Gold in reserve.",payments={}}
    for _,buyer in ipairs(PlayerManager.GetAliveMajors()) do
        local rows=buyer:GetProperty("WingsLuxuryPayments")
        local row=rows and rows[key]
        if row and (row.buyer==pid or row.seller==pid) then
            result.payments[#result.payments+1]={buyer=row.buyer,seller=row.seller,gold=row.gold,turn=row.turn}
        end
    end
    table.sort(result.payments,function(a,b) return a.turn>b.turn or a.turn==b.turn and a.buyer<b.buyer end)
    return result
end
