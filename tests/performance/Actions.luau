--!nocheck
-- Run with tests/run-action-load.ps1. Five simultaneous lanes, 24 volleys
-- each. Real ability boundary, Neji channel, life, damage, resource pool,
-- cooldown and outbound event selection. Fake clock, motion, Heartbeat,
-- players, effects and reliable in-process delivery, no Roblox networking.
local cli=require
-- DAMAGE_FIXTURE

local function typeof(o) return if type(o)=="table" and o.IsA then "Instance" else type(o) end
local function warn(...) error(table.concat({...}," ")) end
local Enum={HumanoidStateType={Dead=0}}
local Vec={}
local function vec(x,y,z) return setmetatable({X=x,Y=y,Z=z},Vec) end
function Vec.__add(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
function Vec.__sub(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
function Vec.__mul(a,b)
	if type(b)=="number" then return vec(a.X*b,a.Y*b,a.Z*b) end
	return vec(a.X*b.X,a.Y*b.Y,a.Z*b.Z)
end
function Vec.__index(a,k)
	if k=="Dot" then return function(_,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
	local n=math.sqrt(a:Dot(a))
	if k=="Unit" then return a*(1/n) end
	assert(k=="Magnitude")
	return n
end
local Vector3={new=vec}
local CFrame={lookAlong=function(p,v) return {Position=p,LookVector=v} end}
function CFrame.lookAt(p,q) return CFrame.lookAlong(p,(q-p).Unit) end
local events,delays={},{}
local function resume(co)
	local ok,err=coroutine.resume(co)
	assert(ok,err)
end
task.spawn=function(fn)
	local co=coroutine.create(fn)
	table.insert(events,co)
	resume(co)
end
task.delay=function(delay,fn) table.insert(delays,{at=now+delay,fn=fn}) end
local function tick(t)
	now=t
	for i=#events,1,-1 do
		local co=events[i]
		if coroutine.status(co)~="dead" then resume(co) end
		if coroutine.status(co)=="dead" then table.remove(events,i) end
	end
	for i=#delays,1,-1 do
		if now>=delays[i].at then table.remove(delays,i).fn() end
	end
	flush()
end
local Run={IsStudio=no,Heartbeat=signal()}
Run.Heartbeat.Wait=coroutine.yield
game.RunService=Run
players.GetPlayers=function() return users end
players.PlayerAdded=signal()
modules.HeroConfig=cli("../src/shared/Config/HeroConfig")
modules.AbilityConfig=cli("../src/shared/Config/AbilityConfig")
modules.HeroAbilityProgression=cli("../src/shared/Abilities/HeroAbilityProgression")
modules.SimpleAbilityKit=cli("../src/shared/Abilities/SimpleAbilityKit")
modules.NarutoExtraCatalog=cli("../src/shared/Abilities/NarutoExtraCatalog")
modules.RoundProtocol=cli("../src/shared/Game/RoundProtocol")
modules.RequestLimiter=cli("../src/server/Services/RequestLimiter")
modules.SimulationMetrics={calls=0}
modules.JungleConfig={cooldown=function(m,t,cd)
	if m:GetAttribute("Arena") then return modules.ArenaRules.cooldown(m,cd) end
	return modules.EquipmentRules.recovery(cd,0,false)
end}
modules.EquipmentEffects.cast=no
modules.CombatService={SetHeroHandlers=noop}
modules.TeamSight={canSpot=yes}
modules.HeroProgressionService={Get=function(p) return p.profile end}
modules.HitboxService={IsFiniteCFrame=yes}
modules.AbilityTargetService={Visible=yes}
modules.MeleeStrike={inCastRange=function(f,target,_,range)
	return (f.root.Position-target.HumanoidRootPart.Position).Magnitude<=range
end}
modules.HeroMana={drain=noop}
modules.DamageService=damage
local fighters={}
local function get(m) return fighters[m] end
modules.FighterStateService={CanStartAbility=yes,Get=get,GetOrCreate=get,Update=noop,StunSpell=noop,
	LockCast=function(f,t) f.castLockUntil=t end,
	HoldForChannel=function(f,t)
		assert(not f.logic.holdUntil)
		f.logic.holdUntil=t
		f.releaseHold=function() f.logic.holdUntil=nil;f.releaseHold=nil end
		return f.releaseHold
	end}
for _,name in {"Naruto","Sasuke","Kakashi","Obito","Guy","Zabuza","Itachi","Nagato","Madara"} do
	modules[name.."AbilityService"]={Start=noop,Reset=noop,Visual=event()}
	modules[name.."Definitions"]={Spells={}}
end
local Resources=cli("../src/shared/Abilities/NarutoResources")
modules.NarutoAbilityService.Get=function(p) return p.session end
modules.NarutoAbilityService.Pay=function(s,cost) return Resources.spend(s.pool,cost) end
modules.NejiAbilityService=(function()
-- INSERT_NejiAbilityService
end)()
local ability=(function()
-- INSERT_AbilityService
end)()
local peers,remote={},nil
Instance.new=function(kind)
	assert(kind=="RemoteEvent")
	remote={OnServerEvent=signal()}
	function remote:FireAllClients(msg)
		assert(msg.roundId==state.roundId)
		if msg.kind~="Neji" then return end
		assert(msg.id=="Neji64" and msg.target==msg.character.enemy)
		for _,peer in peers do
			local key=msg.character.user.UserId.."/"..msg.at
			assert(not peer[key],"duplicate cast effect")
			peer[key]=true
			peer.casts+=1
		end
	end
	function remote:FireClient(p,msg)
		assert(msg.roundId==state.roundId)
		if msg.kind=="Result" then
			assert(not p.results[msg.requestId],"duplicate reply")
			p.results[msg.requestId]=msg
		else
			assert(msg.kind=="DamageFeedback" and msg.source==p.Character and msg.target==p.Character.enemy)
			table.insert(p.hits,{t=now,value=msg.amount})
		end
	end
	return remote
end
ability.Start()
local function rig(i)
	local m=actor("Hero",if i<=5 then "Blue" else "Red",i)
	local p=m.user
	p.HeroId,m.HeroId="Neji","Neji"
	p.Parent,p.Character=players,m
	p.CharacterRemoving,p.CharacterAdded=signal(),signal()
	p.profile={Level=30,Learned={}}
	modules.HeroAbilityProgression.apply(p.profile.Learned,"Neji",30)
	p.session={pool={mana=5000,maximum=5000}}
	p.results,p.hits={},{}
	m.GetAttributes=function() return {} end
	m.FindFirstChild=m.GetAttribute
	m.stats={Agility=100,Intelligence=90,Defense=0,GearArmor=0,BasicAttackReduction=0,MagicResistance=0}
	m.Humanoid.Died.Once=m.Humanoid.Died.Connect
	m.Humanoid.GetState=function() return 1 end
	m.Humanoid.Health,m.Humanoid.MaxHealth=100000,100000
	local pos=vec(if i<=5 then 0 else 4,0,((i-1)%5)*20)
	m.GetPivot=function() return {Position=pos} end
	m.HumanoidRootPart={Position=pos,IsDescendantOf=yes,CFrame=CFrame.lookAlong(pos,vec(1,0,0))}
	fighters[m]={character=m,player=p,root=m.HumanoidRootPart,humanoid=m.Humanoid,logic={mode="Idle"}}
	modules.CombatLifeService.Register(m)
	return m
end
local cfg=modules.NejiDefinitions
for _,hz in {60,15,8} do
	peers={{casts=0},{casts=0}}
	for i=1,10 do rig(i) end
	local rank=users[1].profile.Learned.Neji64
	local cd=cfg.cooldown("Neji64",rank)
	local power=cfg.pulse64(rank,100,90)
	local total,latest,interrupted,delayed=0,0,0,0
	local start=os.clock()
	for round=1,24 do
		local base=now+1
		local id=round*3
		local abort=round%4==0
		local before={}
		tick(base)
		for i=1,5 do
			local p=users[i]
			local m,target=p.Character,users[i+5].Character
			m.enemy=target
			before[i]={mana=p.session.pool.mana,hp=target.Humanoid.Health}
			p.hits={}
			local function request(r)
				return ability.HandleRequest(p,r,m,"Neji64",target,state.roundId)
			end
			assert(request(id))
			local ok,reason=request(id)
			assert(not ok and reason=="Replay")
			assert(p.results[id].accepted and p.results[id].ready.Neji64==now+cd)
			assert(not ability.HandleRequest(p,id+1,m,"Neji64",target,state.roundId-1))
		end
		for step=1,3*hz do
			if abort and step/hz>=.75 then
				for i=1,5 do fighters[users[i].Character].logic.mode="Stunned" end
			end
			tick(base+step/hz)
		end
		assert(#events==0)
		for i=1,5 do
			local p=users[i]
			local m=p.Character
			fighters[m].logic.mode="Idle"
			local target=m.enemy
			assert(not fighters[target].logic.holdUntil and not m.NejiCast)
			local ok,reason=ability.HandleRequest(p,id+2,m,"Neji64",target,state.roundId)
			assert(not ok and reason=="Cooldown" and not p.results[id+2].accepted)
			assert(p.session.pool.mana==before[i].mana-cfg.cost("Neji64",rank,false))
			assert(m.Ready_Neji64==base+cd)
			local expected=if abort then math.floor(((math.ceil(.75*hz)-1)/hz)/cfg.Palms.interval)+1 else cfg.Palms.pulses
			assert(#p.hits==expected and before[i].hp-target.Humanoid.Health==power*expected,"wrong damage")
			assert((target.NejiSilenceUntil~=nil)==not abort)
			if abort then interrupted+=1 end
			for n,hit in p.hits do
				local late=hit.t-(base+(n-1)*cfg.Palms.interval)
				assert(hit.value==power and late>=-1e-6 and late<=1/hz+1e-6,"late pulse")
				if late>.03333334 then delayed+=1 end
				latest=math.max(latest,late)
				total+=1
			end
		end
		tick(base+cd-1)
		assert(#delays==0)
	end
	assert(peers[1].casts==120 and peers[2].casts==120 and interrupted==30)
	ability.Reset()
	modules.CombatLifeService.Reset()
	table.clear(fighters)
	table.clear(users)
	print(string.format("PASS Action hz=%d accepted=120 interrupted=%d replay=120 cooldown=120 stale=120 observers=%d/%d pulses=%d delayOver33ms=%d maxDelayMs=%.3f cliMs=%.2f",
		hz,interrupted,peers[1].casts,peers[2].casts,total,delayed,latest*1000,(os.clock()-start)*1000))
end

-- A rejected intent cannot become a new attack when protection expires.
-- The player may deliberately try again using the next request number.
local m,other=rig(1),rig(6)
m.Arena,other.Arena=true,true
m.enemy=other
other.ArenaShield=now+.25
local function request(id)
	return ability.HandleRequest(m.user,id,m,"Neji64",other,state.roundId)
end
local ok,reason=request(1)
assert(not ok and reason=="Target" and not m.user.results[1].accepted)
local mana,hp=m.user.session.pool.mana,other.Humanoid.Health
tick(now+.35)
m.user.results={}
ok,reason=request(1)
print("Shield retry",reason,"mana spent",mana-m.user.session.pool.mana,"damage",hp-other.Humanoid.Health)
assert(not ok and reason=="Replay" and not m.Ready_Neji64)
assert(mana==m.user.session.pool.mana and hp==other.Humanoid.Health)
assert(request(2) and other.Humanoid.Health<hp)
ability.Reset()
tick(now+10)
assert(not fighters[other].releaseHold and #events==0 and #delays==0)
print("PASS shield expiry rejected replay, new request started once, reset released target")

-- Separate dispatch coverage for the full roster. The boundary must select
-- the right service once, even when a request repeats. After this point all
-- hero services are spies. This does not test their individual mechanics.
local calls,requests=0,0
for hero in modules.HeroConfig.Heroes do
	local name=if hero=="OrangeNinja" then "Naruto" else hero
	local service=modules[name.."AbilityService"]
	service.Ready=function() return {} end
	service.IsAbility=yes
	service.TryCast=function(player,id)
		assert(player.HeroId==hero,player.HeroId.."/"..id.." misrouted to "..name)
		calls+=1
		return true,"Accepted"
	end
	if hero~="OrangeNinja" and hero~="Neji" then
		modules[name.."Definitions"].Spells=cli("../src/shared/Abilities/"..name.."Definitions").Spells
	end
end
for hero,data in modules.HeroConfig.Heroes do
	local model=rig(1)
	local player=model.user
	player.HeroId,model.HeroId=hero,hero
	player.profile.Learned={}
	modules.HeroAbilityProgression.apply(player.profile.Learned,hero,30)
	for _,id in data.Abilities do
		if not modules.HeroAbilityProgression.levelFor(hero,id) then continue end
		local kit=modules.SimpleAbilityKit
		if not kit.allowed(hero,id,0) and not kit.allowed(hero,id,3) then continue end
		model.SusanooForm=if kit.allowed(hero,id,0) then 0 else 3
		for _=1,2 do
			tick(now+math.max(.75,modules.AbilityConfig.Abilities[id].Cooldown))
			requests+=1
			local success,why=ability.HandleRequest(player,requests,model,id,state.roundId)
			assert(success and calls==requests,hero.."/"..id.." "..why)
			local again,duplicate=ability.HandleRequest(player,requests,model,id,state.roundId)
			assert(not again and duplicate=="Replay" and calls==requests)
		end
	end
end
assert(calls==376)
print("PASS 188 roster commands dispatched twice to their owners, 376 replays denied")
