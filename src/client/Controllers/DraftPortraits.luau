--!strict
-- One static R15 portrait per hero, shared by the draft, scoreboard and targeting HUD.
local Assets = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local Portraits = {}
local texture: EditableImage? = nil
local fallback: buffer? = nil

local function decode(data: string): buffer
	return Encoding:DecompressBuffer(Encoding:Base64Decode(buffer.fromstring(data)), Enum.CompressionAlgorithm.Zstd)
end

local function load(size: Vector2, data: string)
	-- CreateEditableImage is synchronous. If the budget is exhausted, skip decoding the large sheet.
	local ok, image = pcall(function()
		return Assets:CreateEditableImage({ Size = size })
	end)
	if ok and image then
		local written = pcall(function()
			image:WritePixelsBuffer(Vector2.zero, size, decode(data))
		end)
		if written then
			texture = image
			return
		end
		image:Destroy()
	end
	fallback = decode(require(script.Parent.DraftPortraitFallback))
end

local function drawPreview(frame: Frame, pixels: buffer, tile: Vector2, side: number, columns: number, round: boolean)
	-- Two gradients per scan line. Sample only the visible chord of circular targets.
	local half = side / 2
	for y = 0, side - 1 do
		local v = (y + .5) / side
		local span = if round then math.sqrt(v * (1 - v)) else .5
		local row = ((tile.Y * side + y) * columns + tile.X) * side
		for band = 0, 1 do
			local left = .5 + (band - 1) * span
			local colors: {ColorSequenceKeypoint} = {}
			for x = 0, half - 1 do
				local u = (x + .5) / half
				local i = (row + math.floor((left + u * span) * side)) * 4
				local color = Color3.fromRGB(buffer.readu8(pixels, i), buffer.readu8(pixels, i+1), buffer.readu8(pixels, i+2))
				colors[x+1] = ColorSequenceKeypoint.new(x / (half - 1), color)
			end
			local stripe = Instance.new("Frame")
			stripe.BorderSizePixel = 0
			stripe.BackgroundColor3 = Color3.new(1, 1, 1)
			stripe.Position = UDim2.fromScale(left, y / side)
			stripe.Size = UDim2.new(span, if band == 0 then 1 else 0, 1 / side, 1)
			local gradient = Instance.new("UIGradient")
			gradient.Color = ColorSequence.new(colors)
			gradient.Parent = stripe
			stripe.Parent = frame
		end
	end
end

function Portraits.draw(frame: Frame, hero: string)
	local sheet = require(script.Parent.DraftPortraitPixels)
	local slot = sheet.slots[hero]
	if not slot then return end
	local tile = Vector2.new(slot % sheet.columns, math.floor(slot / sheet.columns))
	local round = frame:GetAttribute("RoundArt") == true
	if not texture and not fallback then
		load(Vector2.new(sheet.columns, sheet.rows) * sheet.side, sheet.data)
	end
	if texture then
		local image = Instance.new("ImageLabel")
		image.Name = "HeroFace"
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
		image.ImageContent = Content.fromObject(texture)
		image.ImageRectOffset = tile * sheet.side
		image.ImageRectSize = Vector2.one * sheet.side
		image.ScaleType = Enum.ScaleType.Crop
		if round then Instance.new("UICorner", image).CornerRadius = UDim.new(1, 0) end
		image.Parent = frame
	else
		drawPreview(frame, assert(fallback), tile, sheet.smallSide, sheet.columns, round)
	end
end

return Portraits
