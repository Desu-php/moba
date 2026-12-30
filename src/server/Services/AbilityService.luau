--!strict
local Metrics=require(script.Parent.SimulationMetrics)
local CombatMetrics = require(script.Parent.CombatMetrics)
-- Network/application boundary. Hero mechanics live in NarutoAbilityService/domain.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Shared = Storage:WaitForChild("Shared")
local Config = require(Shared.Config.AbilityConfig)
local Learning=require(Shared.Abilities.HeroAbilityProgression)
local Progression=require(script.Parent.HeroProgressionService)
local SimpleKit=require(Shared.Abilities.SimpleAbilityKit)
local Extras=require(Shared.Abilities.NarutoExtraCatalog)
local Heroes = require(Shared.Config.HeroConfig)
local Protocol = require(Shared.Game.RoundProtocol)
local Limiter = require(script.Parent.RequestLimiter)
local Teams = require(script.Parent.TeamService)
local Fighters = require(script.Parent.FighterStateService)
local Hitboxes = require(script.Parent.HitboxService)
local Damage = require(script.Parent.DamageService)
local Naruto = require(script.Parent.NarutoAbilityService)
local Itachi=require(script.Parent.ItachiAbilityService)
local Neji=require(script.Parent.NejiAbilityService)
local Zabuza=require(script.Parent.ZabuzaAbilityService)
local Guy=require(script.Parent.GuyAbilityService)
local ItachiDefs=require(Shared.Abilities.ItachiDefinitions)
local Visibility=require(game:GetService("ReplicatedStorage").Shared.Combat.EnemyVisibility)
local Sight=require(Shared.Combat.TeamSight)
local NejiDefs=require(Shared.Abilities.NejiDefinitions)
local ZabuzaDefs=require(Shared.Abilities.ZabuzaDefinitions)
local GuyDefs=require(Shared.Abilities.GuyDefinitions)
local Madara=require(script.Parent.MadaraAbilityService)
local MadaraDefs=require(Shared.Abilities.MadaraDefinitions)
local Obito=require(script.Parent.ObitoAbilityService)
local ObitoDefs=require(Shared.Abilities.ObitoDefinitions)
local Kakashi=require(script.Parent.KakashiAbilityService)
local KakashiDefs=require(Shared.Abilities.KakashiDefinitions)
local Nagato=require(script.Parent.NagatoAbilityService)
local NagatoDefs=require(Shared.Abilities.NagatoDefinitions)
local Sasuke=require(script.Parent.SasukeAbilityService)
local SasukeDefs=require(Shared.Abilities.SasukeDefinitions)
type Session = { bucket: Limiter.Bucket, lastId: number, lastReply: number, reported: number }
local sessions: {[Player]: Session} = {}
local remote: RemoteEvent? = nil
local started = false
local Ability = {}
-- Only restore persistent personal effects. A cast in flight (including
-- summon creation, projectiles, holds or a teleport) cannot be replayed.
local owners: {[string]:any} = {
	Sasuke=Sasuke, Itachi=Itachi, Madara=Madara, Obito=Obito, Kakashi=Kakashi,
	Neji=Neji, Guy=Guy, Zabuza=Zabuza,
}
function Ability.CaptureEffects(player:Player, model:Model):any
	local owner=owners[tostring(player:GetAttribute("HeroId"))]
	return if owner then owner.Capture(player,model) else nil
end
function Ability.ResumeEffects(player:Player, fighter:Fighters.Fighter, saved:any)
	local owner=owners[tostring(player:GetAttribute("HeroId"))]
	if owner and saved then owner.Resume(player,fighter,saved) end
end
local narutoCastClips: {[string]: string} = {
	Gamakichi = "Gamakichi", ChoOdama = "ChoOdama", SageRasenganStrike = "Rasengan",
	RasenRangan = "RasenRangan", RasenKyugan = "RasenKyugan", MiniRasenshuriken = "MiniRasenshuriken",
	KuramaThreeHead = "KuramaThreeHead", KuramaBomb = "KuramaBomb", KuramaHead = "KuramaHeadBomb",
	KCM = "KCM", RikudoHZ = "RikudoHZ", CloneShuriken = "Rasenshuriken",
}
local function sendAll(message: any)
	local match = Teams.GetState(); if not remote or not match or match.phase ~= "InProgress" then return end
	message.roundId = match.roundId; Metrics.calls+=1; remote:FireAllClients(message)
end
-- Check named targets at cast time. Ground casts and subsequent area
-- damage use each spell's own rules, even when aimed into fog.
local function targetRejection(model: Model, selected: Model): string?
	local realm = model:GetAttribute("ObitoRealm")
	if selected:GetAttribute("ObitoPhase") or selected:GetAttribute("ObitoRealm") ~= realm then return "Target" end
	if selected:GetAttribute("TeamId") == model:GetAttribute("TeamId") then return nil end
	if Visibility.hidden(model, selected) then return "Target" end
	if not realm and model:GetAttribute("TeamId") and not Sight.canSpot(model, selected, true) then return "OutOfSight" end
	return nil
end

local function castRejection(model:Model,heroId:string,profile:any,id:string,now:number):string?
	if ((model:GetAttribute("ItemSilenceUntil") or 0) :: number)>now then return "Безмолвие" end
	if ((model:GetAttribute("NejiSilenceUntil") or 0) :: number)>now then return "Stunned" end
	if ((model:GetAttribute("ItachiDisarmUntil") or 0) :: number)>now or model:GetAttribute("SoulHeld") then return "Stunned" end
	if model:GetAttribute("HeroId")~=heroId then return "Unavailable" end
	local hero=Heroes.Heroes[heroId]
	if not hero or not table.find(hero.Abilities,id) or not SimpleKit.allowed(heroId,id,(model:GetAttribute("SusanooForm") or 0) :: number) then return "Unsupported" end
	if not profile or not Learning.unlocked(heroId,id,profile.Level) then return "Unlearned" end
	if model:GetAttribute("ObitoPhase") and id~="ObitoPhase" then return "Busy" end
	return nil
end

local function prepare(fighter:Fighters.Fighter,now:number):string?
	local model=fighter.character
	if not Damage.CanAct(model) or fighter.root.Anchored or not fighter.root:IsDescendantOf(model)
		or fighter.humanoid:GetState()==Enum.HumanoidStateType.Dead or not Hitboxes.IsFiniteCFrame(fighter.root.CFrame) then return "Unavailable" end
	if ((model:GetAttribute("SummonGestureUntil") or 0) :: number)>now or model:GetAttribute("NagatoSheltered") then return "Busy" end
	Fighters.Update(fighter,now)
	return nil
end

local function reveal(model:Model,now:number)
	model:SetAttribute("ForestRevealUntil",now+2)
	if model:GetAttribute("ArenaShield") then model:SetAttribute("ArenaShield",nil) end
end

-- Server-only intent. Even a point or self cast must be motivated by a
-- currently visible enemy. Only the hero service can commit a technique.
function Ability.TryBotCast(bot:any,enemy:Model,id:string,target:any,now:number):boolean
	local model:Model=bot.model
	local fighter=Fighters.Get(model)
	local owner=owners[bot.spec.hero]
	if not workspace:GetAttribute("TrainingSize") or not owner or not fighter or fighter.player
		or model:GetAttribute("TrainingBotId")~=bot.id or not table.find(bot.spec.spells,id)
		or castRejection(model,bot.spec.hero,bot.profile,id,now) or not Damage.CanDamage(model,enemy)
		or targetRejection(model,enemy) or prepare(fighter,now) then return false end
	local ok=owner.TryCast(nil,id,now,target,bot)
	if ok then reveal(model,now) end
	return ok
end

-- Snapshot the aim before a technique can move its target. The hero service
-- still decides whether this cast succeeds and owns any special movement.
local function castDirection(model: Model, origin: Vector3, target: any): Vector3?
	local point: Vector3
	if typeof(target) == "Vector3" then
		point = target
	elseif typeof(target) == "Instance" then
		local selected = target :: Instance
		if selected == model or not selected:IsA("Model") then return nil end
		point = selected:GetPivot().Position
	else
		return nil
	end
	local delta = (point - origin) * Vector3.new(1, 0, 1)
	local length = delta.Magnitude
	return if length > .01 and length < math.huge then delta.Unit else nil
end

function Ability.TryCast(player: Player, ...: any): (boolean,string)
	if player.Parent ~= Players then return false,"Unavailable" end
	local now = workspace:GetServerTimeNow()
	local session = sessions[player]
	if not session then session = {bucket=Limiter.new(Config.Burst,Config.RequestsPerSecond,now),lastId=0,lastReply=0,reported=0}; sessions[player]=session end
	local allowed = Limiter.Consume(session.bucket,now)
	local id,character,abilityId,target = ...
	if typeof(id) ~= "number" or id ~= id or id%1 ~= 0 or id<1 or id>Config.MaxRequestId then return false,"Malformed" end
	local castRoot: BasePart? = nil
	local startFrame: CFrame? = nil
	local aim: Vector3? = nil
	local function result(ok: boolean,reason: string): (boolean,string)
		local match=Teams.GetState()
		if match and match.phase == "InProgress" and allowed and id > session.reported
			and reason ~= "Malformed" and typeof(abilityId) == "string" and #abilityId <= 32
			and player.Character == character and Teams.IsParticipant(player) then
			local hero = Heroes.Heroes[tostring(player:GetAttribute("HeroId"))]
			if hero and table.find(hero.Abilities,abilityId) then
				session.reported = id
				CombatMetrics.cast(player.UserId, match.roundId, now, abilityId, ok, reason)
			end
		end
		local direction: Vector3? = nil
		if ok and reason ~= "Cancelled" and aim and castRoot and startFrame
			and player.Character == character and castRoot:IsDescendantOf(character) and not castRoot.Anchored then
			local current = castRoot.CFrame
			if current.LookVector ~= startFrame.LookVector then
				-- Keep the heading selected by an existing cast or lunge.
				local flat = current.LookVector * Vector3.new(1, 0, 1)
				if flat.Magnitude > .01 then direction = flat.Unit end
			elseif current.Position == startFrame.Position then
				direction = aim
				if current.LookVector:Dot(aim) < .999999 then
					castRoot.CFrame = CFrame.lookAlong(current.Position, aim)
				end
			end
		end
		if remote and (ok or now-session.lastReply>=Config.ReplyInterval) then
			session.lastReply=now; Metrics.calls+=1; remote:FireClient(player,{kind="Result",requestId=id,character=player.Character,roundId=if match then match.roundId else nil,accepted=ok,reason=reason,direction=direction,refreshAt=player.Character and player.Character:GetAttribute("ArenaRefreshAt"),ready=if player:GetAttribute("HeroId")=="Itachi" then Itachi.Ready(player) elseif player:GetAttribute("HeroId")=="Neji" then Neji.Ready(player) elseif player:GetAttribute("HeroId")=="Zabuza" then Zabuza.Ready(player) elseif player:GetAttribute("HeroId")=="Guy" then Guy.Ready(player) elseif player:GetAttribute("HeroId")=="Madara" then Madara.Ready(player) elseif player:GetAttribute("HeroId")=="Obito" then Obito.Ready(player) elseif player:GetAttribute("HeroId")=="Kakashi" then Kakashi.Ready(player) elseif player:GetAttribute("HeroId")=="Nagato" then Nagato.Ready(player) elseif player:GetAttribute("HeroId")=="Sasuke" then Sasuke.Ready(player) else Naruto.Ready(player)})
		end
		if ok and player.Character then reveal(player.Character,now) end
		return ok,reason
	end
	if not allowed then return result(false,"RateLimited") end
	local arity=select("#",...)
 local itachi=if typeof(abilityId)=="string" then ItachiDefs.Spells[abilityId] else nil
 local neji=if typeof(abilityId)=="string" then NejiDefs.Spells[abilityId] else nil
 local zabuza=if typeof(abilityId)=="string" then ZabuzaDefs.Spells[abilityId] else nil
 local guy=if typeof(abilityId)=="string" then GuyDefs.Spells[abilityId] else nil
 local madara=if typeof(abilityId)=="string" and player:GetAttribute("HeroId")=="Madara" then MadaraDefs.Spells[abilityId] else nil
 local obito=if typeof(abilityId)=="string" and player:GetAttribute("HeroId")=="Obito" then ObitoDefs.Spells[abilityId] else nil
 local kakashi=if typeof(abilityId)=="string" then KakashiDefs.Spells[abilityId] else nil
	local extra=if typeof(abilityId)=="string" then Extras[abilityId] else nil
	if (arity~=3 and arity~=4) or (arity==4 and not (itachi and itachi.target~="Self") and not (zabuza and zabuza.target~="Self") and not (neji and neji.target~="Self") and not (guy and guy.target~="Self") and not (madara and madara.target~="Self") and not (obito and obito.target~="Self") and not (kakashi and kakashi.target~="Self") and not (typeof(abilityId)=="string" and NagatoDefs.Spells[abilityId] and NagatoDefs.Spells[abilityId].target~="Self") and not (extra and extra.target~="Self") and abilityId~="KuramaBomb" and abilityId~="ChoOdama" and abilityId~="SageRasenganStrike" and abilityId~="RasenRangan" and abilityId~="RasenshurikenThrow" and abilityId~="RikudoHY" and abilityId~="RikudoHZ" and abilityId~="KcmDash" and abilityId~="CloneCommand" and abilityId~="ShadowClones" and abilityId~="GamakichiOil" and abilityId~="GamakichiChop" and not (typeof(abilityId)=="string" and SasukeDefs.Spells[abilityId] and SasukeDefs.Spells[abilityId].target~="Self"))
		or typeof(character)~="Instance"
		or typeof(abilityId)~="string" or #abilityId>32 or not Config.Abilities[abilityId] then return result(false,"Malformed") end
	local instance=character :: Instance
	if not instance:IsA("Model") or instance~=player.Character then return result(false,"Malformed") end
	local model=instance :: Model
	-- Consume a valid intent before evaluating temporary target protection.
	-- Replaying a rejection after the Arena shield expires must not start a cast.
	if id<=session.lastId then return result(false,"Replay") end
	session.lastId=id
	if model:GetAttribute("Arena") and typeof(target)=="Instance" then
		local selected = target :: Instance
		if selected:IsA("Model") and selected~=model and ((selected:GetAttribute("ArenaShield") or 0) :: number)>now then
			return result(false,"Target")
		end
	end
	local rejection=castRejection(model,tostring(player:GetAttribute("HeroId")),Progression.Get(player),abilityId,now)
	if rejection then return result(false,rejection) end
	if typeof(target)=="Instance" and abilityId~="ObitoTravel" then
		local selected=target :: Instance
		if selected:IsA("Model") then
			local reason = targetRejection(model, selected)
			if reason then return result(false, reason) end
		end
	end
	local match=Teams.GetState(); local fighter=Fighters.GetOrCreate(model)
	if not match or match.phase~="InProgress" or not Teams.IsParticipant(player) or not fighter
		or player:GetAttribute("Eliminated")==true then return result(false,"Unavailable") end
	local unavailable=prepare(fighter,now)
	if unavailable then return result(false,unavailable) end
	-- Travel uses its own entry orientation, even when the destination is an enemy.
	if target ~= nil and abilityId ~= "ObitoTravel" then
		castRoot = fighter.root
		startFrame = fighter.root.CFrame
		aim = castDirection(model, fighter.root.Position, target)
	end
	if itachi then return result(Itachi.TryCast(player,abilityId,now,target)) end
	if neji then return result(Neji.TryCast(player,abilityId,now,target)) end
	if zabuza then return result(Zabuza.TryCast(player,abilityId,now,target)) end
	if guy then return result(Guy.TryCast(player,abilityId,now,target)) end
	if madara then return result(Madara.TryCast(player,abilityId,now,target)) end
	if obito then return result(Obito.TryCast(player,abilityId,now,target)) end
	if kakashi then return result(Kakashi.TryCast(player,abilityId,now,target)) end
	if NagatoDefs.Spells[abilityId] then return result(Nagato.TryCast(player,abilityId,now,target)) end
	if SasukeDefs.Spells[abilityId] then return result(Sasuke.TryCast(player,abilityId,id,now,target)) end
	if not Naruto.IsAbility(abilityId) then return result(false,"Unsupported") end
	local ok, reason = Naruto.TryCast(player,abilityId,id,now,target)
	local clip = narutoCastClips[abilityId]
	if ok and clip then
		sendAll({kind="HeroCastAudio", character=model, clip=clip})
	elseif ok and abilityId~="ShadowClones" and abilityId~="RasenshurikenThrow" and abilityId~="CloneCommand" and abilityId~="MeditationToggle" and abilityId~="MeditationRecall" then
		sendAll({kind="HeroCastSound", character=model, id=abilityId})
	end
	return result(ok, reason)
end
function Ability.HandleRequest(player: Player,...: any): (boolean,string)
	local args=table.pack(...); local match=Teams.GetState()
	if not match or not Protocol.accepts(match.roundId,args[args.n]) then return false,"StaleRound" end
	return Ability.TryCast(player,table.unpack(args,1,args.n-1))
end
-- Server only. Leave active casts, resources and autonomous summon attacks alone.
function Ability.ResetCooldowns(player: Player)
 local model=player.Character
 if not model then return end
 local hero=player:GetAttribute("HeroId")
 if hero=="OrangeNinja" then Naruto.ResetCooldowns(player)
 elseif hero=="Sasuke" then table.clear(Sasuke.Ready(player))
 elseif hero=="Nagato" then player:SetAttribute("NarakaRebirthReady",0) end
 for name,value in model:GetAttributes() do
  if string.sub(name,1,6)=="Ready_" and value~=0
   and name~="Ready_GamakichiOil" and name~="Ready_GamakichiChop"
   and name~="Ready_AodaBind" and name~="Ready_AodaGuardSelf" then
   model:SetAttribute(name,0)
  end
 end
end

function Ability.Reset()
	table.clear(sessions)
	Itachi.Reset();Neji.Reset();Zabuza.Reset();Guy.Reset();Naruto.Reset();Sasuke.Reset();Nagato.Reset();Kakashi.Reset();Obito.Reset();Madara.Reset()
end
-- The HUD can first open a spell book halfway through a shared or rank-dependent
-- cooldown. Record the window when the authoritative deadline changes.
type Windows = {[string]: {finish: number, start: number}}
local cooldowns: {[Player]: Windows} = {}
function Ability.ResumeCooldowns(player: Player, model: Model, saved: {[string]:number})
	local windows = cooldowns[player]
	if not windows then return end
	for name, finish in saved do
		if name:sub(1,6) ~= "Ready_" then continue end
		local id = name:sub(7)
		local start = saved["CooldownStart_"..id] or workspace:GetServerTimeNow()
		windows[id] = {finish=finish,start=start}
		model:SetAttribute("CooldownStart_"..id,start)
		model:SetAttribute(name,finish)
	end
end
local function watchCooldowns(player: Player)
	local windows: Windows = {}
	cooldowns[player] = windows
	local round: number? = nil
	local connection: RBXScriptConnection? = nil
	local function bind(model: Model)
		if connection then connection:Disconnect() end
		local match = Teams.GetState()
		local epoch = if match then match.roundId else nil
		if epoch ~= round then
			table.clear(windows)
			round = epoch
		end
		-- Naruto's per-player ability states publish their own deadlines on spawn.
		if match and match.phase=="InProgress" and player:GetAttribute("HeroId")~="OrangeNinja" then
			local now = workspace:GetServerTimeNow()
			for id,window in windows do
				if window.finish>now then
					model:SetAttribute("Ready_"..id, window.finish)
					model:SetAttribute("CooldownStart_"..id, window.start)
				end
			end
		end
		local function changed(name: string)
			if CombatMetrics.forms[name] and player.Character == model then
				CombatMetrics.form(player.UserId, model:GetAttribute("RoundId") :: number?, name, model:GetAttribute(name))
			end
			if name:sub(1,6)~="Ready_" then return end
			local id=name:sub(7)
			local finish=model:GetAttribute(name)
			local now=workspace:GetServerTimeNow()
			if typeof(finish)~="number" or finish<=now then
				windows[id]=nil
				return
			end
			local window=windows[id]
			if not window or window.finish~=finish then
				window={finish=finish,start=now}
				windows[id]=window
			end
			model:SetAttribute("CooldownStart_"..id,window.start)
		end
		connection=model.AttributeChanged:Connect(changed)
		for name in model:GetAttributes() do changed(name) end
	end
	player.CharacterAdded:Connect(bind)
	player.CharacterRemoving:Connect(function()
		if connection then connection:Disconnect(); connection=nil end
	end)
	if player.Character then bind(player.Character) end
end
function Ability.Start()
	if started then return end; started=true
	CombatMetrics.configure(Config.Abilities, require(Shared.Config.ItemConfig))
	Players.PlayerAdded:Connect(watchCooldowns)
	for _,p in Players:GetPlayers() do watchCooldowns(p) end
	Naruto.Start(); Naruto.Visual.Event:Connect(sendAll)
 Itachi.Start();Itachi.Visual.Event:Connect(sendAll)
 Neji.Start();Neji.Visual.Event:Connect(sendAll)
 Zabuza.Start();Zabuza.Visual.Event:Connect(sendAll)
 Guy.Start();Guy.Visual.Event:Connect(sendAll)
 Madara.Start();Madara.Visual.Event:Connect(sendAll)
 Obito.Start();Obito.Visual.Event:Connect(sendAll)
 Kakashi.Start();Kakashi.Visual.Event:Connect(sendAll)
 Nagato.Start();Nagato.Visual.Event:Connect(sendAll)
 Sasuke.Start();Sasuke.Visual.Event:Connect(sendAll)
	local event=Instance.new("RemoteEvent"); event.Name="HeroAbility"; event.Parent=Storage; remote=event
	-- Only the attacker gets hit confirmation, sound and camera feedback.
	Damage.Applied.Event:Connect(function(source: Model, target: Model, amount: number, round: number?, kind: string?, _critical: boolean?, criticalAmount: number?)
		local owner = Players:GetPlayerFromCharacter(source)
		-- Direct weapon contacts already carry the exact hit point in Combat.Hit.
		local melee = if owner and kind == "Attack" and target:GetAttribute("EntityKind") ~= "WatchBell" then true else nil
		local ownerId = source:GetAttribute("SummonOwner")
		if not owner and typeof(ownerId) == "number" then owner = Players:GetPlayerByUserId(ownerId) end
		local match = Teams.GetState()
		if not owner or owner.Parent ~= Players or not target.Parent or not match or match.phase ~= "InProgress" or round ~= match.roundId then return end
		local position = target:GetPivot().Position
		Metrics.calls+=1; event:FireClient(owner, { kind="DamageFeedback", source=source, target=target,
			position=position, amount=amount, roundId=round, criticalAmount=criticalAmount, melee=melee })
		if not criticalAmount then return end
		-- Nearby viewers get just the number, without revealing the attacker's position.
		for _, player in Players:GetPlayers() do
			local viewer = player.Character
			if player == owner or not viewer or not Teams.IsParticipant(player) then continue end
			if viewer:GetAttribute("ObitoRealm") ~= target:GetAttribute("ObitoRealm")
				or Visibility.hidden(viewer,target) or (viewer:GetPivot().Position-position).Magnitude > 125 then continue end
			Metrics.calls+=1
			event:FireClient(player, { kind="DamageFeedback", target=target, position=position,
				roundId=round, criticalAmount=criticalAmount })
		end
	end)
	event.OnServerEvent:Connect(function(player,...: any) Ability.HandleRequest(player,...) end)
	Players.PlayerRemoving:Connect(function(player) sessions[player]=nil;cooldowns[player]=nil end)
	game:GetService("RunService").Heartbeat:Connect(function()
		debug.profilebegin("Combat.Abilities")
		local now=workspace:GetServerTimeNow()
		Naruto.Update(now)
		Sasuke.Update(now)
		debug.profileend()
	end)
end
return Ability
