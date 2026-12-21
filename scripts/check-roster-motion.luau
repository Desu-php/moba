-- Run in Studio Play on the client once a standard R15 player has spawned.
-- The probes are local, invisible and unqueryable. The player's state is untouched.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsClient() and run:IsRunning())
local player = game.Players.LocalPlayer
local source = assert(player.Character)
local controllers = player.PlayerScripts.Client.Controllers
local Shared = game.ReplicatedStorage.Shared
local Rig = require(Shared.Combat.RigJoints)
local Motion = require(controllers.HeroMotionController)
Motion.Start()
local Views = require(controllers.NpcViews)
local read = require(controllers.PoseClipBank)
local probes = Instance.new("Folder")
probes.Name = "R15StrideCheck"
probes.Parent = workspace

local function check()
	local count, frames = 0, 0
	for _, name in {"Itachi", "Neji", "Zabuza", "Obito"} do
		local bank = require(controllers[name.."Clips"])
		assert(not bank.Idle and not bank.Walk and not bank.Run, name.." still has personal locomotion")
		local sample = read(bank)
		for take, meta in bank do
			if take == "data" then continue end
			for i = 0, meta[2] do
				local joints = 0
				for key, frame in sample(take, i / meta[2]) do
					assert(frame.Position.Magnitude < 2 and frame.RightVector.Magnitude > .99
						and math.abs(frame.UpVector:Dot(frame.RightVector)) < .001, name.." "..take.." "..key)
					joints += 1
				end
				assert(joints == 15)
				frames += 1
			end
		end
	end

	local rigs = {}
	for id in require(Shared.Config.HeroConfig).Heroes do
		local model = Instance.new("Model")
		model.Name = id
		Rig.copyBody(source, model)
		Rig.cosmetic(model)
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then part.Transparency = 1 end
		end
		local hp = Instance.new("Humanoid")
		hp.RigType = Enum.HumanoidRigType.R15
		hp.RequiresNeck = false
		hp.EvaluateStateMachine = false
		hp.AutomaticScalingEnabled = false
		hp.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hp.Parent = model
		model:SetAttribute("EntityKind", "Hero")
		model:SetAttribute("HeroId", id)
		model:SetAttribute("CombatProfileId", id)
		model:PivotTo(source:GetPivot())
		model.Parent = probes
		local joints = Rig.Collect(model)
		assert(#joints == 15, id)
		local indexed = {}
		for _, item in joints do indexed[item.key] = item.joint end
		rigs[model] = indexed
		Views.mounted:Fire(model)
		count += 1
	end
	local reference = rigs[probes.Madara]
	local function compare(running)
		for model in rigs do model:SetAttribute("SummonMoving", running) end
		task.wait(.4)
		for model, joints in rigs do
			for key, joint in joints do
				local diff = reference[key].Transform:ToObjectSpace(joint.Transform)
				local _, a = diff:ToAxisAngle()
				assert(diff.Position.Magnitude < .002 and math.abs(a) < .01, model.Name.." disagrees on "..key)
			end
		end
		local _, angle = reference.RightShoulder.Transform:ToAxisAngle()
		assert(if running then angle > .8 else angle < .35, "No locomotion change")
	end
	compare(false)
	compare(true)
	local at = workspace:GetServerTimeNow()
	for model in rigs do
		model:SetAttribute("CombatLastAttackAt", at)
		model:SetAttribute("CombatAttackHitAt", at + .25)
		model:SetAttribute("CombatAttackEndsAt", at + .7)
		model:SetAttribute("CombatAttackSerial", 1)
	end
	task.wait(.25)
	for model, joints in rigs do
		local _, right = CFrame.Angles(-1.05, 0, .13):ToObjectSpace(joints.RightShoulder.Transform):ToAxisAngle()
		local _, left = CFrame.Angles(-1.05, 0, -.13):ToObjectSpace(joints.LeftShoulder.Transform):ToAxisAngle()
		assert(math.max(right,left) > .25, model.Name.." attack")
		if model.Name ~= "Guy" then
			local _, diff = reference.LeftHip.Transform:ToObjectSpace(joints.LeftHip.Transform):ToAxisAngle()
			assert(math.abs(diff) < .2, model.Name.." lost the stride")
		end
	end
	for model in rigs do model:SetAttribute("CombatAttackEndsAt", 0) end
	compare(true)
	return string.format("PASS %d R15 bodies, shared idle/run/attack/recovery, %d action frames", count, frames)
end

local ok, result = pcall(check)
probes:Destroy()
assert(ok, result)
return result
