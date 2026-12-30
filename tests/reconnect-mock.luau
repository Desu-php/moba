--!nocheck
-- tests/run-reconnect.ps1 injects the four production adapters below.
-- Only engine signals, avatars, progression consumers and the clock are faked.
local loot = require("../src/shared/Game/ArenaLoot")
local Shared = {
	Config = {
		ProgressionConfig = require("../src/shared/Config/ProgressionConfig"),
		ItemConfig = require("../src/shared/Config/ItemConfig"),
	},
	Game = {
		MatchRoster = require("../src/shared/Game/MatchRoster"),
		ProgressionRules = require("../src/shared/Game/ProgressionRules"),
		ReconnectRules = require("../src/shared/Game/ReconnectRules"),
		EquipmentRules = require("../src/shared/Game/EquipmentRules"),
		ShopZone = {contains=function() return true end},
		RoundProtocol = require("../src/shared/Game/RoundProtocol"),
	},
	Abilities = {
		NarutoResources = require("../src/shared/Abilities/NarutoResources"),
		HeroAbilityProgression = require("../src/shared/Abilities/HeroAbilityProgression"),
		SageState = {}, NarutoKuramaState = {},
	},
}
local mode, match, now = "SingleLane", "first", 100
local active = {phase="InProgress", roundId=1, startedAt=10}
local roster = {members={}}
local services = {
	CombatMetrics = require("../src/server/Services/CombatMetrics"),
	RequestLimiter = require("../src/server/Services/RequestLimiter"),
	SimulationMetrics = {calls=0},
	TeamService = {
		Snapshot=function() return nil end,
		Roster=function() return roster end,
		GetState=function() return active end, MatchMode=function() return mode end,
		IsParticipant=function(p) return not p.spectator end, IsActive=function() return true end,
	},
	GameModeService = {Layout=function() return {id=mode} end},
	RejoinDirectory = {id=function() return match end},
	CharacterStatsService = {RecalculateStats=function() end, Equipment=function(m) return m.equipped end},
	HitboxService = {IsFiniteCFrame=function() return true end},
	FighterStateService = {
		GetAll=function() return {} end,
		GetOrCreate=function(m) return m.fighter end,
		Capture=function(m) return {stunUntil=m.attributes.CombatStunUntil} end,
		Resume=function(f,s) f.stunUntil=s.stunUntil end,
		RefreshWalkSpeed=function() end,
	},
	EquipmentEffects = {capture=function() return {shield=55} end, resume=function(m,s) m.shield=s.shield end},
	NarutoAbilityService = {
		Get=function(p) return p.session end,
		Ready=function(p) return p.session.ready or {} end,
		Resume=function(p,windows,sage) p.session.ready=windows; p.session.sage.active=sage end,
	},
	AbilityService = {
		ResumeCooldowns=function(_,m,saved) for key, value in saved do m:SetAttribute(key,value) end end,
		CaptureEffects=function(_,m) return {eye=m.attributes.NejiEye} end,
		ResumeEffects=function(_,f,s) f.eye=s.eye end,
	},
	NarutoKuramaService = {Capture=function() return nil end,Resume=function() end},
}
-- VALLEY_CONFIG
local require = function(module) return assert(module) end
local script = {Parent=services}
local warn = error
local function signal()
	local callbacks = {}
	return {
		Connect=function(_,cb)
			local entry = {fn=cb}
			table.insert(callbacks,entry)
			return {Disconnect=function() entry.fn=nil end}
		end,
		Fire=function(_,...)
			for _,entry in callbacks do if entry.fn then entry.fn(...) end end
		end,
	}
end
local function object(attrs)
	local obj = {attributes=attrs or {}}
	function obj:SetAttribute(k,v) self.attributes[k]=v end
	function obj:GetAttribute(k) return self.attributes[k] end
	function obj:GetAttributes() return table.clone(self.attributes) end
	function obj:GetAttributeChangedSignal() return signal() end
	function obj:Destroy() self.Parent=nil end
	return obj
end
local Instance = {new=function(kind)
	local item = object()
	if kind=="BindableEvent" then
		item.Event=signal()
		function item:Fire(...) self.Event:Fire(...) end
	elseif kind=="RemoteEvent" then
		function item:FireAllClients() end
	end
	return item
end}
local Players={PlayerAdded=signal(), PlayerRemoving=signal(), GetPlayers=function() return {} end}
local Storage={Shared=Shared, WaitForChild=function(t,key) return t[key] end}
local game={ReplicatedStorage=Storage,Players=Players,GetService=function(t,key) return t[key] end}
local workspace={GetServerTimeNow=function() return now end,FallenPartsDestroyHeight=-500}
local queue={}
local task={defer=function(cb,...)
	local args=table.pack(...)
	table.insert(queue,function() cb(table.unpack(args,1,args.n)) end)
end}

-- VALLEY_SERVICES
local Economy = (function()
-- MODULE EconomyService
end)()
services.EconomyService=Economy
local Progression = (function()
-- MODULE HeroProgressionService
end)()
services.HeroProgressionService=Progression
local Shop = (function()
-- MODULE ItemShopService
end)()
local drops=0
services.ArenaService={
	leave=function(p)
		local profile=Progression.Get(p)
		if profile.Owned.Mirror then
			drops+=1
			assert(loot.change(profile,"Mirror",nil,nil)==215)
		end
	end,
	restore=function() end,
}
local Resume = (function()
-- MODULE ReconnectState
end)()
-- VALLEY_END
local ticket
Resume.start()
-- Deliberately dispatch progression cleanup first, as Studio can do.
Progression.Start()
Players.PlayerRemoving:Connect(function(p) ticket=assert(Resume.capture(p,active.roundId,now+60)) end)
local function join(user)
	roster.members[user]={connected=true,teamId="Blue"}
	local p=object({TeamId="Blue", RoundId=active.roundId, HeroId="Neji"})
	p.UserId=user
	p.DisplayName="Hero"
	p.Parent=Players
	p.CharacterRemoving=signal()
	p.CharacterAdded=signal()
	Players.PlayerAdded:Fire(p)
	return p
end
local function spawn(p,hp,mana)
	local m=object({RoundId=active.roundId, ArenaShield=if mode=="Arena" then now+2 else nil})
	m.frame={Y=7,Position=12}
	m.hp={Health=hp, MaxHealth=1000}
	m.fighter={humanoid=m.hp}
	m.equipped=true
	function m:FindFirstChildOfClass() return self.hp end
	function m:FindFirstChild() return {Position=15,IsA=function(_,name) return name=="BasePart" end} end
	function m:IsDescendantOf() return true end
	function m:GetPivot() return self.frame end
	function m:PivotTo(frame) self.frame=frame end
	p.session={character=m,pool={mana=mana,maximum=500},sage={}}
	p.Character=m
	p.CharacterAdded:Fire(m)
	p:SetAttribute("HeroSpawnReady",true)
	return m
end
local function leave(p,removeFirst)
	if removeFirst then
		p.CharacterRemoving:Fire(p.Character)
		p.Character=nil
	end
	Players.PlayerRemoving:Fire(p)
	p.Parent=nil
	for _,cb in queue do cb() end
	table.clear(queue)
	assert(not Progression.Get(p) and Economy.GetGold(p)==0)
	return ticket
end

-- EQUIPMENT_END
local initial=join(9)
initial:SetAttribute("PreviousFilter","Any")
local body=spawn(initial,320,100)
Progression.AddXP(initial,370)
Progression.Increment(initial,"TotalKills")
Progression.Increment(initial,"Assists")
body:SetAttribute("Ready_NejiPalm",150)
body:SetAttribute("NejiEye",true)
body:SetAttribute("CombatStunUntil",108)
body:SetAttribute("WoundedUntil",127)
body:SetAttribute("ForestRevealUntil",103)
assert(Shop.HandleRequest(initial,1,"IronBlade",1))
assert(not Shop.HandleRequest(initial,1,"IronBlade",1))
local saved=leave(initial,true)
assert(saved.gold==25 and saved.profile.Owned.IronBlade)
local successor=join(9)
now=104
assert(not Resume.restore(join(23),saved,1))
assert(not Resume.restore(successor,saved,2))
successor:SetAttribute("TeamId","Red")
assert(not Resume.restore(successor,saved,1))
successor:SetAttribute("TeamId","Blue")
match="wrong"
assert(not Resume.restore(successor,saved,1))
match="first"
successor.spectator=true
assert(not Resume.restore(successor,saved,1))
successor.spectator=false
assert(Resume.restore(successor,saved,1))
assert(successor:GetAttribute("PreviousFilter")=="Any")
assert(not Resume.restore(successor,saved,1))
local restored=spawn(successor,1000,500)
assert(restored.attributes.CombatDisabled)
restored.equipped=nil
Resume.update()
assert(restored.attributes.CombatDisabled)
restored.equipped=true
Resume.update()
assert(restored.hp.Health==320 and successor.session.pool.mana==100 and not restored.attributes.CombatDisabled)
assert(restored.attributes.Ready_NejiPalm==150 and restored.fighter.stunUntil==108 and restored.fighter.eye)
assert(restored.attributes.WoundedUntil==127 and not restored.attributes.ForestRevealUntil and restored.shield==55)
local profile=Progression.Get(successor)
assert(profile.Level==3 and profile.CurrentXP==120 and profile.TotalKills==1 and profile.Assists==1)
assert(Economy.GetGold(successor)==25 and profile.Owned.IronBlade and not Shop.HandleRequest(successor,1,"IronBlade",1))
restored.hp.Health=61
Resume.update()
assert(restored.hp.Health==61)
print("PASS purchase, repeated request, profile, HP, chakra, cooldowns, effects, identity and epoch")

restored.hp.Health=0
successor:SetAttribute("RespawnAt",111)
local dead=leave(successor,false)
assert(dead.respawnAt==111)
local again=join(9)
assert(Resume.restore(again,dead,1))
local repeated=leave(again,false)
assert(repeated.respawnAt==111 and repeated.life.health==0 and repeated.gold==25)
now=112
local nextLife=join(9)
assert(Resume.restore(nextLife,repeated,1))
local respawn=spawn(nextLife,1000,500)
Resume.update()
assert(respawn.hp.Health==1000 and respawn.attributes.Ready_NejiPalm==150 and not respawn.attributes.WoundedUntil)
print("PASS death, second disconnect before spawn, expired respawn, surviving cooldown")

-- PlayerRemoving can arrive after both Parent and Character have been cleared.
-- The last observed rig belongs only to this Player and this life.
respawn.hp.Health=211
respawn:SetAttribute("Ready_NejiSpin",190)
nextLife.session.pool.mana=0
nextLife.Character=nil
nextLife.Parent=nil
local detached=leave(nextLife,false)
assert(detached.life.health==211 and detached.life.mana==0 and detached.life.windows.Ready_NejiSpin==190)
local chained=join(9)
assert(Resume.restore(chained,detached,1))
local loading=spawn(chained,1000,500)
assert(loading:GetAttribute("Restoring"))
local retry=leave(chained,true)
assert(retry.life.health==211 and retry.life.mana==0 and retry.life.windows.Ready_NejiSpin==190)
now=retry.expiresAt
assert(not Resume.restore(join(9),retry,1) and not retry.consumed)
print("PASS detached rig, interruption during restore and server snapshot expiry")

Resume.reset()
mode="Arena"; match="next"; active.roundId=2; now=200
local entrant=join(15)
local fighter=spawn(entrant,170,0)
local arenaProfile=Progression.Get(entrant)
assert(arenaProfile.Level==30 and not arenaProfile.Owned.IronBlade)
loot.change(arenaProfile,nil,"Mirror",215)
fighter:SetAttribute("ArenaShield",nil)
fighter:SetAttribute("ArenaBuff",2)
fighter:SetAttribute("ArenaBuffUntil",213)
fighter:SetAttribute("MirrorUntil",211)
local duel=leave(entrant,false)
assert(drops==1 and not duel.profile.Owned.Mirror and not duel.profile.ReadyAt.Mirror)
now=205
local returned=join(15)
assert(Resume.restore(returned,duel,2))
local live=spawn(returned,1000,500)
Resume.update()
assert(live.hp.Health==170 and returned.session.pool.mana==0 and not live.attributes.ArenaShield)
assert(live.attributes.ArenaBuff==2 and live.attributes.ArenaBuffUntil==213 and not live.attributes.MirrorUntil)
assert(not Progression.Get(returned).Owned.Mirror)
print("PASS single artifact drop, no free protection/health/mana, timed arena buff")

local last=leave(returned,false)
local same=join(15)
assert(Resume.restore(same,last,2))
Resume.reset()
match="third"; mode="SingleLane"; active.roundId=3
Progression.ResetPlayer(same)
local fresh=spawn(same,1000,500)
Resume.update()
assert(Progression.Get(same).Level==1 and Economy.GetGold(same)==100 and fresh.hp.Health==1000)
assert(not fresh.attributes.ArenaBuff and not fresh.attributes.CombatDisabled and drops==1)
print("PASS reset during pending restore, no old resources or effects")

local ninja=join(18)
ninja:SetAttribute("HeroId","OrangeNinja")
local glowing=spawn(ninja,254,106)
ninja.session.ready={KCM=now+21}
glowing:SetAttribute("KcmActive",true)
glowing:SetAttribute("GuySlowUntil",now+12)
glowing:SetAttribute("GuySlowFactor",.4)
glowing:SetAttribute("WebUntil",now+4)
local paused=leave(ninja,true)
now+=6
local newNinja=join(18)
newNinja:SetAttribute("HeroId","OrangeNinja")
assert(Resume.restore(newNinja,paused,3))
local rig=spawn(newNinja,1000,500)
Resume.update()
assert(rig.attributes.ResumeKcm and rig.attributes.Ready_KCM==now+15)
assert(rig.hp.Health==254 and newNinja.session.pool.mana==106)
assert(not rig.attributes.WebUntil and rig.attributes.GuySlowFactor==.4 and rig.fighter.resumedEffects.GuySlowUntil==now+6)
rig.hp.Health=0
local defeated=leave(newNinja,false)
now=assert(defeated.respawnAt)+1
local revived=join(18)
revived:SetAttribute("HeroId","OrangeNinja")
assert(Resume.restore(revived,defeated,3))
local alive=spawn(revived,1000,500)
Resume.update()
assert(not alive.attributes.ResumeKcm and not alive.attributes.GuySlowFactor)
print("PASS active KCM, movement modifiers, elapsed deadlines and no mode revival on death")
