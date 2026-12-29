--!nocheck
-- Via tests/run-training-casts.ps1. Exercise the actual planner, ability
-- boundary and respawn transfer. The hero service records accepted requests.
local spec=require("../src/shared/Game/TrainingRules").heroes[2]
local Shared={
	Abilities={SimpleAbilityKit=require("../src/shared/Abilities/SimpleAbilityKit"),
		HeroAbilityProgression=require("../src/shared/Abilities/HeroAbilityProgression")},
	Game={TrainingTechniques=require("../src/shared/Game/TrainingTechniques")},
	Config={HeroConfig=require("../src/shared/Config/HeroConfig")},
	Combat={EnemyVisibility=require("../src/shared/Combat/EnemyVisibility"),
		AbilityReach=require("../src/shared/Combat/AbilityReach")},
}
local position={__sub=function(a,b) return {Magnitude=math.abs(a.X-b.X)} end}
local function actor(attrs,x)
	local obj={attrs=attrs}
	function obj:GetAttribute(k) return self.attrs[k] end
	function obj:GetAttributes() return table.clone(self.attrs) end
	function obj:SetAttribute(k,v) self.attrs[k]=v end
	function obj:FindFirstChild(name) if name=="HumanoidRootPart" then return self.root end end
	obj.root={Position=setmetatable({X=x or 0},position),IsA=function(_,type) return type=="BasePart" end,
		IsDescendantOf=function(_,other) return other==obj end}
	return obj
end
local Enum={HumanoidStateType={Dead=0}}
local workspace=actor({TrainingSize=4})
local model=actor({TrainingBotId=-1000002,TeamId="A",HeroId="Neji",Arena=true,ArenaShield=15,NejiEye=true})
local enemy=actor({EntityKind="Hero",LifeId=8,TeamId="B"},4)
local b={id=-1000002,spec=spec,model=model,root=model.root,castAt=0,pool={mana=100},profile={Level=30,Learned={}}}
Shared.Abilities.HeroAbilityProgression.apply(b.profile.Learned,"Neji",b.profile.Level)
local fighter={character=model,root=b.root,humanoid={GetState=function() return 1 end}}
local visible,clear,damageable,accept=true,true,true,true
local calls=0
Shared.Combat.TeamSight={canSpot=function(_,_,fresh) assert(fresh);return visible end}
local game={ReplicatedStorage={Shared=Shared,WaitForChild=function(_,key) assert(key=="Shared");return Shared end}}
function game:GetService(name) return self[name] end
local script={Parent={
	DamageService={CanDamage=function() return damageable end,CanAct=function() return true end},
	FighterStateService={Get=function() return fighter end,Update=function() end},
	AbilityTargetService={Visible=function() return clear end},
	HitboxService={IsFiniteCFrame=function() return true end},
	NejiAbilityService={TryCast=function(player,id,now,target,bot)
		assert(not player and id=="Neji64" and target==enemy and bot==b)
		calls+=1
		if accept then model:SetAttribute("Ready_Neji64",now+60) end
		return accept
	end},
}}
local function require(ref) return ref end
local Ability=(function()
-- MODULE AbilityService
end)()
script.Parent.AbilityService=Ability
local Training=(function()
-- MODULE TrainingAbilities
end)()
local function denied()
	b.castAt=0
	assert(not Training.tryCast(b,enemy,10))
	assert(calls==0 and not b.combo and model.attrs.ArenaShield==15)
end
for _,tag in {"SoulHeld","NagatoSheltered","ObitoPhase","ItemSilenceUntil","NejiSilenceUntil","ItachiDisarmUntil","SummonGestureUntil"} do
	model.attrs[tag]=11;denied();model.attrs[tag]=nil
end
workspace.attrs.TrainingSize=nil;denied();workspace.attrs.TrainingSize=4
enemy.attrs.ItachiHidden=true;denied();enemy.attrs.ItachiHidden=nil
enemy.attrs.ObitoRealm=3;denied();enemy.attrs.ObitoRealm=nil
fighter.player={};denied();fighter.player=nil
fighter.root.Anchored=true;denied();fighter.root.Anchored=false
visible=false;denied();visible=true
clear=false;denied();clear=true
damageable=false;denied();damageable=true
assert(not Ability.TryBotCast(b,enemy,"Neji128",nil,10) and calls==0)
accept=false
assert(not Training.tryCast(b,enemy,11) and calls==1 and not b.combo and model.attrs.ArenaShield==15)
accept=true
assert(not Training.tryCast(b,enemy,11.1) and calls==1)
assert(Training.tryCast(b,enemy,12) and calls==2 and b.combo.id=="Neji64")
assert(model.attrs.ForestRevealUntil==14 and not model.attrs.ArenaShield)
model.attrs.CooldownStart_Neji64=12
model.attrs.Ready_NejiPalm=18
local replacement=actor({})
Training.restore(replacement,Training.capture(model,18))
assert(replacement.attrs.Ready_Neji64==72 and replacement.attrs.CooldownStart_Neji64==12)
assert(not replacement.attrs.Ready_NejiPalm and not replacement.attrs.NejiEye)
model.attrs.Ready_Neji64=0
assert(not next(Training.capture(model,18)) and not next(Training.capture(nil,18)))

-- Effects read the actual pool, including fractional chakra and changes
-- between casts. Clones and a stale character must not touch a hero's pool.
game.Players={GetPlayerFromCharacter=function(_,body) return body.player end}
script.Parent.NarutoAbilityService={Get=function(player) return player.session end}
local Mana=(function()
-- MODULE HeroMana
end)()
local victim=actor({TrainingBotId=-1000001,Mana=401.5,MaxMana=500})
local human=actor({Mana=25})
local session={pool={mana=401.5,maximum=500},character=human,nextPublish=10}
human.player={session=session}
for _,body in {human,victim} do
	local first,maximum=Mana.read(body)
	assert(first==401.5 and maximum==500)
	for _=1,10 do Mana.drain(body,(350+.05*maximum)/10) end
	assert(Mana.read(body)==26.5)
	Mana.drain(body,80)
	assert(Mana.read(body)==0)
	Mana.restore(body,first)
	assert(Mana.read(body)==401.5)
	Mana.drain(body,-100)
	assert(Mana.read(body)==500)
	Mana.restore(body,0)
	assert(Mana.read(body)==0)
end
assert(session.nextPublish==0 and session.pool.mana==0 and victim.attrs.Mana==0)
session.character=replacement
Mana.restore(human,100)
assert(not Mana.read(human) and session.pool.mana==0)
local clone=actor({EntityKind="Summon",HeroClone=true,Mana=90,MaxMana=100})
Mana.drain(clone,80)
assert(not Mana.read(clone) and clone.attrs.Mana==90)
print("Training casts passed: PvP exclusion, control, visibility, kit, retry, shield, respawn and chakra parity")
