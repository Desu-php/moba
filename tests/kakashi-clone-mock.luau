--!nocheck
-- Production TryCast and concealment with a controlled timer, no physics or NPCs.
local arena=require("../src/shared/Game/ArenaRules")
local ids=setmetatable({},{__index=function(_,key) return key end})
local shared={Game=ids,Config=ids,Abilities=ids,Combat=ids}
local script={Parent=ids}
local model={HeroId="Kakashi",LifeId=1,Arena=true}
function model:GetAttribute(key) return self[key] end
function model:SetAttribute(key,value) self[key]=value end
local player={Character=model}
local fighter={root={Position={}}}
local pool={mana=1000,maximum=1000}
local now,spawns=100,0
local pending={}
local function noop() end
local function yes() return true end
local workspace={GetServerTimeNow=function() return now end}
local game={ReplicatedStorage={Shared=shared},PreSimulation={Connect=noop},
	IsStudio=function() return false end,GetPlayerFromCharacter=function() return player end}
function game:GetService(key) return self[key] or self end
local task={delay=function(dt,fn) table.insert(pending,{at=now+dt,fn=fn}) end}
local function advance(t)
	now=t
	while pending[1] and pending[1].at<=now do table.remove(pending,1).fn() end
end
local Instance={new=function() return {Fire=noop} end}
local RaycastParams={new=function() return {} end}
local modules={
	ArenaRules=arena,
	JungleConfig={cooldown=function(m,_,cd) return arena.cooldown(m,cd) end},
	EquipmentRules=require("../src/shared/Game/EquipmentRules"),
	BasicAttackRules=require("../src/shared/Combat/BasicAttackRules"),
	KakashiDefinitions=require("../src/shared/Abilities/KakashiDefinitions"),
	SimpleAbilityKit=require("../src/shared/Abilities/SimpleAbilityKit"),
	WorldUnits=require("../src/shared/Abilities/WorldUnits"),
	EquipmentEffects={cast=noop},DamageService={CanAct=yes},
	FighterStateService={GetOrCreate=function() return fighter end,CanStartAbility=yes,
		LockCast=function(f,untilAt) f.castLockUntil=untilAt end},
	HeroProgressionService={Get=function() return {Learned={KakashiTechniques=4}} end},
	NarutoAbilityService={Get=function() return {pool=pool} end},
	CharacterStatsService={Get=function() return {Agility=55,AttackDamageBonus=0,GearAttack=0} end},
	KakashiHoundRig={new=noop},
}
local function require(key) return modules[key] end
local function loadField()
-- KakashiField
end
local function loadService()
-- KakashiAbilityService
end
local field=loadField()
modules.KakashiField=field
function field.summon() spawns+=1 end
local service=loadService()
local function cast() return service.TryCast(player,"KakashiClone",now) end
assert(cast() and model.KakashiConcealed and spawns==1)
advance(101)
local ok,why=cast()
assert(not ok and why=="Cooldown" and spawns==1)
-- The refresh scroll clears the ready deadline while the first clone is alive.
model.Ready_KakashiClone=0
assert(cast() and spawns==2 and pool.mana==1000-2*36)
advance(103)
assert(model.KakashiConcealed,"first timer ended second concealment one second early")
advance(104)
assert(not model.KakashiConcealed,"second concealment expired late")
advance(150)
assert(cast())
field.hide(model,"ash",true)
advance(153)
assert(model.KakashiConcealed,"clone expiration cancelled independent ash")
field.hide(model,"ash",false)
assert(not model.KakashiConcealed)
advance(200)
assert(cast())
service.Reset()
assert(not model.KakashiConcealed)
model.Ready_KakashiClone=0
advance(201)
assert(cast())
advance(203)
assert(model.KakashiConcealed,"previous round revealed a new clone")
advance(204)
assert(not model.KakashiConcealed and #pending==0)
print("PASS Kakashi clone cooldown, refreshed concealment, ash overlap and next round")
