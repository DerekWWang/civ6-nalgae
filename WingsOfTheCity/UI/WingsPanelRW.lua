-- The Wings console owns the window and sends synchronized gameplay operations.
-- Submenus keep selection local until the player confirms a specific contract or jump.
-- Route yield breakdowns and actual path lengths live on the UI-side TradeManager.
function ExposedMembers.WingsGrowthThreshold(pid,cid)
 local c=CityManager.GetCity(pid,cid)
 return c and c:GetGrowth():GetGrowthThreshold() or 0
end
function ExposedMembers.WingsRoutes(pid,cid)
 local c=CityManager.GetCity(pid,cid)
 if not c then return {} end
 local result={}
 for _,r in ipairs(c:GetTrade():GetOutgoingRoutes() or {}) do
  local path=Game.GetTradeManager():GetTradeRoutePath(pid,cid,r.DestinationCityPlayer,r.DestinationCityID)
  result[#result+1]={DestinationCityPlayer=r.DestinationCityPlayer,DestinationCityID=r.DestinationCityID,
   TraderUnitID=r.TraderUnitID,OriginYields=r.OriginYields,DestinationYields=r.DestinationYields,
   Distance=path and math.max(1,#path-1)}
 end
 return result
end
function ExposedMembers.WingsRWCost(pid,cid,kind,formation)
 local c=Players[pid] and Players[pid]:GetCities():FindID(cid)
 if not c then return nil end
 local b=c:GetBuildQueue()
 local row=GameInfo.Units[kind]
 if not row then
  local project=GameInfo.Projects[kind]
  return project and b:GetProjectCost(project.Index) or nil
 end
 local cost=b:GetUnitCost(row.Index)
 if formation==MilitaryFormationTypes.CORPS_FORMATION then cost=b:GetUnitCorpsCost(row.Index)
 elseif formation==MilitaryFormationTypes.ARMY_FORMATION then cost=b:GetUnitArmyCost(row.Index) end
 return cost>0 and cost or row.Cost
end
local sub,contextKey
local function open(nextPage) sub=nextPage;WingsRefreshPanel() end
local function nav(add,label,nextPage) add(label,function() open(nextPage) end) end
local function note(add,label) add(label) end
local function isWing(p,w) return PlayerConfigurations[p] and PlayerConfigurations[p]:GetCivilizationTypeName()=="CIVILIZATION_WINGS_"..w end
local function named(p) return Locale.Lookup(PlayerConfigurations[p]:GetCivilizationShortDescription()) end
local function cityName(c) return Locale.Lookup(c:GetName()) end
local function has(c,k) return c and c:GetBuildings():HasBuilding(GameInfo.Buildings[k].Index) end
local function labelUnit(data) return (data.name and data.name~="" and Locale.Lookup(data.name) or Locale.Lookup(GameInfo.Units[data.kind].Name)) end
local function roster(p) return Players[p]:GetProperty("WingsRoster") or {} end
local function sortedRecords(p)
 local rows={}
 for _,r in pairs(roster(p)) do table.insert(rows,r) end
 table.sort(rows,function(a,b) return a.k<b.k end)
 return rows
end
local function peaceful(p,q)
 return p==q or (Players[p]:GetDiplomacy():HasMet(q) and not Players[p]:GetDiplomacy():IsAtWarWith(q))
end
local function hosts(p,visit)
 for _,other in ipairs(PlayerManager.GetAliveMajors()) do
  local q=other:GetID()
  if peaceful(p,q) then visit(q,other) end
 end
end
local function allies(a,b)
 if a==b then return true end
 local kind=Players[a]:GetDiplomacy():GetAllianceType(b)
 return type(kind)=="number" and kind>=0
end
local function jumpAccess(p,c)
 if not has(c,"BUILDING_WINGS_WARP_STATION") then return false end
 local w=c:GetProperty("WingsOperator")
 return w~=nil and peaceful(p,c:GetOwner()) and (w==p or c:GetOwner()==p or allies(p,w))
end
local function submit(add,label,action,args)
 add(label,function() sub=nil;WingsSubmit(action,args);WingsRefreshPanel() end)
end
function WingsTreatyDetails(o)
 if o.kind=="station" then
  local c=Players[o.host]:GetCities():FindID(o.city)
  return "WARP Station in "..(c and cityName(c) or "former city").." funded by "..named(o.w)
 end
 local r=roster(o.owner)[tostring(o.k)]
 local res=o.resource=="GOLD" and "Gold" or Locale.Lookup(GameInfo.Resources[o.resource].Name)
 return (r and labelUnit(r.data) or (o.kindName and Locale.Lookup(GameInfo.Units[o.kindName].Name)) or "R Corp unit").." for "..o.term.." turns, "..o.cost.." "..res
end
-- Both the Operations panel and Make Deal display the same list and quote.
function WingsLeaseCandidates(owner,viewer,visit)
 for _,record in ipairs(sortedRecords(owner)) do
  if record.holder==owner and record.state=="active" and Players[owner]:GetUnits():FindID(record.id) then
   visit(record.k,labelUnit(record.data).." #"..record.k)
  end
 end
 for _,u in Players[owner]:GetUnits():Members() do
  local def=GameInfo.Units[u:GetType()]
  if not u:GetProperty("WingsRecordID") and def.CanTrain and def.Cost>0 and
   (owner==viewer or PlayersVisibility[viewer]:IsVisible(u:GetX(),u:GetY())) then
   visit(-u:GetID()-1,Locale.Lookup(def.Name).." #"..u:GetID())
  end
 end
end
function WingsLeaseStorageAvailable(owner,resource,quantity)
 if resource~="RESOURCE_WINGS_SOLUTION" and resource~="RESOURCE_WINGS_TRAINING" then return true end
 local index=GameInfo.Resources[resource].Index
 return quantity<=ExposedMembers.WingsResourceCapacity(owner,index)-Players[owner]:GetResources():GetResourceAmount(index)
end
function WingsLeasePrices(owner,k,term,visit)
 local record=roster(owner)[tostring(k)]
 local u=k<0 and Players[owner]:GetUnits():FindID(-k-1)
 local def=record and GameInfo.Units[record.data.kind] or (u and GameInfo.Units[u:GetType()])
 if not def then return end
 local price=def.Cost*term/10
 visit("GOLD","Gold",math.ceil(price/4))
 local amount=math.max(3,math.ceil(price/36))
 for res in GameInfo.Resources() do
  if res.ResourceClassType=="RESOURCECLASS_STRATEGIC" and WingsLeaseStorageAvailable(owner,res.ResourceType,amount) then
   visit(res.ResourceType,Locale.Lookup(res.Name),amount)
  end
 end
end
local function warpPlots(add,p,u,s)
 local vis=PlayersVisibility[p]
 local width,height=Map.GetGridSize()
 if not s.bx then
  -- Group the map into small labeled regions, even on giant maps.
  for by=0,height-1,8 do
   for bx=0,width-1,8 do
    local seen=false
    for y=by,math.min(height-1,by+7) do
     for x=bx,math.min(width-1,bx+7) do
      if vis:IsVisible(x,y) then seen=true;break end
     end
     if seen then break end
    end
    if seen then nav(add,"Tiles ("..bx..","..by..") to ("..math.min(width-1,bx+7)..","..math.min(height-1,by+7)..")",{page="warp",bx=bx,by=by}) end
   end
  end
 else
  nav(add,"Choose another map region",{page="warp"})
  for y=s.by,math.min(height-1,s.by+7) do
   for x=s.bx,math.min(width-1,s.bx+7) do
    if vis:IsVisible(x,y) and (u:GetX()~=x or u:GetY()~=y) then
     local plot=Map.GetPlot(x,y)
     local c=CityManager.GetCityAt(x,y)
     local terrain=c and cityName(c) or Locale.Lookup(GameInfo.Terrains[plot:GetTerrainType()].Name)
     local enemies={}
     for _,other in ipairs(Units.GetUnitsInPlot(plot) or {}) do
      if Players[p]:GetDiplomacy():IsAtWarWith(other:GetOwner()) then table.insert(enemies,Locale.Lookup(GameInfo.Units[other:GetType()].Name)) end
     end
     local name="("..x..","..y..") "..terrain..(#enemies>0 and " / "..table.concat(enemies,", ") or "")
     nav(add,name,{page="warpconfirm",plot=plot:GetIndex(),label=name})
    end
   end
  end
 end
end
local function submenu(add,p,c,u)
 local s=sub
 nav(add,"Back to Wings actions",nil)
 if s.page=="roster" then
  for _,r in ipairs(sortedRecords(p)) do
   local name="#"..r.k.." "..labelUnit(r.data).." / "..r.data.xp.." XP"
   if r.state=="fallen" then
    local def=GameInfo.Units[r.data.kind]
    local cost=ExposedMembers.WingsRWCost(p,c:GetID(),def.UnitType,r.data.formation)
    local fee=math.ceil(cost*1.5)
    local turns=math.max(1,math.ceil(cost/math.max(1,c:GetYield(GameInfo.Yields.YIELD_PRODUCTION.Index))/2))
    if (Players[p]:GetProperty("WingsMaterial") or 0)>=fee and not c:GetProperty("WingsCloneJob") then
     submit(add,"Clone "..name.." / "..fee.." material, "..turns.." turns","rwClone",{city=c:GetID(),k=r.k})
    else note(add,name.." / fallen, needs "..fee.." material and a free Hatchery") end
   elseif r.state=="cloning" then note(add,name.." / ready turn "..r.ready)
   elseif r.expires then note(add,name.." / on lease to "..named(r.holder).." through turn "..r.expires)
   else note(add,name.." / active") end
  end
 elseif s.page=="register" then
  for _,candidate in Players[p]:GetUnits():Members() do
   local ty=GameInfo.Units[candidate:GetType()]
   if not candidate:GetProperty("WingsRecordID") and ty.CanTrain and ty.Cost>0 then
    submit(add,"Register "..Locale.Lookup(ty.Name).." #"..candidate:GetID(),"rwRecord",{id=candidate:GetID(),city=c:GetID()})
   end
  end
 elseif s.page=="partner" then
  hosts(p,function(q)
   if q~=p then nav(add,"Offer to "..named(q),{page="terms",owner=p,recipient=q,k=s.k}) end
  end)
 elseif s.page=="hire" then
  hosts(p,function(q,other)
   if q~=p and isWing(q,"R") then
    WingsLeaseCandidates(q,p,function(k,label)
     nav(add,"Request "..label.." from "..named(q),{page="terms",owner=q,recipient=p,k=k,city=c:GetID()})
    end)
   end
  end)
 elseif s.page=="terms" then
  for _,term in ipairs({10,20,30}) do nav(add,term.." turn lease",{page="price",owner=s.owner,recipient=s.recipient,k=s.k,term=term,city=s.city}) end
 elseif s.page=="price" then
  WingsLeasePrices(s.owner,s.k,s.term,function(resource,label,amount)
   submit(add,"Propose lease for "..amount.." "..label,"rwLease",{owner=s.owner,recipient=s.recipient,k=s.k,term=s.term,resource=resource,city=s.city})
  end)
 elseif s.page=="approvals" then
  for _,o in ipairs(Game:GetProperty("WingsOffers") or {}) do
   if o.receiver==p then
    local dest=c or Players[p]:GetCities():GetCapitalCity()
    local deploying=o.kind=="lease" and o.recipient==p
    if not deploying or dest then
     submit(add,"Accept "..WingsTreatyDetails(o)..(deploying and " / deploy at "..cityName(dest) or ""),"rwAnswer",{serial=o.serial,accept=1,city=dest and dest:GetID()})
    end
    submit(add,"Decline "..WingsTreatyDetails(o),"rwAnswer",{serial=o.serial,accept=0})
   elseif o.sender==p then note(add,"Awaiting "..named(o.receiver).." / "..WingsTreatyDetails(o)) end
  end
 elseif s.page=="build" then
  hosts(p,function(q,other)
   if isWing(p,"W") then
    for _,dest in other:GetCities():Members() do
     if (q==p or PlayersVisibility[p]:IsRevealed(dest:GetX(),dest:GetY())) and not has(dest,"BUILDING_WINGS_WARP_STATION") then
      submit(add,(q==p and "Commission " or "Propose ").."WARP Station in "..cityName(dest).." / "..named(q),"rwStation",{w=p,host=q,city=dest:GetID()})
     end
    end
   elseif isWing(q,"W") and c and not has(c,"BUILDING_WINGS_WARP_STATION") then
    submit(add,"Request "..named(q).." station in "..cityName(c),"rwStation",{w=q,host=p,city=c:GetID()})
   end
  end)
 elseif s.page=="warp" and u then warpPlots(add,p,u,s)
 elseif s.page=="warpconfirm" and u then
  local risk=GameInfo.Units[u:GetType()].UnitType:find("^UNIT_WINGS_SPACE_RIPPER") and 5 or 15
  submit(add,"Confirm warp to "..s.label.." / "..risk.."% loss outside network","rwJump",{id=u:GetID(),plot=s.plot})
 end
end
function WingsPanelRW(add,p,c,u)
 if not Players[p] then return end
 if c and c:GetOwner()~=p then c=nil end
 if u and u:GetOwner()~=p then u=nil end
 if not c and u then
  local origin=CityManager.GetCityAt(u:GetX(),u:GetY())
  if origin and origin:GetOwner()==p then c=origin end
 end
 if not c then c=Players[p]:GetCities():GetCapitalCity() end
 local key=tostring(p).."/"..tostring(c and c:GetID()).."/"..tostring(u and u:GetID())
 if key~=contextKey then sub=nil;contextKey=key end
 if sub then submenu(add,p,c,u);return end
 local hasW,hasR=false,false
 hosts(p,function(q) hasW=hasW or isWing(q,"W");hasR=hasR or isWing(q,"R") end)
 if hasW or hasR then
  local pending=0
  for _,o in ipairs(Game:GetProperty("WingsOffers") or {}) do if o.receiver==p or o.sender==p then pending=pending+1 end end
  if pending>0 then nav(add,"Review contracts ("..pending..")",{page="approvals"}) end
 end
 if isWing(p,"R") then
  if has(c,"BUILDING_WINGS_HATCHERY") then
   nav(add,"Register a unit with the Hatchery",{page="register"})
   nav(add,"Hatchery roster / "..(Players[p]:GetProperty("WingsMaterial") or 0).." material",{page="roster"})
  end
  if u and (u:GetProperty("WingsRecordOwner")==nil or u:GetProperty("WingsRecordOwner")==p) and GameInfo.Units[u:GetType()].CanTrain and GameInfo.Units[u:GetType()].Cost>0 then
   nav(add,"Lease this unit",{page="partner",k=u:GetProperty("WingsRecordID") or -u:GetID()-1})
  end
 elseif hasR and c then nav(add,"Request R Corp unit for "..cityName(c),{page="hire"}) end
 if hasW then
  if isWing(p,"W") then nav(add,"Commission WARP Station / "..(Players[p]:GetProperty("WingsKits") or 0).." kits",{page="build"})
  elseif c and not has(c,"BUILDING_WINGS_WARP_STATION") then nav(add,"Request station contract",{page="build"}) end
  for _,o in ipairs(Game:GetProperty("WingsStationOrders") or {}) do
   if o.w==p or o.host==p then
    local dest=Players[o.host]:GetCities():FindID(o.city)
    if dest then note(add,"Awaiting a station kit for "..cityName(dest)) end
   end
  end
 end
 if u then
  if GameInfo.Units[u:GetType()].UnitType:find("^UNIT_WINGS_RABBIT") and Players[p]:GetCulture():HasCivic(GameInfo.Civics.CIVIC_NATIONALISM.Index)
   and u:GetMilitaryFormation()~=MilitaryFormationTypes.CORPS_FORMATION and (u:GetProperty("WingsRecordOwner")==nil or u:GetProperty("WingsRecordOwner")==p) then
   for _,v in Players[p]:GetUnits():Members() do
    if v:GetID()~=u:GetID() and GameInfo.Units[v:GetType()].UnitType:find("^UNIT_WINGS_RABBIT") and v:GetMilitaryFormation()~=MilitaryFormationTypes.CORPS_FORMATION and
     (v:GetProperty("WingsRecordOwner")==nil or v:GetProperty("WingsRecordOwner")==p) and Map.GetPlotDistance(u:GetX(),u:GetY(),v:GetX(),v:GetY())<=1 then
     submit(add,"Form Rabbit Corps with unit #"..v:GetID(),"rwMerge",{id=u:GetID(),other=v:GetID()})
    end
   end
  end
  local saved=u:GetProperty("WingsOrigin")
  if saved then submit(add,"Return Space Ripper to its origin","rwReturn",{id=u:GetID(),plot=saved}) end
  local origin=CityManager.GetCityAt(u:GetX(),u:GetY())
  if jumpAccess(p,origin) then
   local count=origin:GetProperty("WingsDepartTurn")==Game.GetCurrentGameTurn() and (origin:GetProperty("WingsDepartCount") or 0) or 0
   note(add,"WARP departures at "..cityName(origin).." / "..(3-count).." remaining")
   if count<3 and u:GetMovesRemaining()>0 then
    hosts(p,function(q,other)
     for _,dest in other:GetCities():Members() do
      if (q~=origin:GetOwner() or dest:GetID()~=origin:GetID()) and allies(origin:GetOwner(),q) and allies(p,q) and jumpAccess(p,dest) and dest:GetProperty("WingsOperator")==origin:GetProperty("WingsOperator") then
       submit(add,"Safe transit to "..cityName(dest).." / 1 movement","rwJump",{id=u:GetID(),plot=Map.GetPlot(dest:GetX(),dest:GetY()):GetIndex()})
      end
     end
    end)
    nav(add,"Choose visible warp destination",{page="warp"})
   end
  end
 end
end
