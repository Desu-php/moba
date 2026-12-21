--!strict
-- Local rain follows the viewer. No global lighting changes or replicated droplets.
local Lighting = game:GetService("Lighting")
local Map = require(game:GetService("ReplicatedStorage").Shared.Config.MapConfig)
local cloud = Instance.new("Part")
cloud.Name = "CitadelRain"
cloud.Size = Vector3.new(52, 0.1, 52)
cloud.Transparency = 1
cloud.Anchored = true
cloud.CanCollide, cloud.CanQuery, cloud.CanTouch, cloud.CastShadow = false, false, false, false

local rain = Instance.new("ParticleEmitter")
rain.Enabled = false
rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
rain.Color = ColorSequence.new(Color3.fromRGB(186, 218, 255))
rain.LightInfluence = 0.3
rain.EmissionDirection = Enum.NormalId.Bottom
rain.Orientation = Enum.ParticleOrientation.VelocityParallel
rain.Acceleration = Vector3.new(-5, -4, 0)
rain.Speed = NumberRange.new(51, 58)
rain.Size = NumberSequence.new(0.53)
rain.Squash = NumberSequence.new(-3.7)
rain.Lifetime = NumberRange.new(0.46, 0.55)
rain.Transparency = NumberSequence.new(0.32)
rain.Parent = cloud

local shade = Instance.new("ColorCorrectionEffect")
shade.Name = "RainDistrict"
shade.Enabled = false
shade.Parent = Lighting
local white = Color3.new(1, 1, 1)
local overcast = Color3.fromRGB(218, 230, 255)
while script.Parent do
	local camera = workspace.CurrentCamera
	local intensity = 0
	local position = if camera then camera.Focus.Position else Vector3.zero
	local map = workspace:FindFirstChild("Map")
	local decor = map and map:FindFirstChild("Decorations")
	if camera and map and decor and decor:FindFirstChild(Map.Teams.Red.Template) then
		local center = Map.Origin + Map.teamsFor(map:GetAttribute("BattlefieldMode")).Red.Frame.Position
		intensity = math.clamp((79 - (position - center).Magnitude) / 24, 0, 1)
	end
	if intensity > 0 then
		cloud.Position = position + Vector3.new(0, 17, 0)
		cloud.Parent = workspace
		rain.Rate = 245 * intensity
		rain.Enabled = true
		shade.TintColor = white:Lerp(overcast, intensity)
		shade.Brightness = -0.065 * intensity
		shade.Saturation = -0.09 * intensity
		shade.Enabled = true
	elseif rain.Enabled then
		rain.Enabled = false
		rain:Clear()
		cloud.Parent = nil
		shade.Enabled = false
	end
	task.wait(if intensity > 0 then 0.1 else 0.25)
end
cloud:Destroy()
shade:Destroy()
