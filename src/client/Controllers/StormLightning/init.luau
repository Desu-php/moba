--!strict
-- The atlas is baked from Raikiri-FX.blend. Tiles 0–7 charge, 8–23 loop, 24–31 strike.
local Run = game:GetService("RunService")
local Timing = require(game:GetService("ReplicatedStorage").Shared.Abilities.ChidoriTiming)
local Atlas = require(script.Parent.EffectAtlas)
local sprites = Atlas.new(script, 32)
local TILE = 128
type Sprite = Atlas.Sprite
type Plane = { plate: BasePart, surface: SurfaceGui, sprite: Sprite }
export type HandEffect = { hand: BasePart, root: Folder, planes: {Plane} }
local Lightning = {}

local planeRotations = {CFrame.identity, CFrame.Angles(0, math.pi/2, 0), CFrame.Angles(math.pi/2, 0, 0)}

function Lightning.attachHand(parent: Instance, hand: BasePart): HandEffect
	local root = Instance.new("Folder")
	root.Name = "StormRaikiri"
	local planes: {Plane} = {}
	local grip = hand:FindFirstChild(if hand.Name == "LeftHand" then "LeftGripAttachment" else "RightGripAttachment")
	local palm = if grip and grip:IsA("Attachment") then grip.CFrame
		else CFrame.new(0, -hand.Size.Y/2, 0) * CFrame.Angles(-math.pi/2, 0, 0)
	-- The R15 grip's negative Z points out of the palm. Keep the core touching it.
	local center = palm * CFrame.new(0, 0, -.18)
	for i, rotation in planeRotations do
		local plate = Instance.new("Part")
		plate.Name = "PalmPlane" .. i
		plate.Size = Vector3.new(5.5, 5.5, .05)
		plate.Transparency = 1
		plate.CanCollide, plate.CanTouch, plate.CanQuery = false, false, false
		plate.Massless, plate.CastShadow = true, false
		plate.RootPriority = -127
		local joint = Instance.new("Weld")
		joint.C0 = center * rotation
		plate.CFrame = hand.CFrame * joint.C0
		joint.Part0, joint.Part1 = hand, plate
		joint.Parent = plate
		plate.Parent = root
		local surface = Instance.new("SurfaceGui")
		surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		surface.CanvasSize = Vector2.new(TILE, TILE)
		surface.Face = Enum.NormalId.Front
		surface.LightInfluence = 0
		surface.MaxDistance = 300
		surface.Parent = plate
		table.insert(planes, {plate = plate, surface = surface, sprite = sprites.create(surface)})
	end
	local core = Instance.new("SphereHandleAdornment")
	core.Name = "PalmCore"
	core.Adornee = planes[1].plate
	core.Radius = .22
	core.Color3 = Color3.fromRGB(205, 245, 255)
	core.Parent = root
	root.Parent = parent
	return {hand = hand, root = root, planes = planes}
end

function Lightning.hand(effect: HandEffect, now: number, readyAt: number)
	local remaining = readyAt - now
	local tile = if remaining > 0 then math.clamp(math.floor((1 - remaining / Timing.Charge) * 8), 0, 7)
		else 8 + math.floor(math.max(0, now - readyAt) * 15) % 16
	local camera = workspace.CurrentCamera
	for _, plane in effect.planes do
		-- Both sides share one canvas. The camera only selects the visible face of each fixed plane.
		if camera then
			local cf = plane.plate.CFrame
			local front = cf.LookVector:Dot(camera.CFrame.Position - cf.Position) >= 0
			local face = if front then Enum.NormalId.Front else Enum.NormalId.Back
			if plane.surface.Face ~= face then plane.surface.Face = face end
		end
		sprites.show(plane.sprite, tile)
	end
end

function Lightning.impact(position: Vector3, at: number, duration: number)
	local camera = workspace.CurrentCamera
	if camera and (camera.Focus.Position - position).Magnitude > 300 then return end
	if duration <= 0 or workspace:GetServerTimeNow() >= at + duration then return end
	local anchor = Instance.new("Part")
	anchor.Name = "StormRaikiriImpact"
	anchor.Size = Vector3.one * .1
	anchor.Position = position
	anchor.Anchored = true
	anchor.Transparency = 1
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Parent = workspace
	local gui = Instance.new("BillboardGui")
	gui.Name = "StormRaikiri"
	gui.Adornee = anchor
	gui.Size = UDim2.fromScale(6, 6)
	gui.LightInfluence = 0
	gui.MaxDistance = 300
	local sprite = sprites.create(gui)
	gui.Parent = anchor
	local function draw()
		local progress = (workspace:GetServerTimeNow() - at) / duration
		if progress >= 1 then anchor:Destroy(); return end
		sprites.show(sprite, 24 + math.clamp(math.floor(progress * 8), 0, 7))
	end
	local connection = Run.RenderStepped:Connect(draw)
	anchor.Destroying:Once(function() connection:Disconnect() end)
	draw()
end

return Lightning
