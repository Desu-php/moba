-- Fresh solo Play with a normal melee hero and the device simulator active.
-- Start the companion LocalScript first, then run this in ServerScriptService.
-- TapOnly checks one attack, FleeOnTap starts the victim running at reach.
-- StartClose starts at 5.8 and flees on windup. Set MoveStick on the client
-- to check a continuously held movement direction during the same attack.
local tap = script:GetAttribute("TapOnly") == true
local flee = not tap or script:GetAttribute("FleeOnTap") == true
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer() and #game.Players:GetPlayers()==1)
local player = game.Players:GetPlayers()[1]
local hero = assert(player.Character)
local hp = hero.Humanoid
local home = hero:GetPivot()
local original = hero.Archivable
hero.Archivable = true
local target = hero:Clone()
hero.Archivable = original
target.Name = "ChaseOpponent"
target:SetAttribute("TapOnly",tap)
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
local initial = start + Vector3.xAxis*(if close then 5.8 else 18)
target:PivotTo(CFrame.lookAlong(initial,-Vector3.xAxis))
target.Parent = workspace
local fighters=require(game.ServerScriptService.Server.Services.FighterStateService)
fighters.GetOrCreate(target)
local hits = 0
local lastHP = target.Humanoid.Health
local connection = target.Humanoid.HealthChanged:Connect(function(value)
	local damaged = value < lastHP
	lastHP = value
	if not damaged then return end
	hits += 1
	script:SetAttribute("Hits", hits)
	script:SetAttribute("LastGap",(target.HumanoidRootPart.Position-root.Position).Magnitude)
end)
local started = os.clock()
local go: number? = nil
local serial = hero:GetAttribute("CombatAttackSerial") or 0
local early = false
local speed = hp.WalkSpeed
while os.clock()-started < 8 do
	run.Heartbeat:Wait()
	local now = os.clock()
	if not go and (if close then (hero:GetAttribute("CombatAttackSerial") or 0)>serial else initial.X-root.Position.X <= (if tap and flee then 6 else 8)) then go = now end
	if tap and now-started >= 3.0 then break end
	if go and flee then
		target:PivotTo(CFrame.lookAlong(initial + Vector3.xAxis*((now-go)*speed),-Vector3.xAxis))
	elseif (hero:GetAttribute("CombatAttackSerial") or 0) > serial and initial.X-root.Position.X>8.6 then
		early = true
	end
	if go and now-go > 4 then
		-- Keep simulating the running victim through the final in-flight swing.
		local fighter=fighters.Get(hero)
		local attack=fighter and fighter.logic.active
		if not attack or attack.hitClaimed or now-go > 4.5 then break end
	end
end
connection:Disconnect()
script:SetAttribute("Travel", root.Position.X-start.X)
script:SetAttribute("Swings", (hero:GetAttribute("CombatAttackSerial") or 0) - serial)
script:SetAttribute("Damage",50000-target.Humanoid.Health)
script:SetAttribute("Early", early)
target:Destroy()
task.wait(.25)
hero:PivotTo(home)
slab:Destroy()
if tap then
	local count = (hero:GetAttribute("CombatAttackSerial") or 0) - serial
	assert(go and not early and hits == 1 and count == 1,"tap must give exactly one swing and one hit")
	script:SetAttribute("Completed",true)
	print("PASS Tap",hits,if flee then "against a running opponent" else "after approaching a stationary opponent")
	return
end
assert(go and not early and hits >= 2 and script:GetAttribute("Travel")>60,"chase failed")
script:SetAttribute("Completed",true)
print("PASS Chase", hits, "hits during continuous movement")
