-- Fresh solo Play with a normal melee hero (desktop or touch).
-- Start the companion LocalScript first, then run this in ServerScriptService.
-- Default: hold and chase an equal-speed runner. Stationary: hold vs a dummy.
-- TapOnly: a single strike. FleeOnTap: run from its windup.
-- StartClose: start just inside the outer edge of the attack request range.
local tap = script:GetAttribute("TapOnly") == true
local flee = if tap then script:GetAttribute("FleeOnTap") == true else script:GetAttribute("Stationary") ~= true
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer() and #game.Players:GetPlayers()==1)
local player = game.Players:GetPlayers()[1]
local hero = assert(player.Character)
local hp = hero.Humanoid
local fighters = require(game.ServerScriptService.Server.Services.FighterStateService)
local rules = require(game.ReplicatedStorage.Shared.Combat.BasicAttackRules)
local profile = assert(fighters.GetOrCreate(hero)).profile
local reach = profile.MaxTargetDistance
assert(reach == 6 and profile.MaxTargets == 1, "use a normal unarmed hero")
local home = hero:GetPivot()
local original = hero.Archivable
hero.Archivable = true
local target = hero:Clone()
hero.Archivable = original
target.Name = "ChaseOpponent"
target:SetAttribute("TapOnly",tap)
target:SetAttribute("Flee",flee)
for _,obj in target:GetDescendants() do
	if obj:IsA("LuaSourceContainer") or obj:IsA("ForceField") or obj:IsA("ObjectValue") then obj:Destroy() end
end
target:SetAttribute("TeamId", if player:GetAttribute("TeamId")=="Blue" then "Red" else "Blue")
target.HumanoidRootPart.Anchored = true
target.Humanoid.MaxHealth = 50000
target.Humanoid.Health = 50000
local slab = Instance.new("Part")
slab.Anchored = true
slab.Size = Vector3.new(240,1,80)
slab.Position = Vector3.new(0,149,0)
slab.Parent = workspace
hero:PivotTo(CFrame.new(-65,153,0))
task.wait(.8)
local root = hero.HumanoidRootPart
local start = root.Position
local close = script:GetAttribute("StartClose") == true
local initial = start + Vector3.xAxis*(if close then rules.startReach(reach)-.05 else 18)
target:PivotTo(CFrame.lookAlong(initial,-Vector3.xAxis))
local hits = 0
local lastHP = target.Humanoid.Health
local gapAtHit = 0
local connection = target.Humanoid.HealthChanged:Connect(function(value)
	local damaged = value < lastHP
	lastHP = value
	if not damaged then return end
	hits += 1
	if hits == 1 then gapAtHit = (target.HumanoidRootPart.Position-root.Position).Magnitude end
	script:SetAttribute("Hits", hits)
	script:SetAttribute("LastGap",(target.HumanoidRootPart.Position-root.Position).Magnitude)
end)
local started = workspace:GetServerTimeNow()
local go: number? = nil
local serial = hero:GetAttribute("CombatAttackSerial") or 0
local speed = hp.WalkSpeed
local initialGap = 0
target.Parent = workspace
fighters.GetOrCreate(target)
while workspace:GetServerTimeNow()-started < 8 do
	run.Heartbeat:Wait()
	local now = workspace:GetServerTimeNow()
	-- Running begins on the actual swing. Waiting for a 6-stud gap here
	-- deadlocks once the attacker's feet are planted from up to 7.5 studs.
	if not go and (hero:GetAttribute("CombatAttackSerial") or 0) > serial then
		go = hero:GetAttribute("CombatLastAttackAt")
		initialGap = initial.X-root.Position.X
	end
	if go and flee then
		target:PivotTo(CFrame.lookAlong(initial + Vector3.xAxis*((now-go)*speed),-Vector3.xAxis))
	end
	if go and now-go > (if tap then 1.5 else 3) then
		-- Include every recovery frame, even after a successful hit.
		if hero:GetAttribute("CombatState") ~= "Attacking" or now-go > 4.5 then break end
	end
end
connection:Disconnect()
local count = (hero:GetAttribute("CombatAttackSerial") or 0) - serial
script:SetAttribute("Travel", root.Position.X-start.X)
script:SetAttribute("Swings", count)
script:SetAttribute("Damage",50000-target.Humanoid.Health)
script:SetAttribute("StartGap",initialGap)
script:SetAttribute("FirstHitGap",gapAtHit)
target:Destroy()
task.wait(.25)
hero:PivotTo(home)
slab:Destroy()
assert(go and initialGap <= rules.startReach(reach) + speed*.12 + .5,"missing swing or premature attack")
assert(hits >= 1 and hits <= count,"missing first hit or duplicated damage")
if close and flee then
	assert(initialGap > reach and gapAtHit > reach,"edge strike must land beyond the hand animation")
end
if tap then
	assert(count == 1 and hits == 1,"tap must give exactly one swing and one hit")
elseif not flee then
	assert(count >= 2 and hits == count,"a held attack must repeat against a stationary target")
end
script:SetAttribute("Completed",true)
print("PASS",if tap then "Tap" elseif flee then "Chase" else "Series",hits,"hits",count,"swings",initialGap,gapAtHit)
