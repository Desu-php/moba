--!strict
local Encoding=game:GetService("EncodingService")
-- Both 48 px sheets and 64 px strips use one lazily decoded image per hero.
local function new(tiles:any,stripLength:number?)
 local side=if stripLength then 64 else 48
 local columns=stripLength or 8
 local size=Vector2.new(columns*side,if stripLength then side else 3*side)
 local atlas:EditableImage?=nil
 local fallback:buffer?=nil
 local function draw(parent:GuiObject,id:string)
  local tile=tiles[id] or 0
  local offset=tile%columns*side
  local rowStart=math.floor(tile/columns)*side
  if not atlas and not fallback then
   local pixels=Encoding:DecompressBuffer(Encoding:Base64Decode(buffer.fromstring(tiles.data)),Enum.CompressionAlgorithm.Zstd)
   local ok,img=pcall(function()
    local image=assert(game:GetService("AssetService"):CreateEditableImage({Size=size}))
    image:WritePixelsBuffer(Vector2.zero,size,pixels)
    return image
   end)
   if ok then atlas=img else fallback=pixels end
  end
  local round=parent:GetAttribute("RoundArt")==true
  if atlas then
   local image=Instance.new("ImageLabel")
   image.Size=UDim2.fromScale(1,1);image.BackgroundTransparency=1
   image.ImageContent=Content.fromObject(atlas)
   image.ImageRectOffset=Vector2.new(offset,rowStart);image.ImageRectSize=Vector2.new(side,side)
   if round then Instance.new("UICorner",image).CornerRadius=UDim.new(1,0) end
   image.Name="AbilityArt";image.Parent=parent
   return
  end
  local pixels=assert(fallback)
  for y=0,31 do
   -- Match the round crop even when EditableImage is unavailable.
   local span=if round then math.sqrt(1-((y+.5)/16-1)^2) else 1
   local left=(1-span)/2
   local colors={}
   for x=0,17 do
    local i=4*((rowStart+math.floor((y+.5)*side/32))*size.X+offset+math.round((left+span*x/17)*(side-1)))
    table.insert(colors,ColorSequenceKeypoint.new(x/17,Color3.fromRGB(buffer.readu8(pixels,i),buffer.readu8(pixels,i+1),buffer.readu8(pixels,i+2))))
   end
   local row=Instance.new("Frame")
   row.BorderSizePixel=0;row.BackgroundColor3=Color3.new(1,1,1)
   row.Position=UDim2.fromScale(left,y/32);row.Size=UDim2.new(span,0,1/32,1)
   local gradient=Instance.new("UIGradient");gradient.Color=ColorSequence.new(colors);gradient.Parent=row
   row.Parent=parent
  end
 end
 return {draw=draw}
end
return {new=new}
