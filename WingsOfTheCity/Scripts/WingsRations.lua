-- Product allocations belong to the player and survive reloads. City IDs decide
-- which reservations survive a shortage, even when clients iterate cities differently.
local products={"AGRO_PRODUCT","MERMAID_PRODUCT"}
local resources={}
for _,key in ipairs(products) do resources[key]=GameInfo.Resources["RESOURCE_WINGS_"..key].Index end
local function citiesOf(pid)
    local list={}
    for _,city in Players[pid]:GetCities():Members() do list[#list+1]=city end
    table.sort(list,function(a,b) return a:GetID()<b:GetID() end)
    return list
end
local function slots(city)
    return city:GetProperty("WingsHasNests") and WingsNest.powered(city) and 3 or 2
end
local function marker(city,key,on)
    local id=GameInfo.Buildings[key].Index
    local b=city:GetBuildings()
    if b:HasBuilding(id)~=on then
        if on then city:GetBuildQueue():CreateBuilding(id) else b:RemoveBuilding(id) end
    end
end
local function foodLeases(pid)
    local n=0
    for _,o in ipairs(Game:GetProperty("WingsFoodLeases") or {}) do
        if o.buyer==pid and o.active and o.ends>Game.GetCurrentGameTurn() then n=n+1 end
    end
    return n
end
local function sync(pid)
    local p=Players[pid]
    if not p or not p:IsMajor() then return end
    local free={}
    for _,key in ipairs(products) do free[key]=math.max(0,p:GetResources():GetResourceAmount(resources[key])) end
    free.AGRO_PRODUCT=free.AGRO_PRODUCT+foodLeases(pid)
    local cities=citiesOf(pid)
    local function assign(city,i,desired)
        local active=desired and free[desired] and free[desired]>0 and i<=slots(city)
        local key=active and desired or nil
        if key then free[key]=free[key]-1 end
        local prop="WingsRation"..i
        if city:GetProperty(prop)~=key then city:SetProperty(prop,key) end
        for _,product in ipairs(products) do
            marker(city,"BUILDING_WINGS_NEST_RATION_"..i.."_"..product,key==product)
        end
    end
    for _,city in ipairs(cities) do
        local expires=city:GetProperty("WingsFoodDeliveryEnds")
        if expires and expires<=Game.GetCurrentGameTurn() then
            city:SetProperty("WingsFoodDeliveryEnds",nil)
            marker(city,"BUILDING_WINGS_NEST_EMERGENCY_FOOD",false)
        end
        local owned=city:GetProperty("WingsRationOwner")==pid
        for i=1,3 do assign(city,i,owned and city:GetProperty("WingsRation"..i)) end
        if not owned then city:SetProperty("WingsRationOwner",pid) end
    end
    return free
end
-- Spent luxury copies are removed from the resource balance. An import is
-- restored when its particular deal ends so expiration cannot charge it twice.
local function leases(pid)
    local result={}
    for _,other in ipairs(PlayerManager.GetAliveMajors()) do
        local seller=other:GetID()
        if seller~=pid then
            for _,deal in ipairs(DealManager.GetPlayerDeals(pid,seller) or {}) do
                for _,item in ipairs(deal:FindItemsByType(DealItemTypes.RESOURCES,DealItemSubTypes.NONE,seller) or {}) do
                    local finish=item:GetEnactedTurn()+item:GetDuration()
                    if item:GetValueType()==resources.MERMAID_PRODUCT and item:GetDuration()>0 and finish>Game.GetCurrentGameTurn() then
                        local key=seller.."_"..item:GetEnactedTurn().."_"..finish
                        result[key]=(result[key] or 0)+item:GetAmount()
                    end
                end
            end
        end
    end
    return result
end
local function settle(p,active)
    local old=p:GetProperty("WingsMermaidDebits") or {}
    local kept,restored={},0
    for _,debit in ipairs(old) do
        if debit.expires<=Game.GetCurrentGameTurn() or debit.lease and not active[debit.lease] then restored=restored+1
        else kept[#kept+1]=debit end
    end
    if restored>0 then
        p:SetProperty("WingsMermaidDebits",kept)
        p:GetResources():ChangeResourceAmount(resources.MERMAID_PRODUCT,restored)
    end
    return kept
end
-- Food access contracts escrow an actual shipment. Borrowers may allocate its
-- production but cannot resell or expend it. Native strategic sales remain available.
local function trading(a,b)
    return type(a)=="number" and type(b)=="number" and a~=b and Players[a] and Players[b]
        and Players[a]:IsAlive() and Players[b]:IsAlive() and Players[a]:IsMajor() and Players[b]:IsMajor()
        and Players[a]:GetDiplomacy():HasMet(b) and not Players[a]:GetDiplomacy():IsAtWarWith(b)
end
local function accept(o)
    if not trading(o.seller,o.buyer) then return false end
    local seller,buyer=Players[o.seller],Players[o.buyer]
    local own=math.min(seller:GetResources():GetResourceAmount(resources.AGRO_PRODUCT),sync(o.seller,false).AGRO_PRODUCT)
    if own<1 or buyer:GetTreasury():GetGoldBalance()<30 then return false end
    seller:GetResources():ChangeResourceAmount(resources.AGRO_PRODUCT,-1)
    buyer:GetTreasury():ChangeGoldBalance(-30)
    seller:GetTreasury():ChangeGoldBalance(30)
    o.active=true
    o.ends=Game.GetCurrentGameTurn()+30
    return true
end
local function foodContract(pid,key,args)
    local list=Game:GetProperty("WingsFoodLeases") or {}
    local turn=Game.GetCurrentGameTurn()
    if key=="fd.offer" or key=="fd.request" then
        local other=args.partner
        if not trading(pid,other) then return end
        local seller=key=="fd.offer" and pid or other
        local buyer=key=="fd.offer" and other or pid
        if PlayerConfigurations[seller]:GetCivilizationTypeName()~="CIVILIZATION_WINGS_S" then return end
        for _,o in ipairs(list) do if o.buyer==buyer and o.seller==seller and not o.active then return end end
        local serial=(Game:GetProperty("WingsFoodSerial") or 0)+1
        local o={id=serial,seller=seller,buyer=buyer,receiver=other,ends=turn+5}
        if not Players[other]:IsHuman() then
            if key=="fd.offer" then
                local customer=Players[buyer]
                if customer:GetTreasury():GetGoldBalance()<90 then return end
                local capacity=0
                for _,c in customer:GetCities():Members() do capacity=capacity+slots(c) end
                local owned=customer:GetResources()
                if owned:GetResourceAmount(resources.AGRO_PRODUCT)+owned:GetResourceAmount(resources.MERMAID_PRODUCT)+foodLeases(buyer)>=capacity then return end
            elseif sync(seller).AGRO_PRODUCT<=1 then return end
            if not accept(o) then return end
        end
        Game:SetProperty("WingsFoodSerial",serial)
        list[#list+1]=o
    else
        for i,o in ipairs(list) do
            if o.id==args.contract and o.receiver==pid and not o.active and o.ends>turn then
                if key=="fd.decline" then table.remove(list,i)
                elseif key~="fd.accept" or not accept(o) then return end
                break
            end
        end
    end
    Game:SetProperty("WingsFoodLeases",list)
end
local function expireContracts()
    local list=Game:GetProperty("WingsFoodLeases")
    if not list then return end
    local kept,expired={},{}
    for _,o in ipairs(list) do
        if o.ends<=Game.GetCurrentGameTurn() or not trading(o.seller,o.buyer) then expired[#expired+1]=o
        else kept[#kept+1]=o end
    end
    if #expired==0 then return end
    Game:SetProperty("WingsFoodLeases",kept)
    for _,o in ipairs(expired) do
        if o.active then
            if Players[o.seller] and Players[o.seller]:IsAlive() then Players[o.seller]:GetResources():ChangeResourceAmount(resources.AGRO_PRODUCT,1) end
            if Players[o.buyer] and Players[o.buyer]:IsAlive() then sync(o.buyer,false) end
        end
    end
end
function WingsRationOrder(pid,key,args)
    if key=="fd.offer" or key=="fd.request" or key=="fd.accept" or key=="fd.decline" then
        foodContract(pid,key,args);return
    end
    local p=Players[pid]
    local city=type(args.cityID)=="number" and p:GetCities():FindID(args.cityID)
    if not city then return end
    local free=sync(pid,false)
    local i=args.slot
    if key=="fd.assign" and type(i)=="number" and i==math.floor(i) and i>=1 and i<=slots(city) then
        if resources[args.product] and free[args.product]>0 and not city:GetProperty("WingsRation"..i) then
            city:SetProperty("WingsRation"..i,args.product)
        end
    elseif key=="fd.release" and (i==1 or i==2 or i==3) then city:SetProperty("WingsRation"..i,nil)
    elseif key=="fd.deliver" and free.AGRO_PRODUCT>0 and p:GetResources():GetResourceAmount(resources.AGRO_PRODUCT)>0
        and not city:GetProperty("WingsFoodDeliveryEnds") then
        city:SetProperty("WingsFoodDeliveryEnds",Game.GetCurrentGameTurn()+1)
        p:GetResources():ChangeResourceAmount(resources.AGRO_PRODUCT,-1)
        marker(city,"BUILDING_WINGS_NEST_EMERGENCY_FOOD",true)
    elseif key=="fd.wonder" and free.MERMAID_PRODUCT>0 and ExposedMembers.WingsQueueQuote then
        local row=GameInfo.Buildings[city:GetBuildQueue():CurrentlyBuilding()]
        if not row or not row.IsWonder then return end
        local hash,cost,progress=ExposedMembers.WingsQueueQuote(pid,city:GetID())
        if hash~=row.Hash or cost<=progress then return end
        local active=leases(pid)
        local spent=settle(p,active)
        local sorted={}
        for k in pairs(active) do sorted[#sorted+1]=k end
        table.sort(sorted)
        for _,old in ipairs(spent) do if active[old.lease] then active[old.lease]=active[old.lease]-1 end end
        local debit={expires=Game.GetCurrentGameTurn()+30}
        for _,k in ipairs(sorted) do
            if active[k]>0 then debit.lease=k;debit.expires=tonumber(k:match("(%d+)$"));break end
        end
        spent[#spent+1]=debit
        p:SetProperty("WingsMermaidDebits",spent)
        p:GetResources():ChangeResourceAmount(resources.MERMAID_PRODUCT,-1)
        city:GetBuildQueue():AddProgress(math.min(cost-progress,math.max(1,math.floor(cost*0.05+0.5))))
    end
    sync(pid,false)
end
local function surplus(city)
    local growth=city.GetGrowth and city:GetGrowth()
    if growth and growth.GetFoodSurplus then return growth:GetFoodSurplus() end
    local food=city:GetYield(GameInfo.Yields.YIELD_FOOD.Index)
    local cost=tonumber(GameInfo.GlobalParameters.CITY_FOOD_CONSUMPTION_PER_POPULATION.Value)
    return food-city:GetPopulation()*cost
end
local function rationAI(pid,free)
    local p,turn=Players[pid],Game.GetCurrentGameTurn()
    if p:GetProperty("WingsAIRationTurn")==turn then return end
    p:SetProperty("WingsAIRationTurn",turn)
    if free.AGRO_PRODUCT==0 and p:GetResources():GetResourceAmount(resources.MERMAID_PRODUCT)<=0 then return end
    local cities=citiesOf(pid)
    local margins={}
    local wonder,wonderCost,donor,donorSlot
    for _,city in ipairs(cities) do
        local margin=surplus(city)
        margins[city:GetID()]=margin
        local row=GameInfo.Buildings[city:GetBuildQueue():CurrentlyBuilding()]
        if row and row.IsWonder and (not wonder or (row.Cost or 0)>wonderCost) then
            wonder,wonderCost=city,row.Cost or 0
        end
        -- Reassign a luxury from a well-fed city only if it can lose its +3 Food.
        if margin>=6 and (not donor or margin>margins[donor:GetID()]) then
            for i=3,1,-1 do
                if city:GetProperty("WingsRation"..i)=="MERMAID_PRODUCT" then donor,donorSlot=city,i;break end
            end
        end
    end
    if wonder and (free.MERMAID_PRODUCT>0 or donor) then
        if free.MERMAID_PRODUCT==0 then WingsRationOrder(pid,"fd.release",{cityID=donor:GetID(),slot=donorSlot}) end
        WingsRationOrder(pid,"fd.wonder",{cityID=wonder:GetID()})
        free=sync(pid)
    end
    -- Allocate in rounds. Each additional ration lowers the priority of the
    -- city that just received it, so one city cannot monopolize scarce food.
    local vacancies={}
    for _,city in ipairs(cities) do
        for i=1,slots(city) do
            if not city:GetProperty("WingsRation"..i) then vacancies[#vacancies+1]={city=city,slot=i} end
        end
    end
    while #vacancies>0 and (free.AGRO_PRODUCT>0 or free.MERMAID_PRODUCT>0) do
        local product=free.AGRO_PRODUCT>0 and "AGRO_PRODUCT" or "MERMAID_PRODUCT"
        local best,bestScore
        for i,entry in ipairs(vacancies) do
            local margin=margins[entry.city:GetID()]
            local commerce=entry.slot==3 and product=="AGRO_PRODUCT"
            local score=commerce and 2 or 5-margin
            if not best or score>bestScore then best,bestScore=i,score end
        end
        local entry=table.remove(vacancies,best)
        local city,id=entry.city,entry.city:GetID()
        city:SetProperty("WingsRation"..entry.slot,product)
        free[product]=free[product]-1
        local food=product=="MERMAID_PRODUCT" and 3 or entry.slot~=3 and 5 or 0
        margins[id]=margins[id]+food
    end
    free=sync(pid)
    if free.AGRO_PRODUCT>0 and p:GetResources():GetResourceAmount(resources.AGRO_PRODUCT)>0 then
        local hungry
        for _,city in ipairs(cities) do
            if margins[city:GetID()]<0 and (not hungry or margins[city:GetID()]<margins[hungry:GetID()]) then hungry=city end
        end
        if hungry then WingsRationOrder(pid,"fd.deliver",{cityID=hungry:GetID()}) end
    end
end
local function account(pid,ai)
    local p=Players[pid]
    if not p or not p:IsMajor() then return end
    if #(p:GetProperty("WingsMermaidDebits") or {})>0 then settle(p,leases(pid)) end
    local free=sync(pid)
    if ai and not p:IsHuman() then rationAI(pid,free) end
end
Events.PlayerResourceChanged.Add(function(pid,id)
    if id==resources.AGRO_PRODUCT or id==resources.MERMAID_PRODUCT then sync(pid,false) end
end)
function WingsRefreshRations(pid) sync(pid,false) end
Events.CityPowerChanged.Add(function(pid) sync(pid,false) end)
Events.CityInitialized.Add(function(pid) sync(pid,false) end)
GameEvents.PlayerTurnStartComplete.Add(function(pid) expireContracts();account(pid,true) end)
Events.DiplomacyDeclareWar.Add(expireContracts)
Events.DiplomacyDealEnacted.Add(function()
    for _,p in ipairs(PlayerManager.GetAliveMajors()) do account(p:GetID(),false) end
end)
Events.LoadGameViewStateDone.Add(function()
    for _,p in ipairs(PlayerManager.GetAliveMajors()) do account(p:GetID(),false) end
end)

