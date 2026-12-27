--!strict
-- Both the shop and the HUD use the same sheets. Decode each only on first use.
local Assets = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local Icons = {}
type Sheet = {index: {[string]: number}, rows: number, data: string}
type Atlas = {image: EditableImage?, pixels: buffer?}
local materials: Sheet = require(script.Parent.ItemIconPixels)
local gear: Sheet = require(script.Parent.FieldcraftIconPixels)
local artifacts: Sheet = require(script.Parent.ArtifactIconPixels)
local loaded: {[Sheet]: Atlas} = {}
local fallbackRows: {[string]: {ColorSequence}} = {}
local SIDE, WIDTH = 48, 432

local function rgb(pixels: buffer, index: number): (number, number, number)
 local bits = buffer.readu16(pixels,index*2)
 return math.round(bit32.rshift(bits,11)*255/31),
  math.round(bit32.extract(bits,5,6)*255/63), math.round(bit32.band(bits,31)*255/31)
end

local function load(sheet: Sheet): Atlas
 if loaded[sheet] then return loaded[sheet] end
 local data = Encoding:Base64Decode(buffer.fromstring(sheet.data))
 local pixels = Encoding:DecompressBuffer(data,Enum.CompressionAlgorithm.Zstd)
 local size = Vector2.new(WIDTH,SIDE*sheet.rows)
 local ok,image = pcall(function()
  local atlas = assert(Assets:CreateEditableImage({Size=size}))
  local rgba = buffer.create(size.X*size.Y*4)
  for i=0,size.X*size.Y-1 do
   local r,g,b = rgb(pixels,i)
   buffer.writeu32(rgba,i*4,r+g*256+b*65536+4278190080)
  end
  atlas:WritePixelsBuffer(Vector2.zero,size,rgba)
  return atlas
 end)
 local result: Atlas = if ok then {image=image} else {pixels=pixels}
 loaded[sheet] = result
 return result
end

-- Portable version for restricted experiences and low memory. Sample the same
-- illustration with 20 stops (ColorSequence limit) per scanline.
local function spanAt(y:number,round:boolean):number
 return if round then math.sqrt(1-((y+.5)/12-1)^2) else 1
end

local function rows(id: string,pixels: buffer,x0: number,y0: number,round:boolean): {ColorSequence}
 local key=if round then id.."/round" else id
 if fallbackRows[key] then return fallbackRows[key] end
 local result: {ColorSequence} = {}
 for y=0,23 do
  local keys = {}
  local span=spanAt(y,round)
  for x=0,19 do
   local index = (y0+y*2+1)*WIDTH+x0+math.round(((1-span)/2+span*x/19)*47)
   table.insert(keys,ColorSequenceKeypoint.new(x/19,Color3.fromRGB(rgb(pixels,index))))
  end
  table.insert(result,ColorSequence.new(keys))
 end
 fallbackRows[key] = result
 return result
end

function Icons.draw(parent: GuiObject,id: string): Frame
 local sheet = if materials.index[id] then materials elseif gear.index[id] then gear else artifacts
 local tile = assert(sheet.index[id],"Missing item illustration: "..id)
 local x0,y0 = tile%9*SIDE,math.floor(tile/9)*SIDE
 local atlas = load(sheet)
 local canvas = Instance.new("Frame")
 canvas.Name = "Icon"
 canvas.Size = UDim2.fromScale(1,1)
 canvas.BorderSizePixel = 0
 canvas.BackgroundColor3 = Color3.fromRGB(10,12,23)
 local round=parent:GetAttribute("RoundArt")==true
 if round then canvas.BackgroundTransparency=1 end
 canvas.ClipsDescendants = true
 canvas:SetAttribute("ItemId",id)
 if atlas.image then
  local art = Instance.new("ImageLabel")
  art.BackgroundTransparency = 1
  art.Size = canvas.Size
  art.ImageContent = Content.fromObject(atlas.image)
  art.ImageRectOffset = Vector2.new(x0,y0)
  art.ImageRectSize = Vector2.new(SIDE,SIDE)
  if round then Instance.new("UICorner",art).CornerRadius=UDim.new(1,0) end
  art.Parent = canvas
 else
  local lines = rows(id,assert(atlas.pixels),x0,y0,round)
  for i,colors in lines do
   local stripe = Instance.new("Frame")
   stripe.Name = "Ink"
   stripe.BorderSizePixel = 0
   stripe.BackgroundColor3 = Color3.new(1,1,1)
   local span=spanAt(i-1,round)
   stripe.Position = UDim2.fromScale((1-span)/2,(i-1)/#lines)
   stripe.Size = UDim2.new(span,0,1/#lines,1)
   local gradient = Instance.new("UIGradient")
   gradient.Color = colors
   gradient.Parent = stripe
   stripe.Parent = canvas
  end
 end
 canvas.Parent = parent
 return canvas
end
return Icons
