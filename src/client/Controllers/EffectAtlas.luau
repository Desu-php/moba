--!strict
-- Camera-facing and surface sprites use a 32-tile RGBA atlas.
local AssetService = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local TILE, COLUMNS = 128, 8
local WIDTH, HEIGHT = TILE * COLUMNS, TILE * 4
type Strip = { color: ColorSequence, alpha: NumberSequence }
export type Sprite = { label: ImageLabel?, gradients: {UIGradient}, tile: number, transparency: number? }

local Atlas = {}

-- Apply the same fade to the entire sprite without changing its cached
-- per-pixel transparency. For a UIGradient, the parent supplies that factor.
function Atlas.opacity(sprite: Sprite, transparency: number)
	if sprite.transparency == transparency then return end
	sprite.transparency = transparency
	if sprite.label then
		sprite.label.ImageTransparency = transparency
	else
		for _, gradient in sprite.gradients do
			local row = gradient.Parent :: Frame
			row.BackgroundTransparency = transparency
		end
	end
end

local empty: Strip = {color = ColorSequence.new(Color3.new(1, 1, 1)), alpha = NumberSequence.new(1)}
local clear, opaque = {}, {}
for i = 0, 15 do
	clear[i] = NumberSequenceKeypoint.new(i/15, 1)
	opaque[i] = NumberSequenceKeypoint.new(i/15, 0)
end

function Atlas.new(owner: ModuleScript, rows: number, readPacked: (() -> buffer)?, simple: boolean?)
	local segments = rows / 16
	local block = TILE / rows
	local pixels: buffer?
	local image: EditableImage?
	local initialized = false

	local stripCache: {[number]: {Strip}} = {}
	local decoded = 0
	local function loadAtlas()
		if initialized then return end
		local rgba: buffer
		if readPacked then
			rgba = readPacked()
		else
			local encoded = (owner:WaitForChild("Atlas") :: StringValue).Value
			rgba = Encoding:DecompressBuffer(Encoding:Base64Decode(buffer.fromstring(encoded)), Enum.CompressionAlgorithm.Zstd)
		end
		assert(buffer.len(rgba) == WIDTH * HEIGHT * 4, "Invalid effect atlas dimensions")
		-- The same baked frames also render in places where editable images are disabled.
		local ok, result = pcall(function(): EditableImage?
			if simple then return nil end
			local texture = AssetService:CreateEditableImage({Size = Vector2.new(WIDTH, HEIGHT)})
			if texture then texture:WritePixelsBuffer(Vector2.zero, texture.Size, rgba) end
			return texture
		end)
		if ok then image = result end
		if not image then pixels = rgba end
		initialized = true
	end

	local function strips(tile: number): {Strip}
		if stripCache[tile] then return stripCache[tile] end
		local rgba = pixels :: buffer
		local x0, y0 = tile % COLUMNS * TILE, math.floor(tile / COLUMNS) * TILE
		local result = table.create(rows * segments) :: {Strip}
		local maxAlpha = block * block * 255
		local stride = WIDTH * 4
		local first = (y0 * WIDTH + x0) * 4
		-- Preserve every sample, but avoid RGB reads where the cel is clear.
		-- Omit transparent color stops so the lit edge fades to air, not black.
		for y = 0, rows - 1 do
			for half = 0, segments - 1 do
				local colors: {ColorSequenceKeypoint} = {}
				local opacity = table.create(16) :: {NumberSequenceKeypoint}
				local start = first + (y * stride + half * 16 * 4) * block
				for i = 0, 15 do
					local red, green, blue, alpha = 0, 0, 0, 0
					local x = start + i * block * 4
					for offset = x, x + (block - 1) * stride, stride do
						for p = offset, offset + (block - 1) * 4, 4 do
							local a = buffer.readu8(rgba, p + 3)
							if a == 0 then continue end
							alpha += a
							red += a * buffer.readu8(rgba, p)
							green += a * buffer.readu8(rgba, p + 1)
							blue += a * buffer.readu8(rgba, p + 2)
						end
					end
					if alpha == 0 then
						opacity[i + 1] = clear[i]
					else
						local color = Color3.fromRGB(red/alpha, green/alpha, blue/alpha)
						if #colors == 0 and i > 0 then table.insert(colors, ColorSequenceKeypoint.new(0, color)) end
						table.insert(colors, ColorSequenceKeypoint.new(i/15, color))
						opacity[i + 1] = if alpha == maxAlpha then opaque[i] else NumberSequenceKeypoint.new(i/15, 1 - alpha/maxAlpha)
					end
				end
				local last = colors[#colors]
				if not last then
					table.insert(result, empty)
				else
					if last.Time < 1 then table.insert(colors, ColorSequenceKeypoint.new(1, last.Value)) end
					table.insert(result, {color = ColorSequence.new(colors), alpha = NumberSequence.new(opacity)})
				end
			end
		end
		stripCache[tile] = result
		decoded += 1
		if decoded == COLUMNS * HEIGHT / TILE then pixels = nil end
		return result
	end

	local function makeSprite(gui: BillboardGui | SurfaceGui | Frame): Sprite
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
			for i = 0, rows * segments - 1 do
				local row = Instance.new("Frame")
				row.BorderSizePixel = 0
				row.BackgroundColor3 = Color3.new(1, 1, 1)
				row.Size = UDim2.fromScale(1/segments, 1/rows)
				row.Position = UDim2.fromScale(i%segments/segments, math.floor(i/segments)/rows)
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
		local previous = stripCache[sprite.tile]
		sprite.tile = tile
		if sprite.label then
			sprite.label.ImageRectOffset = Vector2.new(tile % COLUMNS * TILE, math.floor(tile / COLUMNS) * TILE)
		else
			for i, strip in strips(tile) do
				if previous and previous[i] == strip then continue end
				sprite.gradients[i].Color = strip.color
				sprite.gradients[i].Transparency = strip.alpha
			end
		end
	end

	return {create = makeSprite, show = show}
end
return Atlas
