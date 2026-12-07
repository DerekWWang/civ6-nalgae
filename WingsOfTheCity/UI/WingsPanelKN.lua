-- Adds contextual commands to the common Wing Operations panel.
function ExposedMembers.WingsResourceCapacity(pid,index)
  local resources=Players[pid]:GetResources()
  if resources.GetResourceStockpileCap then return resources:GetResourceStockpileCap(index) end
  return GameInfo.Resource_Consumption[GameInfo.Resources[index].ResourceType].StockpileCap
end
function WingsPanelKN(add,pid,city,unit,productsOnly)
  local p=Players[pid]
  if not p then return end
  local civ=PlayerConfigurations[pid]:GetCivilizationTypeName()
  local k=civ=="CIVILIZATION_WINGS_K"
  local n=civ=="CIVILIZATION_WINGS_N"
  local function amount(kind)
    return p:GetResources():GetResourceAmount(GameInfo.Resources["RESOURCE_WINGS_"..kind].Index)
  end
  local function info(tag,...)
    add(Locale.Lookup(tag,...),nil,{})
  end
  local suffering=amount("SUFFERING")+(p:GetProperty("WingsKNHalf_SUFFERING") or 0)/2
  if k or suffering>0 then info("LOC_WINGS_KN_SUFFERING",tostring(suffering)) end
  local solution=amount("SOLUTION")
  local training=amount("TRAINING")
  local solutionCap=ExposedMembers.WingsResourceCapacity(pid,GameInfo.Resources.RESOURCE_WINGS_SOLUTION.Index)
  local trainingCap=ExposedMembers.WingsResourceCapacity(pid,GameInfo.Resources.RESOURCE_WINGS_TRAINING.Index)
  local bullets=amount("HP_BULLETS")
  if k then
    local r=solution+(p:GetProperty("WingsKNHalf_SOLUTION") or 0)/2
    info("LOC_WINGS_KN_SOLUTION",tostring(r),bullets,solutionCap)
    if solution>=1 and bullets<ExposedMembers.WingsResourceCapacity(pid,GameInfo.Resources.RESOURCE_WINGS_HP_BULLETS.Index) then
      add(Locale.Lookup("LOC_WINGS_KN_PACK"),"kn.pack",{})
    end
  elseif bullets>0 then info("LOC_WINGS_KN_IMPORTED_BULLETS",bullets) end
  if not k and solution>0 then info("LOC_WINGS_KN_IMPORTED_SOLUTION",solution,solutionCap) end
  if not n and training>0 then info("LOC_WINGS_KN_IMPORTED_TRAINING",training,trainingCap) end
  if unit and unit:GetOwner()==pid and (unit:GetCombat()>0 or unit:GetRangedCombat()>0 or unit:GetBombardCombat()>0) then
    local args={unitID=unit:GetID()}
    if WingsHasUnitAbility(unit,"ABILITY_WINGS_HP_BULLET") then
      if unit:GetDamage()>unit:GetMaxDamage()/2 then
        add(Locale.Lookup("LOC_WINGS_KN_HEAL"),"kn.heal",args)
      else info("LOC_WINGS_KN_ARMED") end
    else
      if k and solution>0 then add("Load HP Bullet using 1 Tearful Solution","kn.equip",{unitID=unit:GetID(),source="SOLUTION"}) end
      if bullets>0 then add(Locale.Lookup("LOC_WINGS_KN_EQUIP"),"kn.equip",{unitID=unit:GetID(),source="HP_BULLETS"}) end
    end
    if training>0 then
      local attack,needed=WingsTrainingChoices(unit)
      if needed>0 then
        add(Locale.Lookup("LOC_WINGS_KN_DRILL"),"kn.drill",args)
      end
      if attack then
        add(Locale.Lookup("LOC_WINGS_KN_ATTACK"),"kn.attack",args)
      end
    end
  end
  if not n then return end
  info("LOC_WINGS_KN_MEMORIES",amount("BATTER"),amount("ENTERTAINMENT"),training,trainingCap)
  local home=city and city:GetOwner()==pid and city or p:GetCities():GetCapitalCity()
  if home and amount("BATTER")>=3 then
    add(Locale.Lookup("LOC_WINGS_KN_CAN_ENTERTAINMENT"),"kn.entertainment",{cityID=home:GetID()})
    if training<trainingCap then add(Locale.Lookup("LOC_WINGS_KN_CAN_TRAINING"),"kn.training",{}) end
  end
  if productsOnly then return end
  local wonder=GameInfo.Buildings.BUILDING_WINGS_GRAND_MAGISIN.Index
  for _,c in p:GetCities():Members() do
    if c:GetBuildings():HasBuilding(wonder) then
      info("LOC_WINGS_KN_WONDER",c:GetProperty("WingsKNLevel") or 0,c:GetProperty("WingsKNContribution") or 0,c:GetProperty("WingsKNRequired") or 1)
      if city and city:GetOwner()==pid and city:GetPopulation()>1 then
        add(Locale.Lookup("LOC_WINGS_KN_CONTRIBUTE",Locale.Lookup(city:GetName())),"kn.contribute",{cityID=city:GetID()})
      else info("LOC_WINGS_KN_CHOOSE_CITY") end
      break
    end
  end
end
