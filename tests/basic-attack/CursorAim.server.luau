--!strict
-- Run as a temporary server Script during Studio Play. No player, input or timing dependencies.
assert(game:GetService("RunService"):IsStudio())
local Shared = game:GetService("ReplicatedStorage").Shared
local Protocol = require(Shared.Combat.CombatProtocol)
local Query = require(Shared.Combat.MeleeQuery)
local profiles = require(Shared.Config.CombatConfig).Profiles
local scene = Instance.new("Folder")
scene.Name = "CursorAimTest"
scene.Parent = workspace
local function unit(kind: string, position: Vector3): (Model, BasePart, Humanoid)
	local model = Instance.new("Model")
	model:SetAttribute("EntityKind", kind)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Anchored = true
	root.Size = Vector3.new(1, 2, 1)
	root.Position = position
	root.Parent = model
	local hp = Instance.new("Humanoid")
	hp.RequiresNeck = false
	hp.Parent = model
	model.Parent = scene
	return model, root, hp
end
local function test()
	local at = Vector3.new(0, 500, 0)
	local attacker, root = unit("Hero", at)
	local hero, heroBody, heroHp = unit("Hero", at + Vector3.xAxis * 3)
	local creep, body, creepHp = unit("Minion", at + Vector3.new(4, 0, 1))
	local heading = Vector3.xAxis
	for _, invalid in {Vector3.zero, Vector3.yAxis, Vector3.xAxis * 2, Vector3.new(0/0, 0, 1), Vector3.new(math.huge, 0, 0)} do
		assert(not Protocol.decodeAim(invalid, "Press", nil), "reject invalid heading")
	end
	assert(not Protocol.decodeAim(CFrame.new(), "Press", nil), "reject position supplied as heading")
	assert(not Protocol.decodeAim(heading, "Attack", nil), "reject unknown mode")
	assert(not Protocol.decodeAim(heading, "Pin", nil), "pin requires a model")
	assert(not Protocol.decodeAim(heading, "Auto", nil), "automatic strikes require a model")
	assert(not Protocol.decodeAim(heading, "Press", body), "reject part as target")
	assert(not Protocol.decodeAim(heading, "Hold", {damage=900}), "reject table as target")
	for _, mode in {"Press", "Hold", "Heroes", "HoldHeroes", "Pin", "Auto"} do
		local aim = assert(Protocol.decodeAim(heading, mode, hero))
		assert(aim.heading == heading and aim.mode == mode and aim.target == hero)
	end
	local origin = CFrame.lookAlong(root.Position, heading)
	local function pick(cursor: Model?, heroesOnly: boolean?, long: boolean?): (Humanoid?, boolean)
		local profile = if long then profiles.Zabuza else profiles.OrangeNinja
		local chosen, _, direct = Query.Acquire(attacker, root, profile, function(candidate)
			return candidate == hero or (not heroesOnly and candidate == creep)
		end, function() return false end, hero, origin, cursor)
		return chosen, direct
	end
	assert(root.CFrame.LookVector:Dot(heading) == 0, "fixture must simulate stale facing")
	assert(pick(nil) == heroHp, "use click heading and normal assist")
	assert(pick(creep) == creepHp, "direct cursor overrides previous hero focus")
	local function locked(model: Model): Humanoid?
		local chosen = Query.Acquire(attacker, root, profiles.OrangeNinja, function() return true end,
			function() return false end, nil, origin, nil, model)
		return chosen
	end
	assert(locked(creep) == creepHp, "locked farm attack ignores a closer champion")
	local shield = Instance.new("ForceField", creep)
	assert(locked(creep) == nil, "spawn protection cannot redirect the hit to a bystander")
	shield:Destroy()
	assert(pick(creep, true) == heroHp, "hero-only filter beats cursor")
	assert(pick(creep, false, true) == creepHp, "long melee also respects cursor")
	heroBody.Position = at + Vector3.new(3, 0, 1)
	body.Position = at + heading * 4
	assert(pick(nil) == creepHp, "held hero off-centre cannot steal a last hit")
	assert(pick(hero) == heroHp, "explicit hover still wins in the sector")
	heroBody.Position = at + Vector3.new(3, 0, 2.5)
	assert(not pick(hero, true), "side target outside the arc cannot be hit through a stale cursor hint")
	heroBody.Position = at + heading * 7
	body.Position = at + Vector3.new(4, 0, 1)
	assert(pick(nil) == creepHp, "reachable target beats an unrequested step")
	local stepped, inReach = pick(hero)
	assert(stepped == heroHp and not inReach, "explicitly aimed step still takes priority")
	heroBody.Position = at + heading * 6
	local atEdge, direct = pick(nil, true)
	assert(atEdge == heroHp and direct, "thin roots are hittable at full reach")
	heroBody.Position = at + heading * 3
	body.Position = at + Vector3.xAxis * 8
	assert(pick(creep) == creepHp, "hover beats direct candidate inside assisted reach")
	assert(locked(creep) == creepHp, "a locked unit can be approached even in a crowd")
	local hits = Query.GetTargets(attacker, root, profiles.OrangeNinja, function(candidate)
		return candidate == creep
	end, function() return false end, origin)
	assert(#hits == 0, "an untravelled step does not grant direct damage")
	body.Position = at + Vector3.new(7, 0, 2)
	assert(pick(creep) == heroHp, "no lateral step to a stale cursor target")
	body.Position = at + Vector3.xAxis * 10
	assert(pick(creep) == heroHp, "hover does not extend range")
	assert(locked(creep) == nil, "a stale lock is a miss, not a new search")
	body.Position = at - Vector3.xAxis * 3
	assert(pick(creep) == heroHp, "hover cannot bypass facing")
	body.Position = at + Vector3.xAxis * 4
	local wall = Instance.new("Part")
	wall.Anchored = true
	wall.Size = Vector3.new(.4, 6, 6)
	wall.Position = at + Vector3.xAxis * 1.5
	wall.Parent = scene
	assert(not pick(creep), "cursor cannot bypass solid walls")
	assert(locked(hero) == nil, "locked units cannot be hit through walls")
end
local ok, failure = pcall(test)
scene:Destroy()
assert(ok, tostring(failure))
print("CursorAim PASS")
