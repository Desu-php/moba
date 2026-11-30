--!strict
local Atlas = require(script.Parent.EffectAtlas)
local sprites = Atlas.new(script, 16)
local shell = script:WaitForChild("Shell") :: UnionOperation
local Phoenix = {}

local function layer(part: BasePart, name: string, size: number)
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Adornee = part
	gui.LightInfluence = 0
	gui.MaxDistance = 370
	gui.Size = UDim2.fromScale(size, size)
	local sprite = sprites.create(gui)
	gui.Parent = part
	return sprite
end

function Phoenix.launch(folder: Folder, origin: Vector3, finish: Vector3)
	local delta = finish - origin
	local direction = if delta.Magnitude > .001 then delta.Unit else Vector3.zAxis
	local body = shell:Clone()
	body.Name = "PhoenixShell"
	body.Material = Enum.Material.Neon
	body.CFrame = CFrame.lookAt(origin, origin + direction)
	local sprite = layer(body, "Flame", 3.4)
	sprites.show(sprite, 0)
	local upper = Instance.new("Attachment")
	upper.Position = Vector3.new(0, .31, .55)
	upper.Parent = body
	local lower = Instance.new("Attachment")
	lower.Position = Vector3.new(0, -.31, .55)
	lower.Parent = body
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = upper, lower
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 194, 60), Color3.fromRGB(224, 67, 10))
	trail.Transparency = NumberSequence.new(.12, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.LightEmission = 1
	trail.Lifetime = .085
	trail.Parent = body
	body.Parent = folder
	return {body = body, sprite = sprite, start = body.CFrame, delta = delta}
end

type Shot = typeof(Phoenix.launch(nil :: any, Vector3.zero, Vector3.zero))
function Phoenix.fly(shot: Shot, progress: number, age: number)
	shot.body.CFrame = (shot.start + shot.delta * progress) * CFrame.Angles(0, 0, age * 7)
	sprites.show(shot.sprite, math.floor(age * 30) % 16)
end

function Phoenix.impact(anchor: BasePart)
	local sprite = layer(anchor, "PhoenixBurst", 4.5)
	sprites.show(sprite, 16)
	return sprite
end

function Phoenix.burst(sprite: Atlas.Sprite, progress: number)
	sprites.show(sprite, 16 + math.clamp(math.floor(progress * 16), 0, 15))
end
return Phoenix
