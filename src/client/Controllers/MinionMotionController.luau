--!strict
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Poses = require(Shared.Combat.MinionPoses)
local Lane = require(Shared.Game.LaneRules)
local Config = require(Shared.Config.MinionConfig)
local CameraRules = require(Shared.Combat.CombatCameraRules)
local Reaction = require(Shared.Combat.HitReaction)
local Appearance = require(script.Parent.MinionAppearance)
local Costume = require(script.Parent.HeroAppearanceTransition)
local Visibility = require(script.Parent.KamuiVisibility)
type Rig = {
	dressed: boolean, keepUntil: number,
	step: number, lastAt: number, pull: Attachment?, charge: Beam?, rest: Vector3, lastDraw: number,
	root: BasePart, humanoid: Humanoid, joints: { Motor6D }, nextAt: number, deathAt: number?, neutral: boolean }
local GuyMotion = require(script.Parent.GuyMotion)
local Stream = require(script.Parent.NpcMotion)
local Motion = {}
local rigs: { [Model]: Rig } = {}
local connection: RBXScriptConnection? = nil
local observed: Instance? = nil
local added: RBXScriptConnection? = nil
local nextScan = 0
local names = { RootJoint = true, Neck = true, ["Left Shoulder"] = true, ["Right Shoulder"] = true, ["Left Hip"] = true, ["Right Hip"] = true }
local function reset(rig: Rig)
	for _, joint in rig.joints do if joint.Parent then joint.Transform = CFrame.identity end end
	if rig.pull then rig.pull.Position = rig.rest end
	if rig.charge then rig.charge.Enabled = false end
	rig.lastDraw = 0
	rig.neutral = true
end
local function scan()
	local npcs = workspace:FindFirstChild("NPCs")
	local folder = if npcs then npcs:FindFirstChild("SurvivalMinions") else nil
	if observed ~= folder then
		if added then added:Disconnect(); added = nil end
		observed = folder
		-- Apply sight on the first frame of a wave, before the periodic rescan.
		if folder then added = folder.ChildAdded:Connect(function() nextScan = 0 end) end
	end
	if not folder then return end
	for _, model in folder:GetChildren() do
		if not model:IsA("Model") or model:GetAttribute("EntityKind") ~= "Minion" then continue end
		local rig = rigs[model]
		local complete = rig ~= nil and #rig.joints == 6
		if rig then
			for _, joint in rig.joints do if not joint:IsDescendantOf(model) then complete = false; break end end
		end
		if complete then continue end
		local root = model:FindFirstChild("HumanoidRootPart")
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not humanoid then continue end
		local joints: { Motor6D } = {}
		for _, item in model:GetDescendants() do
			if item:IsA("Motor6D") and names[item.Name] then table.insert(joints, item) end
		end
		if rig then reset(rig); Appearance.Release(model) end
		rigs[model] = { dressed = false, keepUntil = 0, step = math.random() * math.pi * 2, lastAt = 0, lastDraw = 0,
			rest = Vector3.zero, root = root, humanoid = humanoid, joints = joints, nextAt = 0, deathAt = if rig then rig.deathAt else nil, neutral = true }
	end
end
-- Solve the two wrist positions from this frame, before Motor6D transforms are applied.
local function drawString(rig: Rig, left: CFrame, right: CFrame, amount: number)
	local pull = rig.pull
	if not pull or (amount == 0 and rig.lastDraw == 0) then return end
	if rig.charge then rig.charge.Enabled = amount > .45 end
	rig.lastDraw = amount
	local hand = Vector3.new(3,0,0) + right * Vector3.new(0,-Poses.HandReach,0)
	local inArm = left:PointToObjectSpace(hand) + Vector3.new(0,.75,0)
	pull.Position = rig.rest:Lerp(Appearance.gemOffset:PointToObjectSpace(inArm), amount)
end
function Motion.Stop()
	if connection then connection:Disconnect(); connection = nil end
	if added then added:Disconnect(); added = nil end
	observed = nil
	for model, rig in rigs do reset(rig); Appearance.Release(model); Costume.conceal(model,0) end
	table.clear(rigs); nextScan = 0
end
function Motion.Start()
	if connection then return end
	local previous: CameraRules.View? = nil
	-- One shared loop, no Animation instances, per-NPC event connections, or server pose replication.
	connection = RunService.PreSimulation:Connect(function()
		debug.profilebegin("NPC.MinionPose")
		local now = workspace:GetServerTimeNow()
		if now >= nextScan then nextScan = now + .5; scan() end
		local camera = workspace.CurrentCamera
		local view = CameraRules.view(camera)
		-- Wake sleeping rigs promptly on Alt, zoom, viewport changes and teleports.
		local last = previous
		local moved = view and (not last or (view.frame.Position-last.frame.Position).Magnitude > 10
			or view.x ~= last.x or view.y ~= last.y or view.frame.LookVector:Dot(last.frame.LookVector) < .995)
		if moved then previous = view end
		local origin = if camera then camera.Focus.Position else nil
		local budget = 2
		for model, rig in rigs do
			if now < rig.nextAt and not (moved and rig.neutral) then continue end
			if not model:IsDescendantOf(workspace) or not rig.root:IsDescendantOf(model) or not rig.humanoid:IsDescendantOf(model) then
				reset(rig); Appearance.Release(model); Costume.conceal(model,0); rigs[model] = nil; continue
			end
			local position = rig.root.Position
			-- The replicated six-part body and the pooled bow/outfit live in
			-- different containers. Mask the body and return the outfit together.
			local hidden = Visibility.presentation(model) == 1
			Costume.conceal(model, if hidden then 1 else 0)
			if hidden then
				if not rig.neutral then reset(rig) end
				if rig.dressed then
					Appearance.Release(model)
					rig.dressed, rig.pull, rig.charge = false, nil, nil
				end
				rig.nextAt = now + .1
				continue
			end
			local visible = view ~= nil and CameraRules.intersects(view, position, 8)
			if not visible then
				if not rig.neutral then reset(rig) end
				rig.nextAt = now + Poses.Interval(0, false)
				if rig.dressed and now > rig.keepUntil and not CameraRules.intersects(view, position, 36) then
					Appearance.Release(model)
					rig.dressed, rig.pull, rig.charge = false, nil, nil
				end
				-- Spare frames can prepare the next wave just before it enters.
				if not view or rig.dressed or not CameraRules.intersects(view, position, 18) then continue end
				rig.nextAt = now + .05
				if budget < 2 then continue end
			else
				rig.nextAt = now
				rig.keepUntil = now + .75
			end
			if not rig.dressed then
				if budget == 0 then continue end
				budget -= 1
				rig.dressed = Appearance.Apply(model)
				if not rig.dressed then rig.nextAt = now + .1; continue end
				local pull = Appearance.Pull(model)
				if pull then
					rig.pull, rig.rest = pull, pull.Position
					rig.charge = pull:FindFirstChild("DrawnChakra") :: Beam?
				end
			end
			if not visible then continue end
			local distance = if origin then (origin-position).Magnitude else math.huge
			rig.nextAt = now + Poses.Interval(distance, true)
			local velocity = rig.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			local at = model:GetAttribute("MinionAttackAt")
			local dead = rig.humanoid.Health <= 0 or model:GetAttribute("AIState") == "Dead"
			local state, phase = Poses.State(dead, model:GetAttribute("CombatState") == "Stunned", model:GetAttribute("CombatDisabled") == true,
				velocity.Magnitude, now, if typeof(at) == "number" then at else nil)
			if dead then
				local diedAt = model:GetAttribute("MinionDiedAt")
				rig.deathAt = if typeof(diedAt) == "number" then diedAt else rig.deathAt or now
				phase = math.clamp((now - (rig.deathAt :: number)) / Poses.DeathDuration, 0, 1)
			end
			local ranged = model:GetAttribute("MinionType") == "Ranged"
			local dt = math.clamp(now - rig.lastAt, 0, .1)
			rig.lastAt = now
			if state == "Run" then rig.step += math.min(velocity.Magnitude, 18) * dt end
			local windup, pitch, yaw, swing = 0, 0, 0, 0
			local offset,flags = Stream.sample(model)
			if model:GetAttribute("AIState") == "Attacking" and flags==2
				and (state == "Attack" or state == "Idle") and not model:GetAttribute("CombatDisabled") then
				local aim = rig.root.Position+offset
				local delta = rig.root.CFrame:PointToObjectSpace(aim)
				local range = math.sqrt(delta.X*delta.X + delta.Z*delta.Z)
				if range > .01 then yaw = math.atan2(-delta.X, -delta.Z) end
				pitch = Poses.AimPitch(delta.Y, range)
				local delay = model:GetAttribute("MinionAttackDelay")
				if state == "Idle" and typeof(at) == "number" and at>now and typeof(delay) == "number" then
					-- Animate a real pending hit. Do not invent a second attack
					-- while the minion is disarmed or a siege slot is occupied.
					local kind = if ranged then "Ranged" else "Melee"
					local full = if ranged then Config.Windup.Ranged else Config.Windup.Melee
					local remaining = (at-now) * full / Lane.windup(kind,delay)
					windup = Poses.Windup(ranged,remaining)
					if not ranged then swing = math.clamp(1 - remaining / .12, 0, 1) end
				end
			end
			local alternate = model:GetAttribute("MinionBackhand") == true
			local angles, lift, advance = Poses.Sample(state, now, phase, ranged,
				model:GetAttribute("MinionVisual") == "WhiteZetsu", windup, pitch, rig.step, alternate, swing)
			local left, right = CFrame.identity, CFrame.identity
			for _, joint in rig.joints do
				local rotation = angles[joint.Name]
				if not joint.Parent or not rotation then continue end
				local frame = CFrame.fromEulerAnglesYXZ(rotation[1], rotation[2], rotation[3])
				if joint.Name == "RootJoint" then
					frame = CFrame.Angles(0, yaw, 0) * CFrame.new(0,lift,advance) * frame
					local linked = GuyMotion.victim(model, now)
					if linked then frame = linked * frame end
				elseif ranged and joint.Name == "Right Shoulder" then
					-- Slide the draw hand past the cheek, clear of the vest on the rigid R6 arm.
					local draw = math.clamp((-angles.RootJoint[2] - .38) / (Poses.BowTurn - .38), 0, 1)
					frame = CFrame.new(-.54 * draw, 0, -.21 * draw) * frame
				end
				frame *= Reaction.Offset(model,joint.Name,now)
				joint.Transform = frame
				if joint.Name == "Left Shoulder" then left = frame end
				if joint.Name == "Right Shoulder" then right = frame end
			end
			if ranged then drawString(rig, left, right, windup * windup) end
			rig.neutral = false
		end
		debug.profileend()
	end)
end
return Motion
