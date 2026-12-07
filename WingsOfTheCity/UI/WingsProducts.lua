-- Each entry describes the same resource used by diplomacy and the production queue.
local catalog = {
    {"AGRO_PRODUCT","S","Seohun Gardens package worked bonus resources for export. Reserve a copy in a City Center slot for +5 Food per turn, or in a powered Nest slot for +2 Gold and +2 Production."},
    {"MERMAID_PRODUCT","U","Reserve a copy for +3 Food per turn, or spend a free copy to complete 5% of a wonder’s total production. A spent import is exhausted for the rest of its deal. U Corp replenishes a spent domestic copy after 30 turns."},
    {"WHALE_OIL","U","Any civilization can spend 1 Whale Oil for +1 Production per turn in one city for 3 turns. A city can burn one fuel at a time. U Corp also uses Oil to maintain its fleet and Portships, and replenishes supplies by improving Unnatural Whales or hunting Great Whales."},
    {"AUGMENTATIONS","G","The Genetic Research Lab supplies this luxury. Each copy you keep adds 2% Production to every city."},
    {"BOLUS","H","The Bolus Lab supplies treatments. Each retained copy adds one distributed Amenity and 4 maximum HP to newly raised combat units."},
    {"SOLUTION","K","Each operating Home of a Tearful Entity adds 1 Solution per turn to shared empire stock, or 1.5 with Chemistry. K Corp can spend 1 Solution to load a unit directly or package 1 bullet for storage and trade."},
    {"SUFFERING","K","Witness combat, pillaging or disaster to earn Suffering. Any civilization can trade whole units to K Corp. Only K Corp can refine it."},
    {"HEALING_PRODUCT","K","K Corp exports this luxury from its Homes. Imported copies heal units ending their turn on their own territory. Each copy restores 10% of maximum health."},
    {"HP_BULLETS","K","Loading moves one bullet from empire stock onto one combat unit. Fire it below 50% health to recover to 85%. Firing consumes the loaded bullet and costs no movement."},
    {"BATTER","N","The Grand Magasin produces Batter. N Corp can spend 3 Batter to train an Inquisitor in a city's Production queue or make one canned memory here."},
    {"ENTERTAINMENT","N","Sell admission to recorded experiences. Each spare copy distributes six Amenities. Your first three spare copies also pay 2 Gold each at the start of your turn. Each operating vending machine reserves two copies and supplies eight Amenities, four Gold and six Tourism."},
    {"TRAINING","N","Instructors teach from recorded combat experience. Your first three stored cans pay 1 Gold each at the start of your turn. Spend a can on a combat unit in your Encampment for its next promotion or a permanent +2 attack bonus, once per unit for the attack bonus."},
    {"PACKAGED_TIME","T","Synchronization Clocks and Time Collectors bank time for ten-turn settlements. Spend one after TT2 to add 10% of a queue item's cost, up to five times per item. T Corp can also convert time. TT4 opens conversion to other civilizations."},
    {"COMMERCIAL_TIME","T","Spend one to restore a combat unit's movement and attacks, or repair one pillaged improvement or district. T Corp can use this immediately. Other civilizations need T Corp to complete TT4."},
    {"ENKEPHALIN","L","Containment Departments produce boxes. Each housed Abnormality adds one box per turn. Any civilization can burn 1 box for +2 Production per turn in one city for 3 turns. A city can burn one fuel at a time. After Electricity, 4 boxes can also supply +4 Power for 5 turns, even while burning fuel. Two boxes give an E.G.O Agent +7 Strength for 3 turns."},
}

local function foodAccess(pid)
    local leases=0
    for _,o in ipairs(Game:GetProperty("WingsFoodLeases") or {}) do
        if o.buyer==pid and o.active and o.ends>Game.GetCurrentGameTurn() then leases=leases+1 end
    end
    return leases
end
local function foodContracts(add,pid)
    local turn=Game.GetCurrentGameTurn()
    local function nation(id)
        return Locale.Lookup(GameInfo.Civilizations[PlayerConfigurations[id]:GetCivilizationTypeName()].Name)
    end
    local s=PlayerConfigurations[pid]:GetCivilizationTypeName()=="CIVILIZATION_WINGS_S"
    for _,o in ipairs(Game:GetProperty("WingsFoodLeases") or {}) do
        if (o.buyer==pid or o.seller==pid) and o.ends>turn then
            local party=nation(o.buyer==pid and o.seller or o.buyer)
            if o.active then add(party.." · 1 supply slot for "..(o.ends-turn).." more turns")
            elseif o.receiver==pid then
                add((o.buyer==pid and "Pay 30 Gold to borrow from " or "Receive 30 Gold to lend to ")..party,"fd.accept",{contract=o.id})
                add("Decline contract with "..party,"fd.decline",{contract=o.id})
            else add("Awaiting a reply from "..party) end
        end
    end
    for _,p in ipairs(PlayerManager.GetAliveMajors()) do
        local other=p:GetID()
        if other~=pid and Players[pid]:GetDiplomacy():HasMet(other) and not Players[pid]:GetDiplomacy():IsAtWarWith(other)
            and (s or PlayerConfigurations[other]:GetCivilizationTypeName()=="CIVILIZATION_WINGS_S") then
            add((s and "Offer 30-turn supply to " or "Request 30-turn supply from ")..nation(other).." · 30 Gold",s and "fd.offer" or "fd.request",{partner=other})
        end
    end
end
local function name(key)
    return Locale.Lookup(GameInfo.Resources["RESOURCE_WINGS_"..key].Name)
end

local fuelProduction={WHALE_OIL=1,ENKEPHALIN=2}
local function runningFuel(city)
    if not city then return end
    local fuel=city:GetProperty("WingsWorkshopFuel")
    local ends=city:GetProperty("WingsWorkshopFuelEnds")
    if fuelProduction[fuel] and ends and ends>Game.GetCurrentGameTurn() then
        return fuel,ends-Game.GetCurrentGameTurn()
    end
end

local function workshopOption(city,product,qty)
    local active,turns=runningFuel(city)
    if active then
        return false,string.format("Burning %s · +%d Production/turn · %d %s left",name(active),fuelProduction[active],turns,turns==1 and "turn" or "turns")
    end
    if qty<1 then return false,"Requires 1 "..name(product).." in stock for city fuel" end
    if not city then return false,"Choose a city to fuel" end
    return true,string.format("Burn 1 %s · +%d Production/turn for 3 turns",name(product),fuelProduction[product])
end

function WingsCityFuelOptions(add,pid,city,product)
    local qty=Players[pid]:GetResources():GetResourceAmount(GameInfo.Resources["RESOURCE_WINGS_"..product].Index)
    local cityLabel=city and Locale.Lookup(city:GetName()).." · " or ""
    local ready,label=workshopOption(city,product,qty)
    if ready then add(label,"lt.fuel",{cityID=city:GetID(),product=product})
    else add(cityLabel..label) end
    if product=="ENKEPHALIN" then
        local grid,gridLabel=WingsCityGridOption(pid,city,qty)
        if grid then add(gridLabel,"lt.grid",{cityID=city:GetID()})
        else add(cityLabel..gridLabel) end
    end
end

local function combatUnit(unit)
    return unit and (unit:GetCombat()>0 or unit:GetRangedCombat()>0 or unit:GetBombardCombat()>0)
end

local function bulletLoaded(unit)
    return WingsHasUnitAbility(unit,"ABILITY_WINGS_HP_BULLET")
end

local function bulletCount(player)
    local count=0
    for _,u in player:GetUnits():Members() do
        if combatUnit(u) and bulletLoaded(u) then count=count+1 end
    end
    return count
end

local function unitLabel(unit)
    local maxHP=unit:GetMaxDamage()
    return string.format("%s  (%d, %d)  %d/%d HP",Locale.Lookup(unit:GetName()),unit:GetX(),unit:GetY(),maxHP-unit:GetDamage(),maxHP)
end

local function hasOperatingHome(city)
    if not city then return false end
    local buildings=city:GetBuildings()
    local home=GameInfo.Buildings.BUILDING_WINGS_TEARFUL_HOME.Index
    return buildings:HasBuilding(home) and not buildings:IsPillaged(home)
end

local function timeResetUseful(unit)
    local movement=unit.GetMovementMovesRemaining or unit.GetMovesRemaining
    if not movement or not unit.GetMaxMoves or not unit.GetAttacksRemaining then return true end
    return movement(unit)<unit:GetMaxMoves() or unit:GetAttacksRemaining()<1
end

local function unitTarget(detail,unit,qty,roster)
    if not combatUnit(unit) then return false,"Requires a combat unit" end
    if detail=="SOLUTION" or detail=="HP_BULLETS" then
        if bulletLoaded(unit) then
            local ready=unit:GetDamage()>unit:GetMaxDamage()/2
            if ready then return true,"Loaded, ready to fire" end
            return roster,"Loaded · fire below 50% health"
        end
        if qty<1 then return false,"No "..name(detail).." in stock to load" end
        return true,"Load a bullet"
    elseif detail=="TRAINING" then
        local attack,xp,camp=WingsTrainingChoices(unit)
        if not camp then return false,"Move onto an Encampment you own" end
        if not attack and xp==0 then return false,"Attack bonus learned and no promotion training available" end
        return qty>=1,qty>=1 and "Train in this Encampment" or "Requires 1 Training Memory"
    elseif detail=="ENKEPHALIN" then
        if not GameInfo.Units[unit:GetType()].UnitType:find("^UNIT_WINGS_EGO_AGENT") then return false,"Requires an E.G.O Agent" end
        if unit:GetProperty("WingsOvercharge") then return false,"Overcharge is already active" end
        return qty>=2,qty>=2 and "Overcharge" or "Requires 2 Enkephalin"
    elseif detail=="COMMERCIAL_TIME" then
        if not timeResetUseful(unit) then return false,"Full movement and attacks available" end
        return qty>=1,qty>=1 and "Restore movement and attacks" or "Requires 1 Commercial Time Technology"
    end
end

local function rationTarget(pid,city,detail,qty,free)
    local capacity=city:GetProperty("WingsHasNests") and WingsNest.powered(city) and 3 or 2
    local allocated,vacant=false,false
    for i=1,capacity do
        local current=city:GetProperty("WingsRation"..i)
        allocated=allocated or current==detail
        vacant=vacant or not current
    end
    local uses={}
    if allocated then uses[#uses+1]="Release allocation" end
    if free>0 then
        if vacant then uses[#uses+1]="Supply a slot" end
        if detail=="AGRO_PRODUCT" and qty>0 and not city:GetProperty("WingsFoodDeliveryEnds") then
            uses[#uses+1]="Deliver food"
        elseif detail=="MERMAID_PRODUCT" then
            local hash,cost,progress=ExposedMembers.WingsQueueQuote(pid,city:GetID())
            local wonder=hash and GameInfo.Buildings[hash]
            if wonder and wonder.IsWonder and progress<cost then uses[#uses+1]="Advance wonder" end
        end
    end
    if #uses>0 then return true,table.concat(uses," / ") end
    if free<1 then return false,"No free copies to spend or allocate" end
    if detail=="MERMAID_PRODUCT" then return false,"Slots full and no unfinished wonder" end
    return false,qty>0 and "Slots full and shipment already delivered" or "Slots full and delivery needs an owned shipment"
end

local function cityTarget(pid,city,detail,qty,free)
    if free~=nil then return rationTarget(pid,city,detail,qty,free) end
    if detail=="SUFFERING" then
        if not hasOperatingHome(city) then return false,"Requires an operating Home of a Tearful Entity" end
        local p=Players[pid]
        local solution=GameInfo.Resources.RESOURCE_WINGS_SOLUTION.Index
        local stored=p:GetResources():GetResourceAmount(solution)+(p:GetProperty("WingsKNHalf_SOLUTION") or 0)/2
        if qty<2 then return false,"Queue refining · needs 2 Suffering at completion",true end
        if stored+1>ExposedMembers.WingsResourceCapacity(pid,solution) then return false,"Queue refining · needs space for 1 Solution at completion",true end
        return true,"Queue refining"
    elseif detail=="BATTER" then
        return qty>=3,qty>=3 and "Can a memory" or "Requires 3 Batter"
    elseif fuelProduction[detail] then
        local fuel,label=workshopOption(city,detail,qty)
        if detail=="WHALE_OIL" then return fuel,label end
        local grid,gridLabel=WingsCityGridOption(pid,city,qty)
        if grid==fuel then return fuel,label.." / "..gridLabel end
        return true,fuel and label or gridLabel
    elseif detail=="PACKAGED_TIME" then
        local hash,cost,progress=ExposedMembers.WingsQueueQuote(pid,city:GetID())
        if not hash or cost<=progress then return false,"No unfinished production" end
        if (city:GetProperty("WingsTT2_"..hash) or 0)>=5 then return false,"Current item already accelerated five times" end
        return qty>=1,qty>=1 and "Advance production" or "Requires 1 Packaged Time"
    elseif detail=="COMMERCIAL_TIME" then
        for _,index in ipairs(Map.GetCityPlots():GetPurchasedPlots(city)) do
            local plot=Map.GetPlotByIndex(index)
            if plot and plot:GetOwner()==pid then
                local district=CityManager.GetDistrictAt(plot:GetX(),plot:GetY())
                if plot:IsImprovementPillaged() or (district and district:IsPillaged()) then
                    return qty>=1,qty>=1 and "Repair a pillaged tile" or "Requires 1 Commercial Time Technology"
                end
            end
        end
        return false,"No pillaged improvements or districts"
    end
end

local function pickTarget(add,pid,detail,mode,back)
    add("‹  Back to "..name(detail),back)
    local p=Players[pid]
    local isCity,roster=mode=="city",mode=="loaded"
    local collection=isCity and p:GetCities() or p:GetUnits()
    local qty=p:GetResources():GetResourceAmount(GameInfo.Resources["RESOURCE_WINGS_"..detail].Index)
    local free
    if detail=="AGRO_PRODUCT" or detail=="MERMAID_PRODUCT" then
        free=qty+(detail=="AGRO_PRODUCT" and foodAccess(pid) or 0)
        for _,city in collection:Members() do
            for i=1,3 do
                if city:GetProperty("WingsRation"..i)==detail then free=free-1 end
            end
        end
    end
    local usable,planning,unavailable={},{},{}
    for _,obj in collection:Members() do
        if not roster or (combatUnit(obj) and bulletLoaded(obj)) then
            local eligible,reason,canPlan
            if isCity then eligible,reason,canPlan=cityTarget(pid,obj,detail,qty,free)
            else eligible,reason=unitTarget(detail,obj,qty,roster) end
            local label=isCity and Locale.Lookup(obj:GetName()) or unitLabel(obj)
            local group=eligible and usable or canPlan and planning or unavailable
            group[#group+1]={id=obj:GetID(),label=label.." · "..reason}
        end
    end
    for _,group in ipairs({usable,planning,unavailable}) do
        if #group>0 then
            local enabled=group~=unavailable
            local heading=group==planning and "Plan production" or group==unavailable and "Unavailable" or roster and "Equipped units" or "Can use now"
            add(heading,nil,nil,nil,nil,"section")
            table.sort(group,function(a,b) return a.label==b.label and a.id<b.id or a.label<b.label end)
            for _,target in ipairs(group) do
                local selectTarget
                if enabled then
                    selectTarget=function()
                        local obj=collection:FindID(target.id)
                        if obj and obj:GetOwner()==pid then
                            if isCity then UI.SelectCity(obj) else UI.SelectUnit(obj) end
                        end
                        back()
                    end
                end
                add(target.label,selectTarget)
            end
        end
    end
    if #usable==0 and #planning==0 and #unavailable==0 then
        add(roster and "None of your combat units has a loaded HP Bullet." or isCity and "You have no cities." or "You have no units.")
    end
end

local function tradeDetails(add,pid,detail)
    local bids=ExposedMembers.WingsProductBids and ExposedMembers.WingsProductBids(pid,detail) or {}
    if #bids==0 and GameInfo.Resources["RESOURCE_WINGS_"..detail].ResourceClassType=="RESOURCECLASS_STRATEGIC" then
        add("No standing AI buy order for your available stock.")
    end
    for _,bid in ipairs(bids) do
        local buyer=GameInfo.Civilizations[PlayerConfigurations[bid.buyer]:GetCivilizationTypeName()]
        add("Sell "..bid.quantity.." to "..Locale.Lookup(buyer.Name).." for "..bid.gold.." Gold","mk.sell",
            {buyer=bid.buyer,product=detail,issued=bid.issued})
    end
    local premium=ExposedMembers.WingsLuxuryPremiums and ExposedMembers.WingsLuxuryPremiums(pid,detail)
    if premium then
        add(premium.terms)
        for _,payment in ipairs(premium.payments) do
            local partner=payment.buyer==pid and payment.seller or payment.buyer
            local config=PlayerConfigurations[partner]
            if config then
                local partnerName=GameInfo.Civilizations[config:GetCivilizationTypeName()].Name
                local tag=payment.buyer==pid and "LOC_WINGS_PREMIUM_PAID" or "LOC_WINGS_PREMIUM_RECEIVED"
                add(Locale.Lookup(tag,payment.turn,payment.gold,Locale.Lookup(partnerName)))
            end
        end
    end
    add("Trade whole copies through Diplomacy → Make Deal → Resources.")
    if detail=="AGRO_PRODUCT" then
        add("Supply contracts · 1 copy for 30 turns",nil,nil,nil,nil,"section")
        foodContracts(add,pid)
    end
end

-- Decision first, followed by the supplier and the full product rules.
local tips={
    AGRO_PRODUCT="Assign a shipment when a city needs food over several turns. Release the slot to move the benefit to another city.",
    MERMAID_PRODUCT="Keep a ration assigned for growth. If a wonder is the priority, release a copy and spend it on the city building the wonder.",
    WHALE_OIL="Burn Oil in the city where you want extra Production for the next three turns. As U Corp, check how much Oil your fleet needs before spending a barrel.",
    AUGMENTATIONS="Keep copies while you want more Production across your empire. Exporting a copy gives up its domestic bonus.",
    BOLUS="Keep a copy before training combat units. The extra maximum HP applies to newly raised units.",
    SOLUTION="As K Corp, load a unit before it goes into combat, or package the Solution if you want a bullet you can sell.",
    SUFFERING="As K Corp, queue refinement once you have two whole Suffering and room for another Solution. Other civilizations can sell whole units to K Corp.",
    HEALING_PRODUCT="As an importer, bring damaged units back inside your borders before the turn ends. The same copy can treat them on later turns.",
    HP_BULLETS="Load a unit before a fight. Once it drops below half health, select Use on its unit panel to heal immediately and keep moving.",
    BATTER="As N Corp, keep three Batter for an Inquisitor or turn them into a memory. Choose Training for a military unit and Entertainment for city amenities.",
    ENTERTAINMENT="Keep spare copies when cities need Amenities. Check the reserved count before selling copies that supply a vending machine.",
    TRAINING="Move a combat unit into your Encampment before spending a can. Keep spare cans for income if you have no unit to train.",
    PACKAGED_TIME="After TT2, choose a city working on an expensive queue item. Each use adds a tenth of the item's full cost.",
    COMMERCIAL_TIME="Use after a unit has attacked or spent movement, or choose a city with a pillaged tile. Each use costs one technology.",
    ENKEPHALIN="Use one box to boost Production in any era. Save four boxes if the city needs Power after Electricity, or spend two to overcharge an E.G.O Agent."
}

function WingsProductPanel(add,pid,city,unit,detail,showAll,navigate,goOrders,picker,tab)
    local p=Players[pid]
    local stock=p:GetResources()
    local civ=PlayerConfigurations[pid]:GetCivilizationTypeName()
    local function isWing(code) return civ=="CIVILIZATION_WINGS_"..code end
    local function balance(key) return stock:GetResourceAmount(GameInfo.Resources["RESOURCE_WINGS_"..key].Index) end
    local function quantity(key)
        local n=balance(key)
        if key=="SOLUTION" or key=="SUFFERING" then n=n+(p:GetProperty("WingsKNHalf_"..key) or 0)/2 end
        local number=string.format("%g",n)
        local resource=GameInfo.Resources["RESOURCE_WINGS_"..key]
        if resource.ResourceClassType=="RESOURCECLASS_STRATEGIC" then
            number=number.." / "..ExposedMembers.WingsResourceCapacity(pid,resource.Index)
        end
        if key=="AGRO_PRODUCT" then
            local access=foodAccess(pid)
            if access>0 then number=number.."  +"..access.." leased";n=n+access end
        end
        return number,n
    end
    local function icon(key) return "ICON_RESOURCE_WINGS_"..key end
    if detail then
        add(name(detail),nil,nil,icon(detail),quantity(detail),"product-heading")
    end
    if picker then pickTarget(add,pid,detail,picker,function() navigate(detail,showAll) end); return end
    local fighter=combatUnit(unit)
    local armed=fighter and bulletLoaded(unit)
    if not detail then
        local displayed=0
        local loaded,ready=0,0
        for _,u in p:GetUnits():Members() do
            if combatUnit(u) and bulletLoaded(u) then
                loaded=loaded+1
                if u:GetDamage()>u:GetMaxDamage()/2 then ready=ready+1 end
            end
        end
        local reserved={AGRO_PRODUCT=0,MERMAID_PRODUCT=0,ENTERTAINMENT=0}
        local burning={}
        local generators=0
        local machine=GameInfo.Buildings.BUILDING_WINGS_OPERATING_MACHINE.Index
        for _,c in p:GetCities():Members() do
            if (c:GetProperty("WingsGridExpiry") or 0)>Game.GetCurrentGameTurn() then generators=generators+1 end
            local fuel=runningFuel(c)
            if fuel then burning[fuel]=(burning[fuel] or 0)+1 end
            for slot=1,3 do
                local ration=c:GetProperty("WingsRation"..slot)
                if ration=="AGRO_PRODUCT" or ration=="MERMAID_PRODUCT" then reserved[ration]=reserved[ration]+1 end
            end
            if c:GetBuildings():HasBuilding(machine) then reserved.ENTERTAINMENT=reserved.ENTERTAINMENT+2 end
        end
        local spent=#(p:GetProperty("WingsMermaidDebits") or {})
        local commercial=isWing("T") or Game:GetProperty("WingsTT4")
        local function benefit(key,n,home)
            if key=="AGRO_PRODUCT" then
                return math.max(0,n-reserved[key]).." free to assign · +5 Food per turn in a City Center or +2 Gold and +2 Production in a powered Nest."
            elseif key=="MERMAID_PRODUCT" then
                local status=math.max(0,n-reserved[key]).." free"
                if spent>0 then status=status..", "..spent.." spent" end
                return status.." · Assign for +3 Food per turn or spend 1 to build 5% of a wonder."
            elseif key=="WHALE_OIL" then
                local use="Burn 1 for +1 Production/turn in a city for 3 turns."
                if not home then return use end
                local budget=p:GetProperty("WingsUBudget") or {}
                return use..string.format(" Fleet uses %d Oil per turn. Whale harvest adds %d per turn.",budget.upkeep or 0,budget.income or 0)
            elseif key=="AUGMENTATIONS" then
                if n<=0 then return "Keep a copy for +2% Production in every city." end
                return "+"..(2*n).."% Production in every city while held (+2% per copy)."
            elseif key=="BOLUS" then
                if n<=0 then return "Each copy gives 1 Amenity and +4 max HP to new combat units." end
                return "+"..n.." Amenities across your cities and +"..(4*n).." max HP for new combat units while held."
            elseif key=="SOLUTION" then
                if home then return "Spend 1 to load a combat unit or package an HP Bullet for trade." end
                return "Sell whole units to K Corp. Buy packaged HP Bullets to heal your own troops."
            elseif key=="SUFFERING" then
                if home then return "Queue refining at a working Home of a Tearful Entity. Each project turns 2 Suffering into 1 Solution." end
                return "Witness combat, pillaging or disasters to earn it. Sell whole units to K Corp for refining."
            elseif key=="HEALING_PRODUCT" then
                if home then return "Export to other nations. Units ending their turn in K territory already recover 35% of max HP." end
                local rate=n>0 and math.min(100,n*10).."% of max HP" or "10% of max HP per copy"
                return "Units ending their turn in your territory recover "..rate.."."
            elseif key=="HP_BULLETS" then
                local status=loaded>0 and ready.." ready to fire" or "Load 1 onto a combat unit"
                return status.." · Fire below 50% HP to heal to 85% without spending movement."
            elseif key=="BATTER" then
                if home then return "Spend 3 to train an Inquisitor in a city or make one Entertainment or Training Memory." end
                return "Sell to N Corp for Inquisitors and canned memories. Buy finished memories to use them."
            elseif key=="ENTERTAINMENT" then
                if n<=0 then return "Each spare copy provides 6 Amenities. The first three earn 2 Gold each at turn start." end
                local spare=math.max(0,n-reserved[key])
                local machines=reserved[key]/2
                local benefit=string.format("%d spare · +%d Amenities, +%d Gold next turn.",spare,6*spare,2*math.min(3,spare))
                if machines>0 then
                    benefit=benefit..string.format(" %d in machines give +%d Amenities, +%d Gold, +%d Tourism.",reserved[key],8*machines,4*machines,6*machines)
                end
                return benefit
            elseif key=="TRAINING" then
                local income=math.min(3,math.max(0,n))
                return "Spend 1 at your Encampment for a promotion or permanent +2 attack. +"..income.." Gold next turn from stored cans."
            elseif key=="PACKAGED_TIME" then
                local speed=Game:GetProperty("WingsTT2") and "Spend 1 for 10% of a queue item's cost." or "TT2 needed for a 10% Production boost."
                return speed..(commercial and " Convert 1 to Commercial Time." or " TT4 needed to convert to Commercial Time.")
            elseif key=="COMMERCIAL_TIME" then
                return (commercial and "Spend 1" or "After T Corp completes TT4, spend 1").." to restore movement and attacks or repair a pillaged improvement or district."
            elseif key=="ENKEPHALIN" then
                local grid=p:GetTechs():HasTech(GameInfo.Technologies.TECH_ELECTRICITY.Index) and "4 boxes give" or "After Electricity, 4 boxes give"
                return "Burn 1 box for +2 Production/turn in a city for 3 turns. "..grid.." +4 Power for 5 turns. Spend 2 for +7 Strength on an E.G.O Agent for 3 turns."
            end
        end
        local wanted={}
        for _,bid in ipairs(ExposedMembers.WingsProductBids and ExposedMembers.WingsProductBids(pid,nil) or {}) do
            wanted[bid.product]=true
        end
        if isWing("R") then add("Hatchery roster",goOrders,nil,"ICON_BUILDING_WINGS_HATCHERY",tostring(p:GetProperty("WingsMaterial") or 0).." material") end
        if isWing("W") then add("Station dispatch",goOrders,nil,"ICON_BUILDING_WINGS_WARP_STATION",tostring(p:GetProperty("WingsKits") or 0).." kits") end
        local function list(home)
            local heading=false
            for _,item in ipairs(catalog) do
                local key=item[1]
                local count,n=quantity(key)
                if home==isWing(item[2]) and (showAll or n>0 or home or burning[key] or (key=="ENKEPHALIN" and generators>0) or (key=="MERMAID_PRODUCT" and spent>0)
                    or (key=="HP_BULLETS" and (loaded>0 or p:GetProperty("WingsKNBulletHistory")))) then
                    if not heading then
                        add(home and "Domestic products · empire stock" or showAll and "Other suppliers · empire stock" or "Imports and common stock",nil,nil,nil,nil,"section")
                        heading=true
                    end
                    local label=name(key)
                    if burning[key] then label=label.."  ·  Fueling "..burning[key]..(burning[key]==1 and " city" or " cities") end
                    if key=="HP_BULLETS" then label=label.."  ·  "..loaded.." loaded" end
                    if key=="ENKEPHALIN" and generators>0 then label=label.."  ·  "..generators.." active "..(generators==1 and "generator" or "generators") end
                    if wanted[key] then label=label.."  ·  "..Locale.Lookup("LOC_WINGS_MARKET_BUYER") end
                    local tradeOnly=not home and (key=="SOLUTION" or key=="SUFFERING" or key=="BATTER")
                    add(label,function() navigate(key,showAll,nil,tradeOnly and "trade" or "use") end,nil,icon(key),count,"product",benefit(key,n,home))
                    displayed=displayed+1
                end
            end
        end
        list(true)
        list(false)
        if displayed==0 then add("Your inventory is empty. Browse the catalog to see what other Wings can supply.") end
        add(showAll and "Show my products" or "Browse all suppliers",function() navigate(nil,not showAll) end)
        return
    end
    if tab=="trade" then tradeDetails(add,pid,detail);return end
    if tab=="guide" then
        add("When to use it",nil,nil,nil,nil,"section")
        add(tips[detail])
        add("Supply and effects",nil,nil,nil,nil,"section")
        for _,item in ipairs(catalog) do
            if item[1]==detail then add(item[3]);break end
        end
        return
    end
    -- Keep eligible orders and target selection above background and history.
    local render=add
    local commands,targets,notes={},{},{}
    add=function(label,key,args,image,value,role,subtitle)
        local bucket=notes
        if role=="target" then
            bucket=targets
        elseif type(key)=="string" or role=="action" then
            bucket=commands
            if args and args.unitID and unit and unit:GetID()==args.unitID then
                subtitle=unitLabel(unit)
            elseif args and args.cityID then
                local targetCity=city and city:GetID()==args.cityID and city or p:GetCities():FindID(args.cityID)
                if targetCity then subtitle=Locale.Lookup(targetCity:GetName()) end
            end
        end
        bucket[#bucket+1]={label,key,args,image,value,role,subtitle}
    end
    -- Collect the actual available orders and their target IDs from the existing
    -- panels. A product may have more than one target, e.g. several pillaged tiles.
    local actions={}
    local function collect(label,key,args)
        if type(key)~="string" then return end
        if key=="kn.equip" then key=key.."."..args.source end
        actions[key]=actions[key] or {}
        table.insert(actions[key],{label=label,args=args})
    end
    local function order(key,hint)
        if not actions[key] then if hint then add(hint) end; return end
        local dispatch=key:match("^(kn%.equip)%.") or key
        for _,cmd in ipairs(actions[key]) do add(cmd.label,dispatch,cmd.args) end
    end
    local qty=balance(detail)
    local function need(cost,hint)
        if qty<cost then return "Requires "..cost.." "..name(detail)..". You have "..qty.." available." end
        return hint
    end
    if detail=="SOLUTION" or detail=="HP_BULLETS" or detail=="BATTER" or detail=="TRAINING" then
        WingsPanelKN(collect,pid,city,unit,true)
    elseif detail=="PACKAGED_TIME" or detail=="COMMERCIAL_TIME" or detail=="ENKEPHALIN" then
        WingsPanelLT(collect,pid,city,unit,true)
    end
    if detail=="AGRO_PRODUCT" or detail=="MERMAID_PRODUCT" then
        local used,allocated=0,{}
        for _,c in p:GetCities():Members() do
            local slots=0
            for i=1,3 do if c:GetProperty("WingsRation"..i)==detail then slots=slots+1 end end
            if slots>0 then
                used=used+slots
                allocated[#allocated+1]=Locale.Lookup(c:GetName()).." ("..slots..")"
            end
        end
        local free=math.max(0,qty+(detail=="AGRO_PRODUCT" and foodAccess(pid) or 0)-used)
        add(used.." allocated   /   "..free.." available")
        if used>0 then table.sort(allocated);add("Supplied cities · "..table.concat(allocated,", ")) end
        if detail=="MERMAID_PRODUCT" then
            local spent=#(p:GetProperty("WingsMermaidDebits") or {})
            if spent>0 then add(spent.." spent on wonder construction and currently exhausted.") end
        end
        if city then
            add(Locale.Lookup(city:GetName()))
            local capacity=city:GetProperty("WingsHasNests") and WingsNest.powered(city) and 3 or 2
            for i=1,capacity do
                local slot=city:GetProperty("WingsRation"..i)
                local location=i==3 and "Nest" or "City Center "..i
                if slot==detail then
                    add("Release "..location.." allocation","fd.release",{cityID=city:GetID(),slot=i})
                elseif slot then add(location.." · "..name(slot))
                elseif free>0 then
                    local benefit=detail=="MERMAID_PRODUCT" and "+3 Food" or i==3 and "+2 Gold, +2 Production" or "+5 Food"
                    add("Supply "..location.."   "..benefit,"fd.assign",{cityID=city:GetID(),product=detail,slot=i})
                else add(location.." · vacant") end
            end
            if detail=="AGRO_PRODUCT" and free>0 and qty>0 and not city:GetProperty("WingsFoodDeliveryEnds") then
                add("Consume 1 shipment for +5 Food this turn","fd.deliver",{cityID=city:GetID()})
            end
            if detail=="MERMAID_PRODUCT" and free>0 then
                local hash,cost,progress=ExposedMembers.WingsQueueQuote(pid,city:GetID())
                local wonder=hash and GameInfo.Buildings[hash]
                if wonder and wonder.IsWonder and progress<cost then
                    add("Spend 1 on "..Locale.Lookup(wonder.Name).."   +"..math.min(cost-progress,math.max(1,math.floor(cost*.05+.5))).." Production","fd.wonder",{cityID=city:GetID()})
                else add("Queue a wonder here to spend a free copy on construction.") end
            end
        end
        if used>0 or free>0 then add("Choose a city…",function() navigate(detail,showAll,"city") end,nil,nil,nil,"target") end
    elseif detail=="WHALE_OIL" then
        WingsCityFuelOptions(add,pid,city,detail)
        if isWing("U") then
            local budget=p:GetProperty("WingsUBudget") or {}
            add("Automatic fleet upkeep · "..(budget.upkeep or 0).." Oil per turn. Harvest · +"..(budget.income or 0).." Oil per turn.")
            add("Open fleet orders",goOrders,nil,nil,nil,"action")
        end
    elseif detail=="AUGMENTATIONS" then
        add("Automatic empire Production bonus   +"..(qty*2).."%")
    elseif detail=="BOLUS" then
        add("Automatic benefit   "..qty.." Amenities and +"..(qty*4).." HP for new combat units")
    elseif detail=="HEALING_PRODUCT" then
        if isWing("K") then
            add("Export this luxury through Diplomacy. Your territory already heals units there for 35% of maximum HP at turn end.")
        else add("Automatic at turn end · restore "..math.min(100,math.max(0,qty)*10).."% of maximum HP to units in your territory. The copies stay in stock.") end
        local receipt=p:GetProperty("WingsKNHealingReceipt")
        if receipt then add(Locale.Lookup("LOC_WINGS_MEDICAL_RECEIPT",receipt.turn,receipt.units,receipt.hp)) end
    elseif detail=="ENTERTAINMENT" then
        local used=0
        local marker=GameInfo.Buildings.BUILDING_WINGS_OPERATING_MACHINE.Index
        for _,c in p:GetCities():Members() do
            if c:GetBuildings():HasBuilding(marker) then used=used+2 end
        end
        local spare=math.max(0,qty-used)
        add(used.." copies reserved. Spare copies provide "..(6*spare).." Amenities and "..(2*math.min(3,spare)).." Gold next turn at current stock.")
    elseif detail=="SUFFERING" then
        if isWing("K") then
            add("In a city with an operating Home, choose Production → Refine Content of Suffering. Completion consumes 2 Suffering and needs space for 1 Solution.")
        else add("Trade whole units to K Corp for refining. Half units accumulate until you have a whole unit.") end
    elseif detail=="SOLUTION" and not isWing("K") then
        add("Trade whole Solution to K Corp. To equip your own units, acquire packaged HP Bullets.")
        add("View HP Bullets",function() navigate("HP_BULLETS",showAll) end)
    elseif detail=="SOLUTION" or detail=="HP_BULLETS" then
        if detail=="SOLUTION" then order("kn.pack",need(1,"HP Bullet storage is full.")) end
        local loaded=bulletCount(p)
        add("Packaged HP Bullets in stock · "..balance("HP_BULLETS").."     Loaded on units · "..loaded)
        if loaded>0 then add("View equipped units ("..loaded..")",function() navigate(detail,showAll,"loaded") end,nil,nil,nil,"target") end
        if fighter then
            add(unitLabel(unit)..(armed and " · HP Bullet loaded" or " · No bullet loaded"))
        end
        if armed then order("kn.heal","Fire when this unit falls below 50% health.")
        else order("kn.equip."..detail,need(1,"Select a combat unit to load a bullet.")) end
        if detail=="HP_BULLETS" then
            local history=p:GetProperty("WingsKNBulletHistory") or {}
            if #history>0 then add(Locale.Lookup("LOC_WINGS_MEDICAL_HISTORY"),nil,nil,nil,nil,"section") end
            for _,r in ipairs(history) do
                local result=r.kind=="FIRED" and Locale.Lookup("LOC_WINGS_MEDICAL_FIRED",r.restored) or
                    Locale.Lookup(r.kind=="SOLUTION" and "LOC_WINGS_MEDICAL_FROM_SOLUTION" or "LOC_WINGS_MEDICAL_FROM_PACK")
                add(Locale.Lookup("LOC_WINGS_MEDICAL_RECORD",r.turn,Locale.Lookup(r.name),r.x,r.y,result))
            end
        end
    elseif detail=="BATTER" then
        if isWing("N") then
            order("kn.entertainment",need(3,"Found a city to can an Entertainment Memory."))
            order("kn.training",need(3,"Training Memory storage is full."))
        else add("Trade Batter to N Corp. Acquire finished cans to use Training or Entertainment Memories.") end
    elseif detail=="TRAINING" then
        add("Instruction income at current stock   +"..math.min(3,math.max(0,qty)).." Gold next turn")
        local camp=fighter and select(3,WingsTrainingChoices(unit))
        if qty<1 then add(need(1))
        elseif not fighter or not camp then add("Move a combat unit onto your Encampment and select it. Its can button also opens these choices.")
        else
            order("kn.drill","This unit already has a promotion available or cannot earn another.")
            order("kn.attack","This unit already has the permanent attack bonus.")
        end
    elseif detail=="PACKAGED_TIME" then
        if Game:GetProperty("WingsTT2") then
            order("lt.shorten",need(1,city and "Choose an unfinished queue item with fewer than five accelerations." or "Select a city with production in progress."))
        else add("Acceleration unlocks when T Corp completes TT2 Protocol.") end
        if isWing("T") or Game:GetProperty("WingsTT4") then order("lt.convert",need(1,"Commercial Time Technology storage is full."))
        else add("Conversion unlocks when T Corp completes TT4 Protocol.") end
    elseif detail=="COMMERCIAL_TIME" then
        if isWing("T") or Game:GetProperty("WingsTT4") then
            if qty<1 then add(need(1)) else
                local movement=fighter and (unit.GetMovementMovesRemaining or unit.GetMovesRemaining)
                if movement and unit.GetAttacksRemaining then
                    add("Selected unit has "..unit:GetAttacksRemaining().." attacks and "..movement(unit).." movement remaining.")
                end
                if fighter and not timeResetUseful(unit) then add("This unit has full movement and attacks available.")
                else order("lt.reset","Select a combat unit to restore its movement and attacks.") end
                order("lt.repair",city and "This city has no pillaged improvement or district to repair." or "Select the city that owns the pillaged tile.")
            end
        else add("Use unlocks when T Corp completes TT4 Protocol.") end
    elseif detail=="ENKEPHALIN" then
        WingsCityFuelOptions(add,pid,city,detail)
        local chargeEnds=unit and unit:GetProperty("WingsOvercharge")
        if chargeEnds then add(Locale.Lookup(unit:GetName()).." · Overcharge through turn "..(chargeEnds-1)) end
        order("lt.charge",need(2,unit and unit:GetProperty("WingsOvercharge") and "Overcharge is already active on this agent." or "Select an E.G.O Agent to overcharge."))
    end
    if fuelProduction[detail] then
        for _,other in p:GetCities():Members() do
            if not city or other:GetID()~=city:GetID() then
                local fuel,turns=runningFuel(other)
                local gridEnds=other:GetProperty("WingsGridExpiry") or 0
                local effects={}
                if fuel==detail then effects[#effects+1]="+"..fuelProduction[fuel].." Production for "..turns.." more "..(turns==1 and "turn" or "turns") end
                if detail=="ENKEPHALIN" and gridEnds>Game.GetCurrentGameTurn() then
                    effects[#effects+1]="+4 Power through turn "..(gridEnds-1)
                end
                if #effects>0 then
                    local cid=other:GetID()
                    add(Locale.Lookup(other:GetName()).." · "..table.concat(effects," / "),function()
                        local target=p:GetCities():FindID(cid)
                        if target and target:GetOwner()==pid then UI.SelectCity(target) end
                    end)
                end
            end
        end
    end
    local ingredient
    if detail=="HP_BULLETS" and isWing("K") then ingredient="SOLUTION"
    elseif (detail=="TRAINING" or detail=="ENTERTAINMENT") and isWing("N") then ingredient="BATTER"
    elseif detail=="COMMERCIAL_TIME" and (isWing("T") or Game:GetProperty("WingsTT4")) then ingredient="PACKAGED_TIME" end
    if ingredient then add("Make more from "..name(ingredient),function() navigate(ingredient,showAll) end) end
    local commercial=detail=="COMMERCIAL_TIME" and qty>=1 and (isWing("T") or Game:GetProperty("WingsTT4"))
    local medical=detail=="HP_BULLETS" or (detail=="SOLUTION" and isWing("K"))
    if (medical and qty>=1) or (detail=="TRAINING" and qty>=1) or commercial or (detail=="ENKEPHALIN" and qty>=2) then
        add("Choose a unit…",function() navigate(detail,showAll,"unit") end,nil,nil,nil,"target")
    end
    if (detail=="PACKAGED_TIME" and qty>=1 and Game:GetProperty("WingsTT2")) or commercial or
       (fuelProduction[detail] and qty>=1) or
       (detail=="SUFFERING" and isWing("K")) or (detail=="BATTER" and qty>=3 and isWing("N")) then
        add("Choose a city…",function() navigate(detail,showAll,"city") end,nil,nil,nil,"target")
    end
    if city and ((detail=="SUFFERING" and isWing("K") and hasOperatingHome(city)) or (detail=="BATTER" and isWing("N"))) then
        add("Open production in "..Locale.Lookup(city:GetName()),function()
            WingsClosePanel()
            UI.SelectCity(city)
            LuaEvents.CityPanel_ProductionOpen()
        end,nil,nil,nil,"action")
    end
    local function flush(rows)
        for _,row in ipairs(rows) do render(table.unpack(row,1,7)) end
    end
    if #commands>0 then
        render("Available now",nil,nil,nil,nil,"section")
        flush(commands)
    end
    flush(targets)
    flush(notes)
end
