-- Selected-unit commands and map flags use the same simulated native ability.
local handlers={}
Events=setmetatable({},{__index=function(t,k)
    local event={Add=function(callback) handlers[k]=callback end}
    rawset(t,k,event)
    return event
end})
local function control(id,children)
    return {
        id=id,hidden=false,children=children or {},
        GetID=function(self) return self.id end,
        GetChildren=function(self) return self.children end,
        SetHide=function(self,value) self.hidden=value end,
        SetDisabled=function(self,value) self.disabled=value end,
        ChangeParent=function(self,parent) self.parent=parent end,
        CalculateSize=function() end,
        LocalizeAndSetText=function(self,v) self.text=v end,
        SetToolTipString=function(self,v) self.tooltip=v end,
        RegisterCallback=function(self,_,fn) self.click=fn end,
    }
end
local pid,owner=0,0
local active=true
local armed,damage,civilian=false,0,false
local unit={GetID=function() return 7 end, GetOwner=function() return owner end,
    GetCombat=function() return civilian and 0 or 25 end,GetRangedCombat=function() return 0 end,
    GetBombardCombat=function() return 0 end,GetMaxDamage=function() return 100 end,
    GetDamage=function() return damage end,
    GetAbility=function() return {GetAbilities=function() return armed and {19} or {} end} end}
local selected=unit
local amount={0,0}
local civ='CIVILIZATION_WINGS_K'
local player={IsTurnActive=function() return active end,
    GetResources=function() return {GetResourceAmount=function(_,index) return amount[index] end} end,
    GetUnits=function() return {Members=function() return ipairs(owner==pid and {unit} or {}) end} end}
Players={[0]=player,[1]=player}
PlayerConfigurations={[0]={GetCivilizationTypeName=function() return civ end},[1]={GetCivilizationTypeName=function() return civ end}}
Game={GetLocalPlayer=function() return pid end}
GameInfo={UnitAbilities={[19]={UnitAbilityType='ABILITY_WINGS_HP_BULLET'}},
    Resources={RESOURCE_WINGS_HP_BULLETS={Index=1},RESOURCE_WINGS_SOLUTION={Index=2}}}
UI={GetHeadSelectedUnit=function() return selected end}
Mouse={eLClick=1}
Locale={Lookup=function(label,hp,max) return label..' '..hp..'/'..max end}
Controls={BulletAction=control('action'),BulletStatus=control('label'),BulletButton=control('button')}
local flagButton=control('NormalButton')
local flagOwner,flagUnit=0,7
function flagButton:GetVoid1() return flagOwner end
function flagButton:GetVoid2() return flagUnit end
local root=control('FlagRoot',{flagButton})
local container=control('MilitaryFlags',{control('Anchor',{root})})
local stack=control('StandardActionsStack')
local badge,builds,submitted=nil,0,nil
ContextPtr={LookUpControl=function(_,path)
    if path:find('ActionsStack',1,true) then return stack end
    if path:find('MilitaryFlags',1,true) then return container end
end, BuildInstanceForControl=function(_,name,instance,parent)
    assert(name=='WingsBulletBadge' and parent==root)
    builds=builds+1
    badge=control('Root');instance.Root=badge
end}
function WingsSubmit(key,args) submitted={key=key,source=args.source,id=args.unitID} end
dofile('WingsOfTheCity/Scripts/WingsTrainingRules.lua')
dofile('WingsOfTheCity/UI/WingsMedicalButton.lua')
handlers.LoadScreenClose()
assert(Controls.BulletAction.hidden and builds==0)
amount[2]=1;handlers.PlayerResourceChanged(pid,2)
Controls.BulletButton.click()
assert(submitted.key=='kn.equip' and submitted.source=='SOLUTION' and submitted.id==7)
civ='CIVILIZATION_ROME'
handlers.UnitSelectionChanged()
assert(Controls.BulletAction.hidden)
amount[1]=1;handlers.PlayerResourceChanged(pid,1)
Controls.BulletButton.click()
assert(submitted.source=='HP_BULLETS')
armed=true;amount[1]=0;damage=50
handlers.UnitAbilityGained(pid,7,19);handlers.GameCoreEventPlaybackComplete()
assert(builds==1 and not badge.hidden and Controls.BulletButton.disabled)
assert(Controls.BulletStatus.text=='LOC_WINGS_BULLET_TAG_LOADED')
damage=51;handlers.UnitDamageChanged(pid,7);handlers.GameCoreEventPlaybackComplete()
assert(not Controls.BulletButton.disabled and Controls.BulletButton.tooltip:match('49/100'))
Controls.BulletButton.click()
assert(submitted.key=='kn.heal' and not submitted.source)
active=false;submitted=nil;handlers.LocalPlayerTurnEnd()
Controls.BulletButton.click()
assert(Controls.BulletButton.disabled and not submitted)
-- Pooled native flag reused for a foreign unit.
active=true;flagOwner=1;handlers.UnitRemovedFromMap(pid,7);handlers.GameCoreEventPlaybackComplete()
assert(badge.hidden)
flagOwner=0;handlers.UnitAddedToMap(pid,7);handlers.GameCoreEventPlaybackComplete()
assert(not badge.hidden and builds==1)
-- No selected unit on load, but a saved ability still marks the flag.
selected=nil;handlers.LoadGameViewStateDone()
assert(Controls.BulletAction.hidden and not badge.hidden)
pid=1;handlers.LocalPlayerChanged()
assert(badge.hidden)
pid=0;selected=unit;armed=false;damage=15;handlers.UnitDamageChanged(pid,7);handlers.GameCoreEventPlaybackComplete()
assert(Controls.BulletAction.hidden and badge.hidden)
amount[1]=1;civilian=true;handlers.UnitSelectionChanged()
assert(Controls.BulletAction.hidden)
print('HP Bullet HUD: load sources, half-health boundary, no stock, fire, ownership, turn, save state and recycled map flags passed')
