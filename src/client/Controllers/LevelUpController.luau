--!strict
local Storage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Rounds = require(script.Parent.RoundController)
local Controller = {}
local started = false
local gold = Color3.fromRGB(255, 192, 68)
local light = Color3.fromRGB(255, 241, 179)
local duration = 1.15

local function play(root: BasePart, hp: Humanoid)
	local old = root:FindFirstChild("LevelUpBurst")
	if old then old:Destroy() end
	local burst = Instance.new("Attachment")
	burst.Name = "LevelUpBurst"
	burst.Position = Vector3.new(0, -root.Size.Y / 2, 0)
	burst.Parent = root
	Debris:AddItem(burst, duration + .15)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(gold, light)
	sparks.LightEmission = .9
	sparks.Lifetime = NumberRange.new(.55, 1.05)
	sparks.Speed = NumberRange.new(5, 10)
	sparks.SpreadAngle = Vector2.new(36, 36)
	sparks.Drag = 1.5
	sparks.Acceleration = Vector3.new(0, 4, 0)
	sparks.Size = NumberSequence.new(.5, 0)
	sparks.Rate = 0
	sparks.Parent = burst
	sparks:Emit(24)

	-- A flat expanding outline keeps the center of the fight visible.
	local base = Instance.new("Part")
	base.Name = "LevelUpRing"
	base.Size = Vector3.new(10, .05, 10)
	base.Anchored = true
	base.CanCollide = false
	base.CanTouch = false
	base.CanQuery = false
	base.Transparency = 1
	base.Position = root.Position - Vector3.new(0, hp.HipHeight + root.Size.Y / 2 - .18, 0)
	base.Parent = workspace
	Debris:AddItem(base, .8)
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Top
	surface.LightInfluence = 0
	surface.CanvasSize = Vector2.new(256, 256)
	surface.Parent = base
	local circle = Instance.new("Frame")
	circle.BackgroundTransparency = 1
	circle.AnchorPoint = Vector2.new(.5, .5)
	circle.Position = UDim2.fromScale(.5, .5)
	circle.Size = UDim2.fromScale(.27, .27)
	circle.Parent = surface
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(.5, 0)
	corner.Parent = circle
	local edge = Instance.new("UIStroke")
	edge.Thickness = 5
	edge.Color = gold
	edge.Parent = circle
	local expansion = TweenInfo.new(.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(circle, expansion, {Size = UDim2.fromScale(.95, .95)}):Play()
	TweenService:Create(edge, expansion, {Transparency = 1, Thickness = 1}):Play()

end

function Controller.Start()
	if started then return end
	started = true
	local remote = Storage:WaitForChild("HeroLevelUp") :: RemoteEvent
	remote.OnClientEvent:Connect(function(hero: Model?, _level: number, round: number)
		if not hero or not hero:IsDescendantOf(workspace) or not Rounds.Accepts(round) then return end
		local root = hero:FindFirstChild("HumanoidRootPart")
		local hp = hero:FindFirstChildOfClass("Humanoid")
		local camera = workspace.CurrentCamera
		if root and root:IsA("BasePart") and hp and hp.Health > 0 and camera and (camera.CFrame.Position - root.Position).Magnitude <= 125 then
			play(root, hp)
		end
	end)
end

return Controller
