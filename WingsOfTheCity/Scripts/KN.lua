-- Loaded from the shared gameplay context. State is stored on game objects for saves and multiplayer.
local knResource = {}
for _, suffix in ipairs({"SOLUTION","SUFFERING","HP_BULLETS","HEALING_PRODUCT","BATTER","ENTERTAINMENT","TRAINING"}) do
  knResource[suffix] = GameInfo.Resources["RESOURCE_WINGS_"..suffix].Index
end
local knCampus = GameInfo.Districts.DISTRICT_CAMPUS.Index
local knHome = GameInfo.Buildings.BUILDING_WINGS_TEARFUL_HOME.Index
local knWonder = GameInfo.Buildings.BUILDING_WINGS_GRAND_MAGISIN.Index
local knMachine = GameInfo.Buildings.BUILDING_WINGS_SUICIDE_VENDING_MACHINE.Index
local knOperating = GameInfo.Buildings.BUILDING_WINGS_OPERATING_MACHINE.Index
local knStaff = GameInfo.Units.UNIT_WINGS_EXCISION_STAFF.Index
local knInquisitor = GameInfo.Units.UNIT_WINGS_INQUISITOR.Index
local knBulletAbility = "ABILITY_WINGS_HP_BULLET"
local knCombatAbility = "ABILITY_WINGS_TRAINING"

local function wing(pid, code)
  return PlayerConfigurations[pid] and PlayerConfigurations[pid]:GetCivilizationTypeName() == "CIVILIZATION_WINGS_"..code
end
local function balance(p, kind)
  return p:GetResources():GetResourceAmount(knResource[kind])
end
local function change(p, kind, n)
  p:GetResources():ChangeResourceAmount(knResource[kind], n)
end
local function capacity(p, kind)
  local resources=p:GetResources()
  return resources.GetResourceStockpileCap and resources:GetResourceStockpileCap(knResource[kind])
    or (ExposedMembers and ExposedMembers.WingsResourceCapacity and ExposedMembers.WingsResourceCapacity(p:GetID(),knResource[kind]))
    or GameInfo.Resource_Consumption["RESOURCE_WINGS_"..kind].StockpileCap
end
local storedKinds={[knResource.SOLUTION]="SOLUTION",[knResource.TRAINING]="TRAINING"}
-- Native deals count whole resources. A whole delivery can fill the last slot
-- and displace a half-unit of unfinished Solution.
function WingsCanStoreDelivery(p, resourceType, quantity)
  local kind=resourceType=="RESOURCE_WINGS_SOLUTION" and "SOLUTION"
      or resourceType=="RESOURCE_WINGS_TRAINING" and "TRAINING"
  return not kind or quantity<=capacity(p,kind)-balance(p,kind)
end
local function checkStock(p,kind,firstLoad)
  local limit=capacity(p,kind)
  local amount=balance(p,kind)
  local key="WingsKNLegacy_"..kind
  local previous=p:GetProperty(key)
  -- Existing excess may be spent or exported. Lower its allowance as it leaves.
  local allowed=math.max(limit,firstLoad and amount or previous or 0)
  local retained=math.min(amount,allowed)
  local legacy=retained>limit and retained or nil
  if legacy~=previous then p:SetProperty(key,legacy) end
  if kind=="SOLUTION" and amount>=limit and (p:GetProperty("WingsKNHalf_SOLUTION") or 0)>0 then
    p:SetProperty("WingsKNHalf_SOLUTION",0)
  end
  if amount>allowed then change(p,kind,allowed-amount) end
end
local function checkStores(p)
  local firstLoad=not p:GetProperty("WingsKNStorageInitialized")
  checkStock(p,"SOLUTION",firstLoad)
  checkStock(p,"TRAINING",firstLoad)
  if firstLoad then p:SetProperty("WingsKNStorageInitialized",true) end
end
local function resourceChanged(pid,index)
  local kind=storedKinds[index]
  local p=Players[pid]
  if kind and p and p:GetProperty("WingsKNStorageInitialized") then checkStock(p,kind,false) end
end
if Events.PlayerResourceChanged then Events.PlayerResourceChanged.Add(resourceChanged) end
local function activeBuilding(city, index)
  local buildings = city:GetBuildings()
  return buildings:HasBuilding(index) and not buildings:IsPillaged(index)
end
local function sortedCities(p)
  local cities = {}
  for _,city in p:GetCities():Members() do table.insert(cities, city) end
  table.sort(cities,function(a,b) return a:GetID()<b:GetID() end)
  return cities
end
local function editBuilding(city,index,wanted)
  if city:GetBuildings():HasBuilding(index) == wanted then return end
  if wanted then
    city:GetBuildQueue():CreateBuilding(index)
  else
    city:GetBuildings():RemoveBuilding(index)
  end
end
local function claimedPlots(city)
  local ids={}
  for _,plot in ipairs(city:GetOwnedPlots() or {}) do ids[#ids+1]=plot:GetIndex() end
  table.sort(ids)
  return ids
end
local function ensureCampus(city)
  if city:GetBuildings():HasBuilding(knHome) then return end
  local best,bestScore
  for _,index in ipairs(claimedPlots(city)) do
    local plot=Map.GetPlotByIndex(index)
    if plot:GetDistrictType()==knCampus then
      if city:GetDistricts():HasDistrict(knCampus,true,true) then city:GetBuildQueue():CreateBuilding(knHome) end
      return
    end
    if plot:GetDistrictType()<0 and plot:GetWonderType()<0 and plot:GetImprovementType()<0
      and not plot:IsWater() and not plot:IsImpassable() and not plot:IsNaturalWonder()
      and Map.GetPlotDistance(city:GetX(),city:GetY(),plot:GetX(),plot:GetY())<=3 then
      local resource=GameInfo.Resources[plot:GetResourceType()]
      local feature=GameInfo.Features[plot:GetFeatureType()]
      local removable=feature and (feature.Removable==true or feature.Removable==1)
      local legal=plot.CanHaveDistrict and plot:CanHaveDistrict(knCampus,city:GetOwner(),city:GetID())
      -- The grant precedes normal technology unlocks and can clear ordinary woods, jungle, marsh or a bonus resource.
      if (not resource or resource.ResourceClassType=="RESOURCECLASS_BONUS") and (not feature or removable or legal) then
        local score=(resource and 4 or 0)+(feature and 2 or 0)+(legal and 0 or 1)
        if not bestScore or score<bestScore then best,bestScore=plot,score end
      end
    end
  end
  if not best then return end
  local feature=GameInfo.Features[best:GetFeatureType()]
  local resource=GameInfo.Resources[best:GetResourceType()]
  local amount=resource and math.max(1,best:GetResourceCount()) or 0
  local clear=feature and (feature.Removable==true or feature.Removable==1)
  if resource then ResourceBuilder.SetResourceType(best,-1) end
  if clear then TerrainBuilder.SetFeatureType(best,-1) end
  city:GetBuildQueue():CreateIncompleteDistrict(knCampus,best:GetIndex(),100)
  if best:GetDistrictType()==knCampus then
    city:GetBuildQueue():CreateBuilding(knHome)
  else
    if clear then TerrainBuilder.SetFeatureType(best,feature.Index) end
    if resource then ResourceBuilder.SetResourceType(best,resource.Index,amount) end
  end
end
-- The diplomacy requirement must be evaluated on a player, outside unit combat resolution.
local function syncWartime(p,unit)
  if unit:GetType()~=knInquisitor then return end
  local desired=0
  for _,other in ipairs(PlayerManager.GetAliveIDs()) do
    if other~=p:GetID() and not Players[other]:IsBarbarian() and p:GetDiplomacy():IsAtWarWith(other) then
      desired=1
      break
    end
  end
  local abilities=unit:GetAbility()
  local old=abilities:GetAbilityCount("ABILITY_WINGS_WARTIME")
  if old>=0 and old~=desired then abilities:ChangeAbilityCount("ABILITY_WINGS_WARTIME",desired-old) end
end
Events.LoadGameViewStateDone.Add(function()
  for _,pid in ipairs(PlayerManager.GetAliveIDs()) do
    local p=Players[pid]
    if p and not p:IsBarbarian() then
      checkStores(p)
      if wing(pid,"N") then
        for _,unit in p:GetUnits():Members() do syncWartime(p,unit) end
      end
    end
  end
end)
local function onWarStateChanged(first,second)
  for _,id in ipairs({first,second}) do
    local p=Players[id]
    if p then
      for _,unit in p:GetUnits():Members() do syncWartime(p,unit) end
    end
  end
end
Events.DiplomacyDeclareWar.Add(onWarStateChanged)
Events.DiplomacyMakePeace.Add(onWarStateChanged)
local function wonderCity(p)
  for _,city in p:GetCities():Members() do
    if activeBuilding(city,knWonder) then return city end
  end
end
local function grantHalf(p, kind, halfUnits)
  local key = "WingsKNHalf_"..kind
  local total = (p:GetProperty(key) or 0) + halfUnits
  if kind=="SOLUTION" then
    total=math.min(total,2*math.max(0,capacity(p,kind)-balance(p,kind)))
  end
  if total>=2 then change(p,kind,math.floor(total/2)) end
  p:SetProperty(key,total%2)
end
local function settleSolution(p, city)
  local turn=Game.GetCurrentGameTurn()
  if not activeBuilding(city,knHome) or city:GetProperty("WingsSolutionTurn")==turn then return end
  local chemistry=p:GetTechs():HasTech(GameInfo.Technologies.TECH_CHEMISTRY.Index)
  grantHalf(p,"SOLUTION",chemistry and 3 or 2)
  city:SetProperty("WingsSolutionTurn",turn)
end
local function witnessed(x,y,halfUnits)
  if not x or not y or not Map.GetPlot(x,y) then return end
  for _,id in ipairs(PlayerManager.GetAliveIDs()) do
    local p = Players[id]
    local vis = PlayersVisibility[id]
    if p and not p:IsBarbarian() and vis and vis:IsVisible(x,y) then grantHalf(p,"SUFFERING",halfUnits) end
  end
end

local function updateCities(p)
  local cities = sortedCities(p)
  if #cities==0 then return 0 end
  local entertainment = math.max(0,balance(p,"ENTERTAINMENT"))
  -- Machines reserve two available luxury copies each. Returning or exporting a copy changes the allocation.
  for _,city in ipairs(cities) do
    local running = activeBuilding(city,knMachine) and entertainment>=2
    if running then entertainment=entertainment-2 end
    editBuilding(city,knOperating,running)
  end
  local total = entertainment*6
  local k = wing(p:GetID(),"K")
  for i,city in ipairs(cities) do
    local amenity = math.floor(total/#cities) + (i <= total%#cities and 1 or 0)
    if k then
      local base = 0
      for b in GameInfo.Buildings() do
        if (b.Entertainment or 0)>0 and not b.BuildingType:match("^BUILDING_WINGS_AMENITY_")
          and activeBuilding(city,b.Index) then base=base+b.Entertainment end
      end
      amenity = amenity+math.floor(base/2)
    end
    if city:GetProperty("WingsKNAmenities") ~= amenity then
      for iBit=0,13 do
        local bit = 2^iBit
        local index = GameInfo.Buildings["BUILDING_WINGS_AMENITY_"..string.format("%d",bit)].Index
        editBuilding(city,index,math.floor(amenity/bit)%2==1)
      end
      city:SetProperty("WingsKNAmenities",amenity)
    end
  end
  return entertainment
end

local function isSoldier(u)
  return u and not u:IsDead() and not u:IsDelayedDeath()
      and ((u:GetCombat() or 0)>0 or (u:GetRangedCombat() or 0)>0 or (u:GetBombardCombat() or 0)>0)
end
-- Keep a small trading stock in peacetime. During a war, supplies already in
-- hand can go to units immediately. A critically wounded unit always takes priority.
local function atWar(p)
  local pid=p:GetID()
  for _,other in ipairs(PlayerManager.GetAliveIDs()) do
    if other~=pid and not Players[other]:IsBarbarian() and p:GetDiplomacy():IsAtWarWith(other) then return true end
  end
  return false
end
local function instruct(p,u,war)
  local turn=Game.GetCurrentGameTurn()
  local cans=balance(p,"TRAINING")
  if cans<=0 or p:GetProperty("WingsAILessonTurn")==turn then return end
  local attack,needed=WingsTrainingChoices(u)
  if not attack and needed<=0 then return end
  if cans<=2 and needed<20 and not (war or war==nil and atWar(p)) then return end
  local order=needed>0 and (not attack or needed>=10) and "kn.drill" or "kn.attack"
  if WingsActionKN(p:GetID(),order,{unitID=u:GetID()}) then p:SetProperty("WingsAILessonTurn",turn) end
end
local function militaryProducts(p,k)
  local pid=p:GetID()
  local armedStock=balance(p,"HP_BULLETS")>0 or k and balance(p,"SOLUTION")>0
  local hasTraining=balance(p,"TRAINING")>0
  local war=(hasTraining or k and armedStock) and atWar(p)
  local troops={}
  for _,u in p:GetUnits():Members() do
    if (armedStock or hasTraining or u:GetDamage()>u:GetMaxDamage()/2) and isSoldier(u) then troops[#troops+1]=u end
  end
  table.sort(troops,function(a,b)
    local aDamage=a:GetDamage()*b:GetMaxDamage()
    local bDamage=b:GetDamage()*a:GetMaxDamage()
    return aDamage>bDamage or aDamage==bDamage and a:GetID()<b:GetID()
  end)
  local loads=0
  for _,u in ipairs(troops) do
    local critical=u:GetDamage()>u:GetMaxDamage()/2
    local args={unitID=u:GetID()}
    if armedStock and not WingsHasUnitAbility(u,knBulletAbility) and loads<2 then
      if balance(p,"HP_BULLETS")>0 and (not k or war or critical or balance(p,"HP_BULLETS")>2) then
        args.source="HP_BULLETS"
      elseif k and balance(p,"SOLUTION")>(critical and 0 or 2) then args.source="SOLUTION" end
      if args.source and WingsActionKN(pid,"kn.equip",args) then loads=loads+1 end
    end
    if critical and WingsHasUnitAbility(u,knBulletAbility) then WingsActionKN(pid,"kn.heal",args) end
    if hasTraining then instruct(p,u,war) end
  end
  if k and balance(p,"SOLUTION")>2 and balance(p,"HP_BULLETS")<3 then WingsActionKN(pid,"kn.pack",{}) end
end
GameEvents.OnUnitMoved.Add(function(pid,uid)
  local p=Players[pid]
  if not p or not p:IsMajor() or p:IsHuman() or balance(p,"TRAINING")<=0
    or p:GetProperty("WingsAILessonTurn")==Game.GetCurrentGameTurn() then return end
  local u=p:GetUnits():FindID(uid)
  if isSoldier(u) then instruct(p,u) end
end)
local function consumeFor(p,input,output,cost)
  local used=balance(p,output)
  if output=="SOLUTION" then used=used+(p:GetProperty("WingsKNHalf_SOLUTION") or 0)/2 end
  if balance(p,input)<cost or used+1>capacity(p,output) then return false end
  change(p,input,-cost)
  change(p,output,1)
  return true
end
local function contribute(p,city)
  local wonder = wonderCity(p)
  if not wonder or not city or city:GetPopulation()<=1 then return false end
  local required = wonder:GetProperty("WingsKNRequired") or 1
  local nextRequired = wonder:GetProperty("WingsKNNextRequired") or 1
  local progress = (wonder:GetProperty("WingsKNContribution") or 0)+1
  city:ChangePopulation(-1)
  if progress>=required then
    wonder:SetProperty("WingsKNLevel",(wonder:GetProperty("WingsKNLevel") or 0)+1)
    wonder:SetProperty("WingsKNRequired",nextRequired)
    wonder:SetProperty("WingsKNNextRequired",required+nextRequired)
    local kinds={"YIELD_CULTURE","YIELD_PRODUCTION","YIELD_SCIENCE"}
    local kind=kinds[Game.GetRandNum(#kinds,"Wings of the City: Grand Magisin yield")+1]
    wonder:AttachModifierByID("MOD_WINGS_MAGISIN_YIELD_GOLD")
    wonder:AttachModifierByID("MOD_WINGS_MAGISIN_"..kind)
    wonder:SetProperty("WingsKNLastYield",kind)
    progress=0
  end
  wonder:SetProperty("WingsKNContribution",progress)
  return true
end
local function localID(v)
  return type(v)=="number" and v>=0 and v==math.floor(v) and v<2147483647
end
local function recordBullet(p,unit,kind,restored)
  if not p:IsHuman() then return end
  local history=p:GetProperty("WingsKNBulletHistory") or {}
  local name=unit:GetName()
  table.insert(history,1,{turn=Game.GetCurrentGameTurn(),name=name,x=unit:GetX(),y=unit:GetY(),kind=kind,restored=restored})
  history[5]=nil
  p:SetProperty("WingsKNBulletHistory",history)
end
function WingsActionKN(pid,key,args)
  if not localID(pid) or type(key)~="string" or key:sub(1,3)~="kn." or type(args)~="table" then return false end
  local p=Players[pid]
  if not p or not p:IsAlive() then return false end
  local city=localID(args.cityID) and p:GetCities():FindID(args.cityID) or nil
  local unit=localID(args.unitID) and p:GetUnits():FindID(args.unitID) or nil
  if key=="kn.pack" then
    return wing(pid,"K") and consumeFor(p,"SOLUTION","HP_BULLETS",1)
  elseif key=="kn.contribute" then
    return wing(pid,"N") and contribute(p,city)
  elseif key=="kn.training" then
    return wing(pid,"N") and consumeFor(p,"BATTER","TRAINING",3)
  elseif key=="kn.entertainment" then
    if not wing(pid,"N") or not city or balance(p,"BATTER")<3 then return false end
    change(p,"BATTER",-3)
    city:AttachModifierByID("MOD_WINGS_CANNED_ENTERTAINMENT")
    updateCities(p)
    return true
  end
  if not isSoldier(unit) then return false end
  local ability=unit:GetAbility()
  if key=="kn.equip" then
    if ability:GetAbilityCount(knBulletAbility)~=0 then return false end
    local fromSolution=wing(pid,"K") and balance(p,"SOLUTION")>0
    local source=args.source or (fromSolution and "SOLUTION" or "HP_BULLETS")
    if source~="HP_BULLETS" and not (source=="SOLUTION" and wing(pid,"K")) then return false end
    if balance(p,source)<1 then return false end
    ability:ChangeAbilityCount(knBulletAbility,1)
    change(p,source,-1)
    recordBullet(p,unit,source)
    return true
  elseif key=="kn.heal" then
    if ability:GetAbilityCount(knBulletAbility)<1 or unit:GetDamage() <= unit:GetMaxDamage()/2 then return false end
    ability:ChangeAbilityCount(knBulletAbility,-1)
    local before=unit:GetDamage()
    unit:SetDamage(math.floor(unit:GetMaxDamage()*0.15+0.5))
    recordBullet(p,unit,"FIRED",before-unit:GetDamage())
    return true
  elseif key=="kn.drill" or key=="kn.attack" then
    if balance(p,"TRAINING")<1 then return false end
    local attack,needed=WingsTrainingChoices(unit)
    if key=="kn.drill" then
      if needed<=0 then return false end
      local xp=unit:GetExperience()
      local before=xp:GetExperiencePoints()
      xp:ChangeExperience(needed)
      if xp:GetExperiencePoints()<=before and not xp:CanPromote() then return false end
    else
      if not attack then return false end
      ability:ChangeAbilityCount(knCombatAbility,1)
    end
    change(p,"TRAINING",-1)
    return true
  end
  return false
end

local function reviveStaff(unit)
  local pid=unit:GetOwner()
  local plot=Map.GetPlot(unit:GetX(),unit:GetY())
  if unit:GetType()~=knStaff or not wing(pid,"K") or not plot or plot:GetOwner()~=pid then return end
  local p=Players[pid]
  -- Queue until the owner's next activation so the defeated unit has left its tile.
  local list=p:GetProperty("WingsKNRevivalQueue") or {}
  list[#list+1]={x=unit:GetX(),y=unit:GetY(),formation=unit:GetMilitaryFormation()}
  p:SetProperty("WingsKNRevivalQueue",list)
end
local function settleRevivals(p)
  local list=p:GetProperty("WingsKNRevivalQueue")
  if not list or #list==0 then return end
  local pending={}
  for _,record in ipairs(list) do
    local best,bestDist
    for _,city in ipairs(sortedCities(p)) do
      for _,index in ipairs(claimedPlots(city)) do
        local plot=Map.GetPlotByIndex(index)
        if not plot:IsWater() and not plot:IsImpassable() and #(Units.GetUnitsInPlot(plot) or {})==0 then
          local d=Map.GetPlotDistance(record.x,record.y,plot:GetX(),plot:GetY())
          if not bestDist or d<bestDist then best,bestDist=plot,d end
        end
      end
    end
    local revived=best and UnitManager.InitUnit(p:GetID(),"UNIT_WINGS_EXCISION_STAFF",best:GetX(),best:GetY()) or nil
    if revived then
      revived:SetMilitaryFormation(record.formation)
      revived:SetDamage(math.floor(revived:GetMaxDamage()/2))
    else
      table.insert(pending,record)
    end
  end
  p:SetProperty("WingsKNRevivalQueue",pending)
end
local function onCombat(a,aid,d,did,adistrict,ddistrict)
  local ap,dp=Players[a],Players[d]
  if not ap or not dp then return end
  local attacker=aid and aid>=0 and ap:GetUnits():FindID(aid) or nil
  local defender=did and did>=0 and dp:GetUnits():FindID(did) or nil
  local district=ddistrict and ddistrict>=0 and dp:GetDistricts():FindID(ddistrict) or nil
  local target=defender or district or attacker
  if not target then return end
  witnessed(target:GetX(),target:GetY(),1)
  local function casualty(unit)
    if unit and (unit:IsDead() or unit:IsDelayedDeath()) then
      witnessed(unit:GetX(),unit:GetY(),2)
      reviveStaff(unit)
    end
  end
  casualty(attacker)
  casualty(defender)
end
GameEvents.OnCombatOccurred.Add(onCombat)
Events.RandomEventOccurred.Add(function(event,severity,x,y) witnessed(x,y,4) end)
GameEvents.OnPillage.Add(function(pid,uid,improvement,building,district,plotIndex)
  local plot=plotIndex and Map.GetPlotByIndex(plotIndex)
  if plot then witnessed(plot:GetX(),plot:GetY(),1) end
end)
Events.CityPopulationChanged.Add(function(pid,cid,pop)
  local city=Players[pid] and Players[pid]:GetCities():FindID(cid)
  if not city then return end
  pop=pop or city:GetPopulation()
  local old=city:GetProperty("WingsKNPopulation")
  if old and old>pop then witnessed(city:GetX(),city:GetY(),(old-pop)*4) end
  city:SetProperty("WingsKNPopulation",pop)
end)
Events.CityProjectCompleted.Add(function(pid,cid,project,building,x,y,canceled)
  if canceled==true or canceled==1 or project~=GameInfo.Projects.PROJECT_WINGS_REFINE_SUFFERING.Index or not wing(pid,"K") then return end
  local p=Players[pid]
  local city=p:GetCities():FindID(cid)
  if city and activeBuilding(city,knHome) then consumeFor(p,"SUFFERING","SOLUTION",2) end
end)
Events.CityInitialized.Add(function(pid,cid)
  local p=Players[pid]
  local city=p and p:GetCities():FindID(cid)
  if not city then return end
  city:SetProperty("WingsKNPopulation",city:GetPopulation())
  if wing(pid,"K") and city:GetOriginalOwner()==pid then
    ensureCampus(city)
    settleSolution(p, city)
  end
end)
Events.UnitAddedToMap.Add(function(pid,uid)
  local p=Players[pid]
  local u=p and p:GetUnits():FindID(uid)
  if u then syncWartime(p,u) end
end)
local function turnStart(pid)
  local p=Players[pid]
  if not p or not p:IsAlive() or p:IsBarbarian() then return end
  checkStores(p)
  local turn=Game.GetCurrentGameTurn()
  if p:GetProperty("WingsKNStart")==turn then return end
  p:SetProperty("WingsKNStart",turn)
  local spare=updateCities(p)
  if p:IsMajor() and p:GetCities():GetCapitalCity() then
    local income=2*math.min(3,spare)+math.min(3,math.max(0,balance(p,"TRAINING")))
    if income>0 then p:GetTreasury():ChangeGoldBalance(income) end
  end
  local k,n=wing(pid,"K"),wing(pid,"N")
  local ai=p:IsMajor() and not p:IsHuman()
  if not k and not n then
    if ai then militaryProducts(p,false) end
    return
  end
  for _,city in ipairs(sortedCities(p)) do
    if k and city:GetOriginalOwner()==pid then ensureCampus(city) end
    if k then settleSolution(p, city) end
    if n and activeBuilding(city,knWonder) then
      change(p,"BATTER",1+(city:GetProperty("WingsKNLevel") or 0))
    end
    if n and ai and city:GetPopulation()>=5 and (turn+city:GetID())%7==0 then contribute(p,city) end
  end
  if k then settleRevivals(p) end
  if n and ai and balance(p,"BATTER")>=6 then
    local capital=p:GetCities():GetCapitalCity()
    if capital then
      if spare<math.max(1,p:GetCities():GetCount()) then
        WingsActionKN(pid,"kn.entertainment",{cityID=capital:GetID()})
      elseif balance(p,"TRAINING")<capacity(p,"TRAINING") then
        WingsActionKN(pid,"kn.training",{})
      end
    end
  end
  if n then for _,unit in p:GetUnits():Members() do syncWartime(p,unit) end end
  if ai then militaryProducts(p,k) end
end
GameEvents.PlayerTurnStartComplete.Add(turnStart)
GameEvents.OnPlayerTurnEnded.Add(function(pid)
  local p=Players[pid]
  if not p or not p:IsAlive() then return end
  local turn=Game.GetCurrentGameTurn()
  if p:GetProperty("WingsKNEnd")==turn then return end
  p:SetProperty("WingsKNEnd",turn)
  local productRate=(p:IsMajor() and not wing(pid,"K")) and math.min(100,math.max(0,balance(p,"HEALING_PRODUCT"))*10) or 0
  local recipients,restored=0,0
  for _,unit in p:GetUnits():Members() do
    local plot=Map.GetPlot(unit:GetX(),unit:GetY())
    local host=plot and plot:GetOwner() or -1
    local rate=host>=0 and wing(host,"K") and 35 or (host==pid and productRate or 0)
    if rate>0 and unit:GetDamage()>0 then
      local before=unit:GetDamage()
      unit:ChangeDamage(-math.min(before,math.floor(unit:GetMaxDamage()*rate/100+0.5)))
      if host==pid and before>unit:GetDamage() then
        recipients=recipients+1
        restored=restored+before-unit:GetDamage()
      end
    end
  end
  if productRate>0 or (p:IsHuman() and wing(pid,"K")) or p:GetProperty("WingsKNHealingReceipt") then
    p:SetProperty("WingsKNHealingReceipt",{turn=turn,units=recipients,hp=restored})
  end
end)
