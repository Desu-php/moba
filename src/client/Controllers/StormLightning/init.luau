--!strict
-- The atlas is baked from Raikiri-FX.blend. Tiles 0–7 charge, 8–23 loop, 24–31 strike.
local AssetService = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local Run = game:GetService("RunService")
local TILE, COLUMNS = 128, 8
local WIDTH, HEIGHT = TILE * COLUMNS, TILE * 4
local pixels: buffer?
local image: EditableImage?
local initialized = false

type Strip = { color: ColorSequence, alpha: NumberSequence }
local stripCache: {[number]: {Strip}} = {}
type Sprite = { label: ImageLabel?, gradients: {UIGradient}, tile: number }
type Plane = { plate: BasePart, surface: SurfaceGui, sprite: Sprite }
export type HandEffect = { hand: BasePart, root: Folder, planes: {Plane} }
local Lightning = {}

local function loadAtlas()
	if initialized then return end
	local encoded = (script:WaitForChild("Atlas") :: StringValue).Value
	local rgba = Encoding:DecompressBuffer(Encoding:Base64Decode(buffer.fromstring(encoded)), Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == WIDTH * HEIGHT * 4, "Invalid Raikiri atlas dimensions")
	pixels = rgba
	-- The same baked frames also render in places where editable images are disabled.
	local ok, result = pcall(function(): EditableImage?
		local texture = AssetService:CreateEditableImage({Size = Vector2.new(WIDTH, HEIGHT)})
		if texture then texture:WritePixelsBuffer(Vector2.zero, texture.Size, rgba) end
		return texture
	end)
	if ok then image = result end
	initialized = true
end

local function strips(tile: number): {Strip}
	if stripCache[tile] then return stripCache[tile] end
	local rgba = pixels :: buffer
	local x0, y0 = tile % COLUMNS * TILE, math.floor(tile / COLUMNS) * TILE
	local result: {Strip} = {}
	-- Each 4x4 texel block becomes one sample. Average premultiplied channels to preserve thin bolts.
	for y = 0, 31 do
		for half = 0, 1 do
			local colors, opacity = {}, {}
			for i = 0, 15 do
				local red, green, blue, alpha = 0, 0, 0, 0
				for dy = 0, 3 do
					local offset = ((y0 + y * 4 + dy) * WIDTH + x0 + (half * 16 + i) * 4) * 4
					for dx = 0, 3 do
						local p = offset + dx * 4
						local a = buffer.readu8(rgba, p + 3)
						alpha += a
						red += a * buffer.readu8(rgba, p)
						green += a * buffer.readu8(rgba, p + 1)
						blue += a * buffer.readu8(rgba, p + 2)
					end
				end
				local weight = math.max(1, alpha)
				table.insert(colors, ColorSequenceKeypoint.new(i/15, Color3.fromRGB(red/weight, green/weight, blue/weight)))
				table.insert(opacity, NumberSequenceKeypoint.new(i/15, 1 - alpha/(16*255)))
			end
			table.insert(result, {color = ColorSequence.new(colors), alpha = NumberSequence.new(opacity)})
		end
	end
	stripCache[tile] = result
	return result
end

local function makeSprite(gui: BillboardGui | SurfaceGui): Sprite
	loadAtlas()
	local sprite: Sprite = {label = nil, gradients = {}, tile = -1}
	if image then
		local label = Instance.new("ImageLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.ImageContent = Content.fromObject(image)
		label.ImageRectSize = Vector2.new(TILE, TILE)
		label.Parent = gui
		sprite.label = label
	else
		for i = 0, 63 do
			local row = Instance.new("Frame")
			row.BorderSizePixel = 0
			row.BackgroundColor3 = Color3.new(1, 1, 1)
			row.Size = UDim2.fromScale(.5, 1/32)
			row.Position = UDim2.fromScale(i%2/2, math.floor(i/2)/32)
			local gradient = Instance.new("UIGradient")
			gradient.Parent = row
			row.Parent = gui
			table.insert(sprite.gradients, gradient)
		end
	end
	return sprite
end

local function show(sprite: Sprite, tile: number)
	if sprite.tile == tile then return end
	sprite.tile = tile
	if sprite.label then
		sprite.label.ImageRectOffset = Vector2.new(tile % COLUMNS * TILE, math.floor(tile / COLUMNS) * TILE)
	else
		for i, strip in strips(tile) do
			sprite.gradients[i].Color = strip.color
			sprite.gradients[i].Transparency = strip.alpha
		end
	end
end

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
		table.insert(planes, {plate = plate, surface = surface, sprite = makeSprite(surface)})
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
	local tile = if remaining > 0 then math.clamp(math.floor((.8 - remaining) * 10), 0, 7)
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
		show(plane.sprite, tile)
	end
end

function Lightning.impact(position: Vector3, at: number, duration: number)
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - position).Magnitude > 300 then return end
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
	local sprite = makeSprite(gui)
	gui.Parent = anchor
	local function draw()
		local progress = (workspace:GetServerTimeNow() - at) / duration
		if progress >= 1 then anchor:Destroy(); return end
		show(sprite, 24 + math.clamp(math.floor(progress * 8), 0, 7))
	end
	local connection = Run.RenderStepped:Connect(draw)
	anchor.Destroying:Once(function() connection:Disconnect() end)
	draw()
end

return Lightning
