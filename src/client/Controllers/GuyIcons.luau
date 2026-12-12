--!strict
local Encoding=game:GetService("EncodingService")
local tiles=require(script.Parent.GuyIconData)
local size=Vector2.new(768,64)
local atlas:EditableImage?=nil
local fallback:buffer?=nil
local function draw(parent:GuiObject,id:string)
 if id=="GuySix" then id="GuyGate" end
 local offset=(tiles :: any)[id]*64
 if not atlas and not fallback then
  local pixels=Encoding:DecompressBuffer(Encoding:Base64Decode(buffer.fromstring(tiles.data)),Enum.CompressionAlgorithm.Zstd)
  local ok,img=pcall(function()
   local image=assert(game:GetService("AssetService"):CreateEditableImage({Size=size}))
   image:WritePixelsBuffer(Vector2.zero,size,pixels)
   return image
  end)
  if ok then atlas=img else fallback=pixels end
 end
 if atlas then
  local image=Instance.new("ImageLabel")
  image.Size=UDim2.fromScale(1,1);image.BackgroundTransparency=1
  image.ImageContent=Content.fromObject(atlas)
  image.ImageRectOffset=Vector2.new(offset,0);image.ImageRectSize=Vector2.new(64,64)
  image.Parent=parent
  return
 end
 local pixels=assert(fallback)
 for y=0,31 do
  local colors={}
  for x=0,17 do
   local i=4*((2*y+1)*size.X+offset+math.round(x*63/17))
   table.insert(colors,ColorSequenceKeypoint.new(x/17,Color3.fromRGB(buffer.readu8(pixels,i),buffer.readu8(pixels,i+1),buffer.readu8(pixels,i+2))))
  end
  local row=Instance.new("Frame")
  row.BorderSizePixel=0;row.BackgroundColor3=Color3.new(1,1,1)
  row.Position=UDim2.fromScale(0,y/32);row.Size=UDim2.new(1,0,1/32,1)
  local gradient=Instance.new("UIGradient");gradient.Color=ColorSequence.new(colors);gradient.Parent=row
  row.Parent=parent
 end
end
return {draw=draw}
