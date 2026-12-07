-- Gameplay state lives in synchronized save properties. Unit IDs change on a lease transfer,
-- so the immutable record number belongs to the original player.
local HATCH, STATION = "BUILDING_WINGS_HATCHERY", "BUILDING_WINGS_WARP_STATION"
local MAT, KIT = "PROJECT_WINGS_CLONE_MATERIAL", "PROJECT_WINGS_STATION"
local function turn() return Game.GetCurrentGameTurn() end
local function wing(p,w) return PlayerConfigurations[p] and PlayerConfigurations[p]:GetCivilizationTypeName()=="CIVILIZATION_WINGS_"..w end
local function city(p,id) return Players[p] and Players[p]:GetCities():FindID(id) end
local function unit(p,id) return Players[p] and Players[p]:GetUnits():FindID(id) end
local function info(u) return GameInfo.Units[u:GetType()] end
local function rabbit(u) return info(u).UnitType:find("^UNIT_WINGS_RABBIT")~=nil end
local function ripper(u) return info(u).UnitType:find("^UNIT_WINGS_SPACE_RIPPER")~=nil end
local function present(c,b) return c and c:GetBuildings():HasBuilding(GameInfo.Buildings[b].Index) end
local function friendly(a,b)
 return a==b or (Players[a] and Players[b] and Players[a]:IsAlive() and Players[b]:IsAlive() and
  Players[a]:GetDiplomacy():HasMet(b) and not Players[a]:GetDiplomacy():IsAtWarWith(b))
end
local function allies(a,b)
 if a==b then return true end
 local kind=Players[a]:GetDiplomacy():GetAllianceType(b)
 return type(kind)=="number" and kind>=0
end
local function access(p,c)
 if not present(c,STATION) then return false end
 local w=c:GetProperty("WingsOperator")
 if w==nil or not friendly(w,c:GetOwner()) or not friendly(p,c:GetOwner()) then return false end
 return p==w or p==c:GetOwner() or allies(p,w)
end
local function ability(u,name,on)
 local a=u:GetAbility()
 if not a then return end
 local id="ABILITY_WINGS_"..name
 local old=a:GetAbilityCount(id)
 local desired=on and 1 or 0
 if old>=0 and old~=desired then a:ChangeAbilityCount(id,desired-old) end
end
local function hasPromotion(u,name)
 return u:GetExperience():HasPromotion(GameInfo.UnitPromotions["PROMOTION_WINGS_"..name].Index)
end
local armorSteps={"UNIT_SWORDSMAN","UNIT_MAN_AT_ARMS","UNIT_MUSKETMAN","UNIT_LINE_INFANTRY","UNIT_INFANTRY","UNIT_MECHANIZED_INFANTRY"}
local function fitRabbitArmor(u)
 local owner=u:GetProperty("WingsRecordOwner") or u:GetOwner()
 local techs=Players[owner]:GetTechs()
 local tier=0
 for i,kind in ipairs(armorSteps) do
  local tech=GameInfo.Technologies[GameInfo.Units[kind].PrereqTech]
  if techs:HasTech(tech.Index) then tier=i end
 end
 local old=u:GetProperty("WingsRabbitArmorTier") or 0
 for i,kind in ipairs(armorSteps) do ability(u,"ARMOR_"..kind,i==tier) end
 if old~=tier then
  local maximum=u:GetProperty("MaxHitPoints") or u:GetMaxDamage()
  u:SetProperty("MaxHitPoints",maximum+10*(tier-old))
  u:SetProperty("WingsRabbitArmorTier",tier)
 end
end
function WingsRefreshTrainingStrength(u)
 local trained=u:GetProperty("WingsTrained")
 if not trained and not ripper(u) then return end
 local data=info(u)
 local strength=trained and math.floor(math.max(u:GetCombat(),data.RangedCombat,data.Bombard,data.ReligiousStrength)*0.1+0.5) or 0
 if ripper(u) then strength=strength+math.max(0,Players[u:GetOwner()]:GetEra()-GameInfo.Eras.ERA_MODERN.Index)*3 end
 ability(u,"HATCHERY_TRAINING",trained)
 for _,n in ipairs({1,2,4,8,16}) do ability(u,"POWER_"..n,math.floor(strength/n)%2==1) end
end
local function refresh(u)
 local r=rabbit(u)
 if r then
  fitRabbitArmor(u)
  if u:GetMilitaryFormation()==MilitaryFormationTypes.ARMY_FORMATION then
   u:SetMilitaryFormation(MilitaryFormationTypes.CORPS_FORMATION)
  end
  ability(u,"CORPS",u:GetMilitaryFormation()==MilitaryFormationTypes.CORPS_FORMATION)
  ability(u,"OUTSKIRTS",hasPromotion(u,"OUTSKIRTS") and (u:GetProperty("WingsOutskirtsUntil") or -999)>=turn())
 end
 WingsRefreshTrainingStrength(u)
end
local function grantTraining(u)
 if u:GetProperty("WingsTrained") then return end
 u:SetProperty("WingsTrained",true)
 refresh(u)
 local e=u:GetExperience()
 if e and info(u).PromotionClass and e:GetExperienceForNextLevel()>0 then
  if e:CanPromote() then e:ChangeStoredPromotions(1)
  else e:ChangeExperience(math.max(0,e:GetExperienceForNextLevel()-e:GetExperiencePoints())) end
 end
end
local function hasHatch(p)
 if not wing(p,"R") then return false end
 if Players[p]:GetProperty("WingsHatchBuilt") then return true end
 for _,c in Players[p]:GetCities():Members() do
  if present(c,HATCH) then Players[p]:SetProperty("WingsHatchBuilt",true); return true end
 end
 return false
end
local function snapshot(u)
 local e=u:GetExperience()
 local s={kind=info(u).UnitType,formation=u:GetMilitaryFormation(),damage=u:GetDamage(),moves=u:GetMovesRemaining(),
  trained=u:GetProperty("WingsTrained"),untilTurn=u:GetProperty("WingsOutskirtsUntil"),xp=0,promos={}}
 if rabbit(u) then
  s.baseHP=(u:GetProperty("MaxHitPoints") or u:GetMaxDamage())-10*(u:GetProperty("WingsRabbitArmorTier") or 0)
 end
 if e then
  s.xp=e:GetExperiencePoints()
  s.name=e:GetVeteranName()
  for promo in GameInfo.UnitPromotions() do
   if e:HasPromotion(promo.Index) then table.insert(s.promos,promo.UnitPromotionType) end
  end
 end
 return s
end
local function restore(u,s,fresh,original)
 if rabbit(u) then
  u:SetProperty("WingsRecordOwner",original)
  WingsFitEraEquipment(u)
  if s.baseHP then
   u:SetProperty("WingsRabbitArmorTier",0)
   u:SetProperty("MaxHitPoints",s.baseHP)
  end
  fitRabbitArmor(u)
 end
 u:SetProperty("WingsTrained",s.trained)
 u:SetProperty("WingsOutskirtsUntil",s.untilTurn)
 if s.formation and u:GetMilitaryFormation()~=s.formation then u:SetMilitaryFormation(s.formation) end
 local e=u:GetExperience()
 if e then
  for _,k in ipairs(s.promos or {}) do
   local row=GameInfo.UnitPromotions[k]
   if row and not e:HasPromotion(row.Index) then e:SetPromotion(row.Index) end
  end
  e:ChangeExperience(s.xp-e:GetExperiencePoints())
  if s.name and s.name~="" then e:SetVeteranName(s.name) end
 end
 if not fresh then u:SetDamage(s.damage); UnitManager.ChangeMovesRemaining(u,math.min(s.moves,u:GetMovesRemaining())-u:GetMovesRemaining()) end
 refresh(u)
end
local function records(p) return Players[p]:GetProperty("WingsRoster") or {} end
local function saveRecords(p,t) Players[p]:SetProperty("WingsRoster",t) end
local function identify(u,p,k)
 u:SetProperty("WingsRecordOwner",p)
 u:SetProperty("WingsRecordID",k)
 Game:SetProperty("WingsRecord_"..u:GetOwner().."_"..u:GetID(),{p=p,k=k})
end
local function register(p,u)
 local k=u:GetProperty("WingsRecordID")
 if k then return k end
 k=(Players[p]:GetProperty("WingsNextRecord") or 0)+1
 Players[p]:SetProperty("WingsNextRecord",k)
 local t=records(p)
 t[tostring(k)]={k=k,holder=p,id=u:GetID(),state="active",data=snapshot(u)}
 identify(u,p,k); saveRecords(p,t)
 return k
end
local function updateRecord(u)
 if not u then return end
 local p,k=u:GetProperty("WingsRecordOwner"),u:GetProperty("WingsRecordID")
 if p==nil or not k then return end
 local t=records(p)
 local r=t[tostring(k)]
 if r and r.state=="active" then r.data=snapshot(u); saveRecords(p,t) end
end
local function departed(p,id)
 local key="WingsRecord_"..p.."_"..id
 local ref=Game:GetProperty(key)
 if not ref then return end
 Game:SetProperty(key,nil)
 local t=records(ref.p)
 local r=t[tostring(ref.k)]
 if r and r.holder==p and r.id==id and r.state=="active" then
  r.state="fallen"; r.expires=nil
  saveRecords(ref.p,t)
 end
end
local function legalSpot(pid,data,plot)
 if not plot then return false end
 if data.Domain~="DOMAIN_AIR" then
  if plot:IsImpassable() or (data.Domain=="DOMAIN_SEA" and not plot:IsWater() and not plot:IsCity()) or
   (data.Domain=="DOMAIN_LAND" and plot:IsWater()) then return false end
 end
 for _,other in ipairs(Units.GetUnitsInPlot(plot) or {}) do
  if Players[pid]:GetDiplomacy():IsAtWarWith(other:GetOwner()) or (data.FormationClass==info(other).FormationClass and data.Domain~="DOMAIN_AIR") then return false end
 end
 return true
end
local function spawn(p,c,data)
 local row=GameInfo.Units[data.kind]
 local center=Map.GetPlot(c:GetX(),c:GetY())
 if legalSpot(p,row,center) then return UnitManager.InitUnit(p,data.kind,c:GetX(),c:GetY()) end
 -- InitUnit returns the new object. The adjacent-hex helper returns a number.
 for radius=1,2 do
  for dx=-radius,radius do
   for dy=-radius,radius do
    local tile=Map.GetPlotXYWithRangeCheck(c:GetX(),c:GetY(),dx,dy,radius)
    if tile and Map.GetPlotDistance(c:GetX(),c:GetY(),tile:GetX(),tile:GetY())==radius
     and (tile:GetOwner()==p or tile:GetOwner()<0) and legalSpot(p,row,tile) then
     local spawned=UnitManager.InitUnit(p,data.kind,tile:GetX(),tile:GetY())
     if spawned then return spawned end
    end
   end
  end
 end
end
local function transfer(original,k,holder,c,expires,returnCity)
 local t=records(original)
 local r=t[tostring(k)]
 if not r or r.state~="active" then return false end
 local old=unit(r.holder,r.id)
 if not old then return false end
 local s=snapshot(old)
 local replacement=spawn(holder,c,s)
 if not replacement then return false end
 -- Clear the old reverse reference before Destroy fires its removal event.
 Game:SetProperty("WingsRecord_"..r.holder.."_"..r.id,nil)
 old:SetProperty("WingsRecordID",nil)
 UnitManager.Kill(old)
 restore(replacement,s,false,original)
 r.holder=holder; r.id=replacement:GetID(); r.expires=expires; r.returnCity=returnCity; r.data=snapshot(replacement)
 identify(replacement,original,k)
 saveRecords(original,t)
 return true
end
local function startClone(p,c,k)
 local t=records(p)
 local r=t[tostring(k)]
 if not r or r.state~="fallen" or not present(c,HATCH) or c:GetProperty("WingsCloneJob") then return end
 local row=GameInfo.Units[r.data.kind]
 local cost=ExposedMembers.WingsRWCost and ExposedMembers.WingsRWCost(p,c:GetID(),row.UnitType,r.data.formation) or row.Cost
 local fee=math.ceil(cost*1.5)
 local stock=Players[p]:GetProperty("WingsMaterial") or 0
 if stock<fee then return end
 local output=math.max(1,c:GetYield(GameInfo.Yields.YIELD_PRODUCTION.Index))
 r.state="cloning"; r.city=c:GetID(); r.ready=turn()+math.max(1,math.ceil(cost/output/2)); r.fee=fee
 c:SetProperty("WingsCloneJob",k); Players[p]:SetProperty("WingsMaterial",stock-fee); saveRecords(p,t)
end
local function stationList() return Game:GetProperty("WingsStationOrders") or {} end
local function install(w,c)
 if not c or not friendly(w,c:GetOwner()) or present(c,STATION) then return false end
 local kit=Players[w]:GetProperty("WingsKits") or 0
 if kit<1 then return false end
 c:GetBuildQueue():CreateBuilding(GameInfo.Buildings[STATION].Index)
 if not present(c,STATION) then return false end
 c:SetProperty("WingsOperator",w); Players[w]:SetProperty("WingsKits",kit-1)
 return true
end
local function fulfill(w)
 local t=stationList()
 for _,v in ipairs(t) do
  if v.w==w and v.state=="approved" then
   local c=city(v.host,v.city)
   if not c or not friendly(w,v.host) or present(c,STATION) then v.state="closed"
   elseif install(w,c) then v.state="closed" end
  end
 end
 local remaining={}
 for _,v in ipairs(t) do if v.state~="closed" then table.insert(remaining,v) end end
 Game:SetProperty("WingsStationOrders",remaining)
end
local function proposals() return Game:GetProperty("WingsOffers") or {} end
local function propose(p,o)
 local t=proposals()
 for _,v in ipairs(t) do
  if v.sender==p and v.receiver==o.receiver and v.kind==o.kind and v.city==o.city and v.k==o.k then return end
 end
 local n=(Game:GetProperty("WingsOfferSerial") or 0)+1
 o.sender=p;o.serial=n;o.deadline=turn()+5
 table.insert(t,o);Game:SetProperty("WingsOfferSerial",n);Game:SetProperty("WingsOffers",t)
end
local function stationRequest(p,w,host,id)
 local c=city(host,id)
 if not c or not wing(w,"W") or (p~=w and p~=host) or not friendly(w,host) or present(c,STATION) then return end
 if w~=host and not PlayersVisibility[p]:IsRevealed(c:GetX(),c:GetY()) then return end
 for _,v in ipairs(stationList()) do if v.host==host and v.city==id then return end end
 if w==host then
  if p~=w then return end
  local t=stationList(); table.insert(t,{w=w,host=host,city=id,state="approved"});Game:SetProperty("WingsStationOrders",t);fulfill(w)
 else propose(p,{kind="station",receiver=p==host and w or host,w=w,host=host,city=id}) end
end
local function price(o,r)
 local base=GameInfo.Units[r.data.kind].Cost
 local duration=o.term/10
 if o.resource=="GOLD" then return math.ceil(base*duration/4) end
 return math.max(3,math.ceil(base*duration/36))
end
local function validResource(k)
 if k=="GOLD" then return true end
 local res=GameInfo.Resources[k]
 return res and res.ResourceClassType=="RESOURCECLASS_STRATEGIC"
end
local function balance(p,k)
 if k=="GOLD" then return Players[p]:GetTreasury():GetGoldBalance() end
 return Players[p]:GetResources():GetResourceAmount(GameInfo.Resources[k].Index)
end
local function pay(p,k,n)
 if k=="GOLD" then Players[p]:GetTreasury():ChangeGoldBalance(n)
 else Players[p]:GetResources():ChangeResourceAmount(GameInfo.Resources[k].Index,n) end
end
local function leaseCandidate(p,k)
 if type(k)~="number" then return nil end
 if k>=0 then return records(p)[tostring(k)] end
 local u=unit(p,-k-1)
 if not u or u:GetProperty("WingsRecordID") or not info(u).CanTrain or info(u).Cost<=0 then return nil end
 return {holder=p,id=u:GetID(),state="active",data={kind=info(u).UnitType}}
end
local function leaseRequest(p,a)
 local rOwner,recipient,k,term,resource=a.owner,a.recipient,a.k,a.term,a.resource
 if not wing(rOwner,"R") or not Players[recipient] or rOwner==recipient or not friendly(rOwner,recipient) or
 (p~=rOwner and p~=recipient) or not (term==10 or term==20 or term==30) or not validResource(resource) then return end
 local r=leaseCandidate(rOwner,k)
 if not r or r.state~="active" or r.holder~=rOwner or not unit(rOwner,r.id) then return end
 local dest=p==recipient and city(recipient,a.city or -1) or nil
 local home=p==rOwner and a.returnCity and city(rOwner,a.returnCity) or nil
 if p==rOwner and a.returnCity~=nil and not home then return end
 if p==recipient and not dest then return end
 local o={kind="lease",owner=rOwner,recipient=recipient,k=k,term=term,resource=resource,
   city=dest and dest:GetID() or nil, returnCity=home and home:GetID() or nil, receiver=p==rOwner and recipient or rOwner}
 o.kindName=r.data.kind;o.cost=price(o,r)
 if not WingsCanStoreDelivery(Players[rOwner],resource,o.cost) then return end
 propose(p,o)
end
local function canMerge(p,a,b)
 if not a or not b or a:GetID()==b:GetID() or not rabbit(a) or not rabbit(b) then return false end
 if not Players[p]:GetCulture():HasCivic(GameInfo.Civics.CIVIC_NATIONALISM.Index) then return false end
 for _,u in ipairs({a,b}) do
  local owner=u:GetProperty("WingsRecordOwner")
  if (owner~=nil and owner~=p) or u:GetMilitaryFormation()==MilitaryFormationTypes.CORPS_FORMATION
   or u:GetMilitaryFormation()==MilitaryFormationTypes.ARMY_FORMATION then return false end
 end
 return Map.GetPlotDistance(a:GetX(),a:GetY(),b:GetX(),b:GetY())<=1
end
local function merge(p,a,b)
 if not canMerge(p,a,b) then return false end
 local ae,be=a:GetExperience(),b:GetExperience()
 for promo in GameInfo.UnitPromotions() do
  if be:HasPromotion(promo.Index) and not ae:HasPromotion(promo.Index) then ae:SetPromotion(promo.Index) end
 end
 ae:ChangeExperience(math.max(0,be:GetExperiencePoints()-ae:GetExperiencePoints()))
 if b:GetProperty("WingsTrained") then a:SetProperty("WingsTrained",true) end
 local key=b:GetProperty("WingsRecordID")
 if key then
  local t=records(p)
  t[tostring(key)]=nil;saveRecords(p,t)
  Game:SetProperty("WingsRecord_"..p.."_"..b:GetID(),nil)
 end
 UnitManager.Kill(b);a:SetMilitaryFormation(MilitaryFormationTypes.CORPS_FORMATION)
 refresh(a);updateRecord(a)
 return true
end
local function resolve(p,serial,accept,destination,returnCity)
 local t=proposals()
 for i,o in ipairs(t) do
  if o.serial==serial and o.receiver==p then
   if accept and o.deadline>=turn() and friendly(p,o.sender) then
    if o.kind=="lease" then
     local r=leaseCandidate(o.owner,o.k)
     local c=city(o.recipient,o.city or destination or -1)
     local returnID=o.returnCity or (p==o.owner and returnCity or nil)
     if returnID~=nil and not city(o.owner,returnID) then return end
     if not r or r.holder~=o.owner or not c or balance(o.recipient,o.resource)<o.cost then return end
     if not WingsCanStoreDelivery(Players[o.owner],o.resource,o.cost) then return end
     local k=o.k
     if k<0 then k=register(o.owner,unit(o.owner,r.id)) end
     if not transfer(o.owner,k,o.recipient,c,turn()+o.term,returnID) then return end
     pay(o.recipient,o.resource,-o.cost); pay(o.owner,o.resource,o.cost)
    else
     local c=city(o.host,o.city)
     if c and not present(c,STATION) then
      local orders=stationList();table.insert(orders,{w=o.w,host=o.host,city=o.city,state="approved"})
      Game:SetProperty("WingsStationOrders",orders);fulfill(o.w)
     end
    end
   end
   table.remove(t,i);Game:SetProperty("WingsOffers",t); return
  end
 end
end
local function stationUses(c)
 if c:GetProperty("WingsDepartTurn")~=turn() then return 0 end
 return c:GetProperty("WingsDepartCount") or 0
end
local function hostileTarget(p,plot)
 for _,u in ipairs(Units.GetUnitsInPlot(plot) or {}) do
  if Players[p]:GetDiplomacy():IsAtWarWith(u:GetOwner()) then return u,false end
 end
 local d=CityManager.GetDistrictAt and CityManager.GetDistrictAt(plot:GetX(),plot:GetY())
 if d and d:GetMaxDamage(DefenseTypes.DISTRICT_GARRISON)>0 and Players[p]:GetDiplomacy():IsAtWarWith(d:GetOwner()) then return d,true end
 local c=CityManager.GetCityAt(plot:GetX(),plot:GetY())
 if c and Players[p]:GetDiplomacy():IsAtWarWith(c:GetOwner()) then return c:GetDistricts():GetDistrict(GameInfo.Districts.DISTRICT_CITY_CENTER.Index),true end
 return nil,false
end
local function strike(attacker,target,isDistrict)
 -- Use native combat preview damage when this context exposes the combat evaluator.
 local result
 if CombatManager and CombatManager.SimulateAttackVersus then
  local ok,value=pcall(CombatManager.SimulateAttackVersus,attacker:GetComponentID(),target:GetComponentID(),CombatTypes.AIR)
  if ok then result=value end
 end
 local defender=result and result[CombatResultParameters.DEFENDER]
 local attack=result and result[CombatResultParameters.ATTACKER]
 local damage=defender and defender[CombatResultParameters.DAMAGE_TO]
 if not damage or damage<=0 then
  local defense=isDistrict and 65 or target:GetCombat()
  local strength=attacker:GetRangedCombat()+3*math.max(0,Players[attacker:GetOwner()]:GetEra()-GameInfo.Eras.ERA_MODERN.Index)
  damage=math.max(1,math.floor(30*math.exp(math.min(65,strength-defense)/25)+0.5))
 end
 if isDistrict then
  local wall=DefenseTypes.DISTRICT_OUTER
  local garrison=DefenseTypes.DISTRICT_GARRISON
  local absorbed=math.min(math.max(0,target:GetMaxDamage(wall)-target:GetDamage(wall)),damage)
  if absorbed>0 then target:SetDamage(wall,target:GetDamage(wall)+absorbed) end
  target:SetDamage(garrison,math.min(target:GetMaxDamage(garrison)-1,target:GetDamage(garrison)+damage-absorbed))
 else
  updateRecord(target)
  target:ChangeDamage(damage)
 end
 local retaliation=attack and attack[CombatResultParameters.DAMAGE_TO] or 0
 attacker:GetExperience():ChangeExperience(3)
 if retaliation>0 then attacker:ChangeDamage(retaliation) end
end
local function jump(p,u,plot,returnTrip)
 if not u or not plot then return end
 if returnTrip then
  if not ripper(u) or u:GetProperty("WingsOrigin")~=plot:GetIndex() then return end
  local home=CityManager.GetCityAt(plot:GetX(),plot:GetY())
  if not access(p,home) then return end
  for _,other in ipairs(Units.GetUnitsInPlot(plot) or {}) do if other:GetID()~=u:GetID() or other:GetOwner()~=p then return end end
  local departure=CityManager.GetCityAt(u:GetX(),u:GetY())
  local safe=access(p,departure) and departure:GetProperty("WingsOperator")==home:GetProperty("WingsOperator") and allies(departure:GetOwner(),home:GetOwner())
  if not safe and TerrainBuilder.GetRandomNumber(100,"WARP return transit")<5 then
   updateRecord(u);UnitManager.Kill(u);return
  end
  UnitManager.PlaceUnit(u,plot:GetX(),plot:GetY())
  if u:GetX()==plot:GetX() and u:GetY()==plot:GetY() then u:SetProperty("WingsOrigin",nil) end
  return
 end
 local from=CityManager.GetCityAt(u:GetX(),u:GetY())
 if not access(p,from) or stationUses(from)>=3 or u:GetMovesRemaining()<1 or plot:GetIndex()==Map.GetPlot(u:GetX(),u:GetY()):GetIndex() then return end
 local dest=CityManager.GetCityAt(plot:GetX(),plot:GetY())
 local network=access(p,dest) and from:GetProperty("WingsOperator")==dest:GetProperty("WingsOperator")
 if network and (not allies(from:GetOwner(),dest:GetOwner()) or not allies(p,dest:GetOwner())) then return end
 local safe=network
 if not safe and not PlayersVisibility[p]:IsVisible(plot:GetX(),plot:GetY()) then return end
 local target,district=hostileTarget(p,plot)
 local landing=plot
 if target then
  if not ripper(u) or safe then return end
  landing=nil
  for direction=0,5 do
   local adj=Map.GetAdjacentPlot(plot:GetX(),plot:GetY(),direction)
   if adj and PlayersVisibility[p]:IsVisible(adj:GetX(),adj:GetY()) and legalSpot(p,info(u),adj) then landing=adj;break end
  end
  if not landing then return end
 elseif not legalSpot(p,info(u),landing) then return end
 local origin=Map.GetPlot(u:GetX(),u:GetY()):GetIndex()
 local count=stationUses(from)
 from:SetProperty("WingsDepartTurn",turn());from:SetProperty("WingsDepartCount",count+1)
 if not safe and TerrainBuilder.GetRandomNumber(100,"WARP transit")<(ripper(u) and 5 or 15) then
  updateRecord(u);UnitManager.Kill(u);return
 end
 local before=u:GetMovesRemaining()
 UnitManager.PlaceUnit(u,landing:GetX(),landing:GetY())
 if u:GetX()~=landing:GetX() or u:GetY()~=landing:GetY() then from:SetProperty("WingsDepartCount",count);return end
 from:SetProperty("WingsNestDepartureOwner",from:GetOwner())
 if ripper(u) and not safe then u:SetProperty("WingsOrigin",origin) end
 UnitManager.ChangeMovesRemaining(u,(target and 0 or math.max(0,before-1))-u:GetMovesRemaining())
 if target then strike(u,target,district) end
end
local function terminateEnemyStations(a,b)
 for _,pair in ipairs({{a,b},{b,a}}) do
  local host,operator=pair[1],pair[2]
  if Players[host] then
   for _,c in Players[host]:GetCities():Members() do
    if c:GetProperty("WingsOperator")==operator then
     c:GetBuildings():RemoveBuilding(GameInfo.Buildings[STATION].Index)
     c:SetProperty("WingsOperator",nil)
    end
   end
  end
 end
end
local function onCombat(a,au,b,bu)
 local attacker=Players[a] and unit(a,au)
 local defender=Players[b] and unit(b,bu)
 if attacker then updateRecord(attacker) end
 if defender then
  if rabbit(defender) and hasPromotion(defender,"OUTSKIRTS") then defender:SetProperty("WingsOutskirtsUntil",turn()+2);refresh(defender) end
  updateRecord(defender)
 end
end
local function damageChanged(p,id,newDamage,oldDamage)
 local u=unit(p,id)
 if not u or not rabbit(u) or not hasPromotion(u,"RUTHLESS") or not oldDamage or not newDamage or newDamage<=oldDamage then return end
 local reduction=(5+TerrainBuilder.GetRandomNumber(6,"Rabbit damage absorption"))/100
 local heal=math.floor((newDamage-oldDamage)*reduction+0.5)
 if heal>0 and not u:IsDead() then u:ChangeDamage(-heal) end
end
local function completed(p,id,project,building,x,y,canceled)
 if canceled==true or canceled==1 then return end
 local c=city(p,id)
 local def=GameInfo.Projects[project]
 if not c or not def then return end
 if def.ProjectType==KIT and wing(p,"W") then
  Players[p]:SetProperty("WingsKits",(Players[p]:GetProperty("WingsKits") or 0)+1);fulfill(p)
 elseif def.ProjectType==MAT and wing(p,"R") and present(c,HATCH) then
  local amount=ExposedMembers.WingsRWCost and ExposedMembers.WingsRWCost(p,id,def.ProjectType) or def.Cost
  Players[p]:SetProperty("WingsMaterial",(Players[p]:GetProperty("WingsMaterial") or 0)+amount)
 end
end
local function syncRecords(p)
 local keys={}
 for _,r in pairs(records(p)) do table.insert(keys,r.k) end
 table.sort(keys)
 for _,k in ipairs(keys) do
  local t=records(p)
  local r=t[tostring(k)]
  if r.state=="active" then
   local u=unit(r.holder,r.id)
   if u then
    updateRecord(u)
    if r.expires and turn()>=r.expires then
     local c=(r.returnCity and city(p,r.returnCity)) or Players[p]:GetCities():GetCapitalCity()
     if c then transfer(p,k,p,c,nil) end
    end
   else r.state="fallen";r.expires=nil;saveRecords(p,t) end
  elseif r.state=="cloning" then
   local c=city(p,r.city)
   if not present(c,HATCH) or c:GetProperty("WingsCloneJob")~=k then
    r.state="fallen";Players[p]:SetProperty("WingsMaterial",(Players[p]:GetProperty("WingsMaterial") or 0)+r.fee)
    saveRecords(p,t)
   elseif turn()>=r.ready then
    local u=spawn(p,c,r.data)
    if u then
     restore(u,r.data,true,p);identify(u,p,k);r.state="active";r.holder=p;r.id=u:GetID();r.expires=nil
     saveRecords(p,t);c:SetProperty("WingsCloneJob",nil)
    end
   end
  end
 end
end
local function routeBonus(c,yields)
 for _,item in ipairs(yields or {}) do
  local value=item.Amount*0.15
  if value>0 then
   local row=GameInfo.Yields[item.YieldIndex]
   local key="WingsRouteCarry"..item.YieldIndex
   local total=(c:GetProperty(key) or 0)+value
   local amount=math.floor(total+0.000001)
   c:SetProperty(key,total-amount)
   if amount>0 then
    if row.YieldType=="YIELD_PRODUCTION" then c:GetBuildQueue():AddProgress(amount)
    elseif row.YieldType=="YIELD_FOOD" then
     -- The growth API exposes food storage read-only. Credit a full citizen once the
     -- saved route food can pay the city's next growth threshold; retain the remainder.
     local pool=(c:GetProperty("WingsRouteFood") or 0)+amount
     local threshold=ExposedMembers.WingsGrowthThreshold and ExposedMembers.WingsGrowthThreshold(c:GetOwner(),c:GetID()) or 0
     if threshold>0 and pool>=threshold then c:ChangePopulation(1);pool=pool-threshold end
     c:SetProperty("WingsRouteFood",pool)
    else Players[c:GetOwner()]:GrantYield(item.YieldIndex,amount) end
   end
  end
 end
end
local function routes(c)
 if not present(c,STATION) then return end
 local p=c:GetOwner()
 if not ExposedMembers.WingsRoutes then return end
 for _,r in ipairs(ExposedMembers.WingsRoutes(p,c:GetID())) do
  local d=city(r.DestinationCityPlayer,r.DestinationCityID)
  local trader=unit(p,r.TraderUnitID)
  if trader and present(d,STATION) and c:GetProperty("WingsOperator")==d:GetProperty("WingsOperator") then
   routeBonus(c,r.OriginYields);routeBonus(d,r.DestinationYields)
   local tag=tostring(c:GetID()).."/"..d:GetOwner().."/"..d:GetID()
   if trader:GetProperty("WingsRouteTag")~=tag then
    local distance=r.Distance or Map.GetPlotDistance(c:GetX(),c:GetY(),d:GetX(),d:GetY())
    local era=GameInfo.Eras[Players[p]:GetEra()]
    local entry=GameInfo.Eras_XP2[era.EraType]
    local speed=GameInfo.GameSpeeds[GameConfiguration.GetGameSpeedType()]
    local minTurns=((tonumber(GameInfo.GlobalParameters.TRADE_ROUTE_TURN_DURATION_BASE.Value) or 20)+(entry and entry.TradeRouteMinimumEndTurnChange or 0))*(speed and speed.CostMultiplier or 100)/100
    local roundTrip=2*math.max(distance,1)
    local duration=math.max(roundTrip,roundTrip*math.ceil(minTurns/roundTrip))
    trader:SetProperty("WingsRouteTag",tag)
    trader:SetProperty("WingsRouteEnd",turn()+math.max(1,math.ceil(duration/4))-1)
   end
   if turn()>=trader:GetProperty("WingsRouteEnd") then
    -- Native route duration is read-only. Releasing the trader ends this route and
    -- leaves it at its origin, available for a new order on the shortened schedule.
    local kind=info(trader).UnitType
    local replacement=UnitManager.InitUnit(p,kind,c:GetX(),c:GetY())
    if replacement then UnitManager.Kill(trader) end
   end
  elseif trader then trader:SetProperty("WingsRouteTag",nil) end
 end
end
local function aiResponses(p)
 local capital=Players[p]:GetCities():GetCapitalCity()
 if not capital then return end
 local offers=proposals()
 for _,o in ipairs(offers) do
  if o.receiver==p then
   local yes=friendly(p,o.sender)
   if o.kind=="lease" then
    if p==o.recipient then
     yes=yes and balance(p,o.resource)>=2*o.cost and Players[p]:GetUnits():GetCount()<4*Players[p]:GetCities():GetCount()+4
    else yes=yes and Players[p]:GetUnits():GetCount()>=3 end
   elseif p==o.w then
    yes=yes and ((Players[p]:GetProperty("WingsKits") or 0)>0 or Players[p]:GetDiplomacy():GetAllianceType(o.sender)~=-1)
   end
   resolve(p,o.serial,yes,capital:GetID())
  end
 end
end
local function round(p)
 local player=Players[p]
 if not player or not player:IsAlive() or player:GetProperty("WingsRWTurn")==turn() then return end
 player:SetProperty("WingsRWTurn",turn())
 local r,w=wing(p,"R"),wing(p,"W")
 local ai=not player:IsHuman()
 if r then syncRecords(p) end
 if w then fulfill(p) end
 if ai then aiResponses(p) end
 for _,c in player:GetCities():Members() do
  if present(c,STATION) then
   local operator=c:GetProperty("WingsOperator")
   if operator~=nil and not friendly(operator,p) then c:GetBuildings():RemoveBuilding(GameInfo.Buildings[STATION].Index);c:SetProperty("WingsOperator",nil)
   else routes(c) end
  elseif w and ai and (player:GetProperty("WingsKits") or 0)>0 then stationRequest(p,p,p,c:GetID()) end
  if r and ai and present(c,HATCH) then
   local roster=records(p);local choice
   for _,v in pairs(roster) do if v.state=="fallen" and (not choice or v.k<choice) then choice=v.k end end
   if choice then startClone(p,c,choice) end
  end
 end
 for _,u in player:GetUnits():Members() do
  if rabbit(u) or ripper(u) or u:GetProperty("WingsTrained") then refresh(u) end
  if r and ai and info(u).CanTrain and hasHatch(p) and (info(u).Combat>0 or info(u).RangedCombat>0) and not u:GetProperty("WingsRecordID") then register(p,u) end
 end
 if r and ai and player:GetCulture():HasCivic(GameInfo.Civics.CIVIC_NATIONALISM.Index) then
  local pair
  for _,a in player:GetUnits():Members() do
   if rabbit(a) then
    for _,b in player:GetUnits():Members() do if canMerge(p,a,b) then pair={a,b};break end end
   end
   if pair then break end
  end
  if pair then merge(p,pair[1],pair[2]) end
 end
 local valid={}
 for _,o in ipairs(proposals()) do if o.deadline>=turn() and friendly(o.sender,o.receiver) then table.insert(valid,o) end end
 Game:SetProperty("WingsOffers",valid)
end
function WingsActionRW(p,key,a)
 if type(a)~="table" or not Players[p] then return end
 if key=="rwRecord" then
  local u=unit(p,a.id);local c=city(p,a.city)
  if u and present(c,HATCH) and wing(p,"R") and u:GetOwner()==p and not u:GetProperty("WingsRecordID") and info(u).CanTrain and info(u).Cost>0 then register(p,u) end
 elseif key=="rwClone" and wing(p,"R") then startClone(p,city(p,a.city),a.k)
 elseif key=="rwStation" then stationRequest(p,a.w,a.host,a.city)
 elseif key=="rwMerge" then merge(p,unit(p,a.id),unit(p,a.other))
 elseif key=="rwLease" then leaseRequest(p,a)
 elseif key=="rwAnswer" then resolve(p,a.serial,a.accept==1,a.city,a.returnCity)
 elseif key=="rwJump" or key=="rwReturn" then
  if type(a.plot)=="number" and a.plot>=0 and a.plot<Map.GetPlotCount() then jump(p,unit(p,a.id),Map.GetPlotByIndex(a.plot),key=="rwReturn") end
 end
end

-- Match the production completion to the actual spawned unit, including units created on
-- an adjacent hex when a city or Encampment is occupied. Both event orders occur.
local function production(p,id,order,index,canceled)
 if canceled==true or canceled==1 or not wing(p,"R") then return end
 local c=city(p,id)
 if not c then return end
 if order==1 and GameInfo.Buildings[index] and GameInfo.Buildings[index].BuildingType==HATCH then
  Players[p]:SetProperty("WingsHatchBuilt",true)
 elseif order==0 and hasHatch(p) and GameInfo.Units[index] then
  local wanted=GameInfo.Units[index].UnitType
  local best,range
  for _,u in Players[p]:GetUnits():Members() do
   if info(u).UnitType==wanted and u:GetProperty("WingsSpawnTurn")==turn() and not u:GetProperty("WingsTrained") then
    local distance=Map.GetPlotDistance(c:GetX(),c:GetY(),u:GetX(),u:GetY())
    if distance<=4 and (not range or distance<range or (distance==range and u:GetID()>best:GetID())) then best,range=u,distance end
   end
  end
  if best then grantTraining(best)
  else c:SetProperty("WingsExpectUnit",{turn=turn(),kind=wanted}) end
 end
end
local function added(p,id)
 if not wing(p,"R") and not wing(p,"W") then return end
 local u=unit(p,id)
 if not u then return end
 u:SetProperty("WingsSpawnTurn",turn())
 if wing(p,"R") then
  for _,c in Players[p]:GetCities():Members() do
   local a=c:GetProperty("WingsExpectUnit")
   if a and a.turn==turn() and a.kind==info(u).UnitType and Map.GetPlotDistance(u:GetX(),u:GetY(),c:GetX(),c:GetY())<=4 then
    c:SetProperty("WingsExpectUnit",nil);grantTraining(u);break
   end
  end
 end
 refresh(u)
end
local function unitChanged(p,id)
 local u=unit(p,id)
 if u then refresh(u);updateRecord(u) end
end
Events.CityProductionCompleted.Add(production)
Events.CityProjectCompleted.Add(completed)
Events.UnitAddedToMap.Add(added)
Events.UnitRemovedFromMap.Add(departed)
Events.UnitPromoted.Add(unitChanged)
Events.UnitUpgraded.Add(unitChanged)
local function refitFieldedRabbits(p)
 if not wing(p,"R") then return end
 for _,u in Players[p]:GetUnits():Members() do
  if rabbit(u) and (u:GetProperty("WingsRecordOwner") or p)==p then fitRabbitArmor(u) end
 end
 for _,r in pairs(records(p)) do
  if r.state=="active" and r.holder~=p then
   local u=unit(r.holder,r.id)
   if u and rabbit(u) then fitRabbitArmor(u) end
  end
 end
end
Events.ResearchCompleted.Add(refitFieldedRabbits)
Events.LoadGameViewStateDone.Add(function()
 for _,player in ipairs(PlayerManager.GetAliveMajors()) do refitFieldedRabbits(player:GetID()) end
end)
if Events.UnitExperienceChanged then Events.UnitExperienceChanged.Add(function(p,id) updateRecord(unit(p,id)) end) end
if Events.UnitMilitaryFormationChanged then Events.UnitMilitaryFormationChanged.Add(unitChanged) end
Events.UnitDamageChanged.Add(damageChanged)
GameEvents.OnCombatOccurred.Add(onCombat)
Events.DiplomacyDeclareWar.Add(terminateEnemyStations)
Events.PlayerTurnActivated.Add(round)
