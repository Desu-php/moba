--!strict
-- Camera-facing and surface sprites use a 32-tile RGBA atlas.
local AssetService = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local TILE, COLUMNS = 128, 8
local WIDTH, HEIGHT = TILE * COLUMNS, TILE * 4
type Strip = { color: ColorSequence, alpha: NumberSequence }
export type Sprite = { label: ImageLabel?, gradients: {UIGradient}, tile: number }

local Atlas = {}
function Atlas.new(owner: ModuleScript, rows: number)
	local segments = rows / 16
	local block = TILE / rows
	local pixels: buffer?
	local image: EditableImage?
	local initialized = false

	local stripCache: {[number]: {Strip}} = {}
	local function loadAtlas()
		if initialized then return end
		local encoded = (owner:WaitForChild("Atlas") :: StringValue).Value
		local rgba = Encoding:DecompressBuffer(Encoding:Base64Decode(buffer.fromstring(encoded)), Enum.CompressionAlgorithm.Zstd)
		assert(buffer.len(rgba) == WIDTH * HEIGHT * 4, "Invalid effect atlas dimensions")
		-- The same baked frames also render in places where editable images are disabled.
		local ok, result = pcall(function(): EditableImage?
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
		local result: {Strip} = {}
		-- Average premultiplied colors so transparent pixels do not darken the edges.
		for y = 0, rows - 1 do
			for half = 0, segments - 1 do
				local colors, opacity = {}, {}
				for i = 0, 15 do
					local red, green, blue, alpha = 0, 0, 0, 0
					for dy = 0, block - 1 do
						local offset = ((y0 + y * block + dy) * WIDTH + x0 + (half * 16 + i) * block) * 4
						for dx = 0, block - 1 do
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
					table.insert(opacity, NumberSequenceKeypoint.new(i/15, 1 - alpha/(block*block*255)))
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

	return {create = makeSprite, show = show}
end
return Atlas
