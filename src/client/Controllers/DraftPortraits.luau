--!strict
-- Cropped anime portraits share one texture for all draft cards.
local Assets = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local data = require(script.Parent.DraftPortraitPixels)
local tile = Vector2.new(108,126)
local atlasSize = tile * Vector2.new(3,2)
local positions: {[string]: Vector2} = {
 OrangeNinja=Vector2.new(0,0), Sasuke=Vector2.new(1,0), Nagato=Vector2.new(2,0),
 Kakashi=Vector2.new(0,1), Obito=Vector2.new(1,1), Madara=Vector2.new(2,1),
}
local function decode(): buffer
 return Encoding:DecompressBuffer(Encoding:Base64Decode(buffer.fromstring(data)),Enum.CompressionAlgorithm.Zstd)
end
local success, texture = pcall(function()
 local image = assert(Assets:CreateEditableImage({Size=atlasSize}))
 image:WritePixelsBuffer(Vector2.zero,atlasSize,decode())
 return image
end)

local fallbackPixels: buffer? = nil
local Portraits = {}
function Portraits.draw(frame: Frame, hero: string)
 if hero=="Itachi" then require(script.Parent.ItachiIcons).draw(frame,hero);return end
 if hero=="Neji" then require(script.Parent.NejiIcons).draw(frame,hero);return end
 if hero=="Zabuza" then require(script.Parent.ZabuzaIcons).draw(frame,hero);return end
 if hero=="Guy" then require(script.Parent.GuyIcons).draw(frame,hero);return end
 local origin = positions[hero]*tile
 if success and texture then
  local image = Instance.new("ImageLabel")
  image.BackgroundTransparency = 1
  image.Size = UDim2.fromScale(1,1)
  image.ImageContent = Content.fromObject(texture)
  image.ImageRectOffset = origin
  image.ImageRectSize = tile
  image.Parent = frame
  return
 end
 -- On devices without editable-image memory, paint a reduced copy from the same atlas.
 local pixels = fallbackPixels or decode()
 fallbackPixels = pixels
 for y = 0,41 do
  for band = 0,1 do
   local colors = {}
   for x = 0,17 do
    local sample = ((origin.Y+y*3+1)*atlasSize.X+origin.X+(band*18+x)*3+1)*4
    local color = Color3.fromRGB(buffer.readu8(pixels,sample),buffer.readu8(pixels,sample+1),buffer.readu8(pixels,sample+2))
    table.insert(colors,ColorSequenceKeypoint.new(x/17,color))
   end
   local stripe = Instance.new("Frame")
   stripe.BorderSizePixel = 0
   stripe.BackgroundColor3 = Color3.new(1,1,1)
   stripe.Position = UDim2.fromScale(band/2,y/42)
   stripe.Size = UDim2.new(.5,1,1/42,1)
   local gradient = Instance.new("UIGradient")
   gradient.Color = ColorSequence.new(colors)
   gradient.Parent = stripe
   stripe.Parent = frame
  end
 end
end
return Portraits
