--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Tags = game:GetService("CollectionService")
local Shared = game.ReplicatedStorage.Shared
local Pose = require(Shared.Combat.ObitoPose)
local baseSpeed = require(Shared.Config.ObitoStatsConfig).BaseStats.WalkSpeed
local Retarget = require(script.Parent.ObitoRigMotion)
local Wood = require(script.Parent.ObitoWoodVisual)
local Motion = {}
local warmed = false
local death: {[Model]: number} = setmetatable({}, {__mode = "k"}) :: any
local stride: {[Model]: number} = setmetatable({}, {__mode = "k"}) :: any

local function selectFrame(model: Model, rig: Model, root: BasePart, hp: Humanoid, now: number, dt: number): (string, number, number)
	local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	local run = Pose.clip("Run")
	local moving = speed > 1
	local phase = if moving then ((stride[rig] or 0) + dt * speed / (baseSpeed * run.length)) % 1 else 0
	stride[rig] = phase

	if hp.Health <= 0 then
		death[rig] = death[rig] or now
		local clip = Pose.clip("Death")
		return "Death", math.clamp((now - death[rig]) / clip.length, 0, 1) * (clip.frames - 1), .08
	end
	death[rig] = nil
	local gesture = model:GetAttribute("ObitoClip")
	local start = model:GetAttribute("ObitoClipAt")
	local attack = model:GetAttribute("CombatLastAttackAt")
	local finish = model:GetAttribute("CombatAttackEndsAt")
	local reportedHit = model:GetAttribute("CombatAttackHitAt")
	if typeof(attack) == "number" and typeof(finish) == "number" and finish > now and finish > attack
		and (typeof(start) ~= "number" or attack >= start) then
		local serial = (model:GetAttribute("CombatAttackSerial") or 1) :: number
		local name = "Strike" .. (1 + (serial - 1) % 3)
		local clip = Pose.clip(name)
		local contact = assert(clip.contact)
		local hit = if typeof(reportedHit) == "number" and reportedHit > attack and reportedHit < finish then reportedHit
			else attack + (finish - attack) * contact / (clip.frames - 1)
		local frame = if now <= hit then contact * math.clamp((now - attack) / (hit - attack), 0, 1)
			else contact + (clip.frames - 1 - contact) * math.clamp((now - hit) / (finish - hit), 0, 1)
		return name, frame, math.clamp((hit - now) * .65, 0, .075)
	end
	local deadline = model:GetAttribute("ObitoClipUntil")
	if typeof(gesture) == "string" and typeof(start) == "number" and typeof(deadline) == "number"
		and deadline > now and deadline > start then
		local clip = Pose.clip(gesture)
		local elapsed = math.max(0, now - start)
		local duration = deadline - start
		local last = clip.frames - 1
		local frame = last * math.clamp(elapsed / duration, 0, 1)
		local sustain = clip.sustain
		if sustain then
			-- Reach the casting stance promptly, then play its subtle motion through the channel.
			local windup = math.min(duration * .5, sustain / 45)
			frame = if elapsed <= windup then sustain * elapsed / windup
				else sustain + (last - sustain) * math.clamp((elapsed - windup) / (duration - windup), 0, 1)
		end
		return gesture, frame, math.min(.055, duration * .2)
	end
	if moving then return "Run", phase * (run.frames - 1), .1 end
	local idle = Pose.clip("Idle")
	return "Idle", (now % idle.length) / idle.length * (idle.frames - 1), .12
end

local function animate(model: Model, owner: boolean, now: number, dt: number)
	local folder = model:FindFirstChild("HeroAppearance")
	local rig = if folder then folder:FindFirstChild("Obito3obtRig") else nil
	local root = model:FindFirstChild("HumanoidRootPart")
	local hp = model:FindFirstChildOfClass("Humanoid")
	if not rig or not rig:IsA("Model") or not root or not root:IsA("BasePart") or not hp then return end
	if not warmed then warmed = true; task.defer(Wood.preload) end
	local name, frame, fade = selectFrame(model, rig, root, hp, now, dt)
	local started = if name == model:GetAttribute("ObitoClip") then model:GetAttribute("ObitoClipAt") else nil
	Retarget.apply(rig, name, Pose.clip(name), frame, now, fade, owner and model:GetAttribute("ObitoPhase") == true,
		if typeof(started) == "number" then started else nil)
end

function Motion.Start()
	RunService.PreSimulation:Connect(function(dt)
		local now = workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			local model = player.Character
			if model and model:GetAttribute("HeroId") == "Obito" then animate(model, player == Players.LocalPlayer, now, dt) end
		end
		local own = Players.LocalPlayer.Character
		local realm = if own then own:GetAttribute("ObitoRealm") else nil
		if realm then
			for _, body in Tags:GetTagged("ObitoPhysicalBody") do
				if body:IsA("Model") and body:GetAttribute("ObitoRealm") == realm then animate(body, false, now, dt) end
			end
		end
	end)
	RunService.PostSimulation:Connect(Retarget.updateSkins)
end
return Motion
