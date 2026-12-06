--!strict
-- Each horizontal strip paints up to 20 samples, the ColorSequence keypoint limit.
-- The inventory art is bundled with the place so an unpublished test place renders it too.
local atlas = require(script.Parent.ItemIconPixels)
local fieldcraft = require(script.Parent.FieldcraftIconPixels)
local Icons = {}
local cache: {[string]: {ColorSequence}} = {}
local function strips(id: string): {ColorSequence}
 if cache[id] then return cache[id] end
 local pixels = atlas.Pixels[id] or fieldcraft[id]
 local result: {ColorSequence} = {}
 for offset = 1, #pixels, 6 * atlas.StripWidth do
  local keys = {}
  for x = 0, atlas.StripWidth - 1 do
   local start = offset + x * 6
   local color = Color3.fromHex(pixels:sub(start, start + 5))
   table.insert(keys, ColorSequenceKeypoint.new(x / (atlas.StripWidth - 1), color))
  end
  table.insert(result, ColorSequence.new(keys))
 end
 cache[id] = result
 return result
end
function Icons.draw(parent: GuiObject, id: string): Frame
 local canvas = Instance.new("Frame")
 canvas.Name = "Icon"
 canvas.Size = UDim2.fromScale(1, 1)
 canvas.BorderSizePixel = 0
 canvas.BackgroundColor3 = Color3.fromRGB(27, 34, 40)
 canvas.ClipsDescendants = true
 local columns = atlas.Size / atlas.StripWidth
 for index, colors in strips(id) do
  local i = index - 1
  local stripe = Instance.new("Frame")
  stripe.Name = "Ink"
  stripe.BorderSizePixel = 0
  stripe.BackgroundColor3 = Color3.new(1, 1, 1)
  stripe.Position = UDim2.fromScale((i % columns) / columns, math.floor(i / columns) / atlas.Size)
  -- One pixel of overlap prevents gaps at fractional HUD scales.
  stripe.Size = UDim2.new(1 / columns, 1, 1 / atlas.Size, 1)
  local gradient = Instance.new("UIGradient")
  gradient.Color = colors
  gradient.Parent = stripe
  stripe.Parent = canvas
 end
 canvas.Parent = parent
 return canvas
end
return Icons
