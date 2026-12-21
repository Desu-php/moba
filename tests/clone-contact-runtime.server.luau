--!nocheck
-- Fresh solo Studio Play, either map, OrangeNinja, InProgress. No commands or hero input.
-- Use the production factories with private cast state, as in NpcLoad.server.luau.
local Run = game:GetService("RunService")
assert(Run:IsStudio() and Run:IsServer() and #game.Players:GetPlayers() == 1)
local S = game.ServerScriptService.Server.Services
local Shared = game.ReplicatedStorage.Shared
local Summons, Toad = require(S.NarutoSummonService), require(S.GamakichiService)
local Strike, Damage = require(S.NpcStrike), require(S.DamageService)
local Fighters, Teams = require(S.FighterStateService), require(S.TeamService)
local State, Gama = require(Shared.Abilities.CloneState), require(Shared.Abilities.GamakichiState)
local rules = State.configure(require(Shared.Abilities.NarutoDefinitions).Clones)
local rig = require(Shared.Combat.RigJoints)
local match = assert(require(S.MatchService).GetState())
local player = game.Players:GetPlayers()[1]
local hero = assert(player.Character)
assert(match.phase == "InProgress" and player:GetAttribute("HeroId") == "OrangeNinja")
assert(Summons.GetCount() == 0 and not Toad.Get(player), "start with no active summons")
local home = hero:GetPivot()
local slab = Instance.new("Part")
slab.Name, slab.Anchored = "ContactFloor", true
slab.Size, slab.Position = Vector3.new(200,1,140), Vector3.new(0,149,0)
slab.Parent = workspace
local count, targets, connection = 0, {}, nil
local function now() return workspace:GetServerTimeNow() end
local function check(condition, label)
	assert(condition, label)
	count += 1
	workspace:SetAttribute("CloneContactChecks", count)
end
local function waitFor(fn, seconds, label)
	local untilAt = now() + seconds
	repeat Run.Heartbeat:Wait() until fn() or now() >= untilAt
	assert(fn(), "timeout: " .. label)
end
local function enemy(name, position)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("EntityKind","Minion")
	model:SetAttribute("RoundId",match.roundId)
	local root = Instance.new("Part")
	root.Name, root.Anchored, root.CanCollide = "HumanoidRootPart", true, false
	root.Size, root.Position, root.Parent = Vector3.new(2,4,2), position, model
	local hp = Instance.new("Humanoid")
	hp.RequiresNeck, hp.MaxHealth = false, 10000
	hp.Health = hp.MaxHealth
	hp.Parent = model
	model.PrimaryPart = root
	Teams.RegisterNeutral(model)
	model.Parent = workspace
	Fighters.GetOrCreate(model)
	targets[model] = true
	return model
end
local function retire(model)
	targets[model] = nil
	Teams.RemoveNeutral(model)
	Fighters.Remove(model)
	model:Destroy()
end
local function spawn(form)
	if form == "Gamakichi" then
		local state = Gama.new()
		local cast = assert(Gama.request(state, now(), 1, 6, 1000))
		assert(Toad.Spawn(player, hero, state, cast, {}))
		waitFor(function() return Toad.Get(player) end, 4, "Gamakichi")
		local r = Toad.Get(player)
		-- Exercise the basic swing in isolation from the two automatic spells.
		r.spells.oilReady, r.spells.chopReady = now()+30, now()+30
		r.autoTarget, r.nextScan = nil, 0
		return r, Gama.Policy.DamagePoint, 1, 100/16 + (r.root.Size.X+2)/2
	end
	local state = State.new(tostring(player.UserId), match.roundId, 1)
	local burst = assert(rules.begin(state, now(), 1, 1, 0))
	waitFor(function() return now() >= burst.nextAt end, 1, "clone burst")
	local clone = assert(rules.spawnOne(state, burst, now(), true, form == "Rasengan"))
	-- The disconnected R15 source selects the form without changing the owner's abilities.
	local source = Instance.new("Model")
	rig.copyBody(hero, source)
	local hp = Instance.new("Humanoid")
	hp.RequiresNeck, hp.HipHeight = false, hero.Humanoid.HipHeight
	hp.Parent = source
	for _,key in {"HeroId","TeamId","RoundId","ObitoRealm"} do source:SetAttribute(key,hero:GetAttribute(key)) end
	source:SetAttribute("KcmActive",form=="KCM")
	source:SetAttribute("KuramaActive",form=="Kurama")
	source:SetAttribute("CombatProfileId",if form=="Kurama" then "Kurama" elseif form=="KCM" then "NarutoKcm" else "OrangeNinja")
	local model = assert(Summons.Spawn(player, source, state, clone, {}))
	source:Destroy()
	local r = assert(Summons.GetAll()[model])
	check(r.form == (if form=="Rasengan" then "Normal" else form), "wrong clone form")
	local reach = math.max(2.75, r.reach + (r.root.Size.X+2)/2)
	if form=="Kurama" then return r, r.interval*.4, r.interval*.85, reach end
	return r, .1, if form=="Rasengan" then .5 else .28, reach
end
local function exercise(form)
	script:SetAttribute("Stage",form)
	local r, windup, duration, reach = spawn(form)
	local model, root = r.model, r.root
	local origin = hero.HumanoidRootPart.Position + Vector3.xAxis*8
	model:PivotTo(CFrame.lookAlong(origin,-Vector3.xAxis))
	local ground = math.max(r.humanoid.HipHeight + root.Size.Y/2, math.max(4,root.Size.Y)/2 + .05)
	local point = Vector3.new(origin.X + reach + 6, slab.Position.Y + .5 + ground, origin.Z)
	local victim = enemy("Runner", point)
	local hits, spell, dealt, hitAt = 0, 0, 0, nil
	connection = Damage.Applied.Event:Connect(function(source, target, amount, _, kind)
		if target ~= victim then return end
		if source == model and kind == "Attack" then
			hits += 1
			dealt += amount
			hitAt = now()
		elseif source == hero then spell += amount end
	end)
	waitFor(function() return Strike.busy(model) end, 6, form.." autonomous approach")
	local start, feet = assert(model:GetAttribute("SummonSwingAt")), root.Position
	local forward = ((point-feet)*Vector3.new(1,0,1)).Unit
	check((feet-origin).Magnitude>1 and root.CFrame.LookVector:Dot(forward)>.97, form.." approach and turn")
	check(victim.Humanoid.Health==10000, form.." damage before windup")
	local other = enemy("Bystander", feet + Vector3.zAxis*(if form=="Normal" then 14 else 4))
	local drift, frames = 0, 0
	repeat
		local elapsed = now()-start
		if form~="Rasengan" then
			victim:PivotTo(CFrame.new(point + forward*(math.min(elapsed,windup)*victim.Humanoid.WalkSpeed)))
		end
		drift = math.max(drift, ((root.Position-feet)*Vector3.new(1,0,1)).Magnitude)
		if hitAt then frames += 1 end
		assert(elapsed < duration+1, "stuck after contact")
		Run.Heartbeat:Wait()
	until not Strike.busy(model)
	local release = now()-start
	local gap = (victim.PrimaryPart.Position-feet).Magnitude
	check(hits==1 and hitAt-start>=windup-.005 and hitAt-start<windup+.16, form.." single timed contact")
	check(drift<.06 and frames>0 and release>=duration-.005 and release<duration+.16, form.." planted through recovery")
	check(other.Humanoid.Health==10000, form.." transferred or duplicated hit")
	if form=="Gamakichi" then
		check(math.abs(dealt-r.cast.profile.rawDamage)<.02, "toad attack amount")
	else
		local low = (r.attackDamage+r.attackDice)*r.clone.outgoingMultiplier
		local high = (r.attackDamage+r.attackDice*r.attackSides)*r.clone.outgoingMultiplier
		check(dealt>=low-.02 and dealt<=high+.02, form.." clone damage range")
	end
	if form=="Rasengan" then
		check(spell>0 and not r.clone.hasPayload and not model:GetAttribute("RasenganHeld"), "one payload plus normal attack")
	else
		check(gap>reach and spell==0, form.." target did not escape attack volume")
	end
	script:SetAttribute(form,string.format("hit=%.3f release=%.3f drift=%.3f gap=%.2f reach=%.2f damage=%.2f spell=%.2f",
		hitAt-start,release,drift,gap,reach,dealt,spell))
	connection:Disconnect()
	connection=nil
	retire(victim)
	if form=="Normal" or form=="Gamakichi" then
		waitFor(function() return other.Humanoid.Health<10000 end, 5, form.." retarget")
		check(model:GetAttribute("SummonTarget")=="Bystander", form.." next target selected")
	end
	if form=="Gamakichi" then Toad.Remove(player) else Summons.Remove(model) end
	check(not Strike.busy(model), form.." stale lock on removal")
	retire(other)
end
local ok, err = xpcall(function()
	hero:PivotTo(CFrame.new(0,153,0))
	task.wait(.7)
	for _,form in {"Normal","KCM","Kurama","Rasengan","Gamakichi"} do exercise(form) end
end, debug.traceback)
if connection then connection:Disconnect() end
for target in targets do retire(target) end
Summons.ClearOwner(player)
Toad.Remove(player)
hero:PivotTo(home)
slab:Destroy()
workspace:SetAttribute("CloneContactError",if ok then nil else tostring(err))
workspace:SetAttribute("CloneContactStatus",if ok then "PASS" else "FAIL")
assert(ok,err)
script:SetAttribute("Completed",true)
print("PASS autonomous clone and Gamakichi contact",count)
