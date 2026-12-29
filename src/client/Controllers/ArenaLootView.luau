--!strict
local I18n = require(script.Parent.Parent.Localization)
local Shared=game.ReplicatedStorage.Shared
local A=require(Shared.Game.ArenaRules)
local L=require(Shared.Game.ArenaLoot)
local items=require(Shared.Config.ItemConfig).Items
local origin=require(Shared.Config.MapConfig).Origin+Vector3.yAxis
local V=require(script.Parent.MobaHUDView)
local Icons=require(script.Parent.ItemIcons)
local Input=game:GetService("UserInputService")
local Tween=game:GetService("TweenService")
local me=game:GetService("Players").LocalPlayer
local View={}
local function color(tier:number):Color3 return Color3.fromHex(L.Colors[tier]) end
function View.icon(parent:Frame,id:string?)
 if parent:GetAttribute("Item")==id then return end
 parent:SetAttribute("Item",id)
 parent:ClearAllChildren()
 parent.Visible=id~=nil
 if not id then return end
 parent:SetAttribute("RoundArt",true)
 V.round(parent)
 Icons.draw(parent,id)
 V.rim(parent,color(L.Tier[id]),1.6)
end
local function anchor(parent:Instance,pos:Vector3,size:Vector3):Part
 local part=Instance.new("Part")
 part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false
 part.CastShadow=false;part.Transparency=1;part.Size=size;part.Position=pos
 part.Parent=parent
 return part
end
local function draw(parent:Instance,pos:Vector3,id:string?):Folder
 local tier=if id then L.Tier[id] else 5
 local c=color(tier)
 local root=Instance.new("Folder")
 root.Name=id or "Warning";root.Parent=parent
 local width=if tier==5 then 9 else 6
 local base=anchor(root,pos+Vector3.yAxis*.16,Vector3.new(width,.05,width))
 local gui=Instance.new("SurfaceGui")
 gui.Face=Enum.NormalId.Top;gui.CanvasSize=Vector2.new(192,192)
 gui.LightInfluence=0;gui.Parent=base
 local ring=V.frame(gui,"Seal",UDim2.fromOffset(164,164),UDim2.fromOffset(14,14))
 ring.BackgroundColor3=V.Ink;ring.BackgroundTransparency=.34
 V.round(ring);V.rim(ring,c,5)
 local inner=V.frame(ring,"Inner",UDim2.fromOffset(112,112),UDim2.fromOffset(26,26))
 inner.BackgroundColor3=c;inner.BackgroundTransparency=.73
 V.round(inner);V.rim(inner,c,3)
 for i=1,12 do
  local a=math.pi*i/6
  local glyph=V.frame(ring,"Rune",UDim2.fromOffset(if i%3==0 then 14 else 6,12),
   UDim2.fromOffset(82+68*math.cos(a),82+68*math.sin(a)))
  glyph.AnchorPoint=Vector2.new(.5,.5);glyph.Rotation=30*i+45;glyph.BackgroundColor3=c
 end
 if tier>=3 then
  Tween:Create(inner,TweenInfo.new(.85,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),{BackgroundTransparency=.32}):Play()
 end
 if tier==5 then
  Tween:Create(ring,TweenInfo.new(9,Enum.EasingStyle.Linear,Enum.EasingDirection.In,-1),{Rotation=360}):Play()
  local ray=anchor(root,pos+Vector3.yAxis*8,Vector3.new(16,1.3,1.3))
  ray.Shape=Enum.PartType.Cylinder;ray.Orientation=Vector3.new(0,0,90)
  ray.Color=c;ray.Material=Enum.Material.Neon;ray.Transparency=.64
 end
 local sparks=Instance.new("ParticleEmitter")
 sparks.Texture="rbxasset://textures/particles/sparkles_main.dds"
 sparks.Color=ColorSequence.new(c);sparks.LightEmission=.8
 sparks.Size=NumberSequence.new(.5+.12*tier,0)
 sparks.Lifetime=NumberRange.new(.65,1.35);sparks.Speed=NumberRange.new(2,4)
 sparks.Rate=2*tier;sparks.Parent=base
 if id then
  local tag=Instance.new("BillboardGui")
  tag.Size=UDim2.fromOffset(if tier==5 then 53 else 43,57)
  tag.StudsOffsetWorldSpace=Vector3.yAxis*2.65;tag.MaxDistance=200
  tag.LightInfluence=0;tag.Parent=base
  local face=V.frame(tag,"Artifact",UDim2.fromOffset(34,34),UDim2.fromScale(.5,.36))
  face.AnchorPoint=Vector2.new(.5,.5)
  View.icon(face,id)
  local grade=V.label(tag,"Tier",UDim2.new(1,0,0,15),UDim2.fromOffset(0,39),12)
  grade.Text=string.rep("◆",tier);grade.TextColor3=c;grade.TextStrokeTransparency=.08
  V.fit(grade,12)
  Tween:Create(tag,TweenInfo.new(1,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
   {StudsOffsetWorldSpace=Vector3.yAxis*3.3}):Play()
 end
 return root
end
local function card(parent:Frame,x:number)
 local box=V.frame(parent,"Card",UDim2.fromOffset(210,112),UDim2.fromOffset(x,4))
 box.BackgroundColor3=V.Card;V.round(box,8)
 local icon=V.frame(box,"Face",UDim2.fromOffset(30,30),UDim2.fromOffset(9,7))
 local tag=V.label(box,"Rarity",UDim2.fromOffset(156,14),UDim2.fromOffset(47,4),12)
 local name=V.label(box,"Name",UDim2.fromOffset(156,21),UDim2.fromOffset(47,18),15)
 local desc=V.label(box,"Stats",UDim2.fromOffset(196,67),UDim2.fromOffset(7,40),14)
 desc.TextWrapped=true;name.Font=Enum.Font.GothamBold
 for _,t in {tag,name,desc} do V.fit(t,t.TextSize);t.TextXAlignment=Enum.TextXAlignment.Left end
 return box,function(id:string,label:string)
  local tier=L.Tier[id]
  View.icon(icon,id)
  tag.TextColor3=color(tier);I18n.set(tag, label.."  ·  "..L.Names[tier])
  I18n.set(name, items[id].Name);I18n.set(desc, items[id].Description)
 end
end
function View.mount(gui:ScreenGui,state:Instance,panel:Frame)
 local box=V.frame(gui,"Compare",UDim2.fromOffset(434,164),UDim2.fromScale(.5,.74))
 box.AnchorPoint=Vector2.new(.5,1);box.BackgroundColor3=V.Ink;box.Visible=false
 V.round(box,10)
 local scale=Instance.new("UIScale",box)
 local _,current=card(box,4)
 local second,found=card(box,220)
 local swap=Instance.new("TextButton")
 swap.Name="Exchange";swap.Size=UDim2.fromOffset(206,38);swap.Position=UDim2.fromOffset(114,121)
 swap.Font=Enum.Font.GothamBold;swap.TextSize=16;swap.TextColor3=V.Ink
 swap.BorderSizePixel=0;swap.Parent=box;V.round(swap,7)
 local selected:Vector3Value?=nil
 local equipped:string?=nil
 local function request()
  local node=selected
  if not node or not node.Parent or not gui.Enabled or not box.Visible or panel.Visible
   or Input:GetFocusedTextBox() or game:GetService("GuiService").MenuIsOpen then return end
  local remote=node.Parent:FindFirstChild("Exchange")
  if remote and remote:IsA("RemoteEvent") then remote:FireServer(node,equipped,state:GetAttribute("RoundId")) end
 end
 swap.Activated:Connect(request)
 Input.InputBegan:Connect(function(input,busy)
  if not busy and input.KeyCode==Enum.KeyCode.F then request() end
 end)
 local shown:{[Vector3Value]:Folder}={}
 local warning:Folder?=nil
 local container:Folder?=nil
 return function(active:boolean,now:number,left:number,own:string?):number?
  local folder=if active then state:FindFirstChild("ArenaLoot") else nil
  local root=container
  if not folder then
   if root then root:Destroy();container=nil;table.clear(shown);warning=nil end
   box.Visible=false;selected=nil;return nil
  end
  if not root then root=Instance.new("Folder");root.Name="LocalArtifacts";root.Parent=workspace;container=root end
  assert(root)
  local untilEvent:number?=nil
  for _,t in L.Events do
   local seconds=t-(A.Duration-left)
   if seconds>0 and seconds<=L.Warning then untilEvent=math.ceil(seconds) end
  end
  if untilEvent and not warning then warning=draw(root,origin,nil)
  elseif not untilEvent and warning then warning:Destroy();warning=nil end
  for node,object in shown do
   if not node.Parent or object:GetAttribute("Point")~=node.Value then object:Destroy();shown[node]=nil end
  end
  local char=me.Character
  local body=char and char:FindFirstChild("HumanoidRootPart")
  local pos=if body and body:IsA("BasePart") and char and L.canTake(char) then body.Position else nil
  local nearest:Vector3Value?=nil
  local distance=L.Reach
  for _,node in folder:GetChildren() do
   if not node:IsA("Vector3Value") then continue end
   local id=node:GetAttribute("Item")
   if typeof(id)~="string" or not L.Tier[id] then continue end
   if not shown[node] then
    local art=draw(root,node.Value,id)
    art:SetAttribute("Point",node.Value);shown[node]=art
   end
   if pos and own and own~=id and not panel.Visible then
    local diff=(pos-node.Value).Magnitude
    if diff<=distance then nearest=node;distance=diff end
   end
  end
  selected=nearest;equipped=own
  box.Visible=nearest~=nil
  if nearest and own then
   local size=gui.AbsoluteSize
   local phone=Input.PreferredInput==Enum.PreferredInput.Touch
   -- Leave the centre, the event banner and the movement stick clear on phones.
   local stacked=phone and size.X>=size.Y
   box.AnchorPoint=if stacked then Vector2.zero else Vector2.new(.5,1)
   box.Size=if stacked then UDim2.fromOffset(218,282) else UDim2.fromOffset(434,164)
   second.Position=if stacked then UDim2.fromOffset(4,120) else UDim2.fromOffset(220,4)
   swap.Position=if stacked then UDim2.fromOffset(6,236) else UDim2.fromOffset(114,121)
   swap.Size=UDim2.fromOffset(206,if stacked then 42 else 38)
   scale.Scale=if stacked then math.min(1,(size.Y*.60-5)/282,size.X*.28/218)
    else math.min(1,(size.X-28)/434,size.Y/490)
   box.Position=if stacked then UDim2.fromOffset(8,5) else UDim2.new(.5,0,1,-math.min(184,size.Y*.32))
   local id=tostring(nearest:GetAttribute("Item"))
   local cd=math.ceil(((nearest:GetAttribute("Ready") or 0)::number)-now)
   current(own,"Надето")
   found(id,if cd>0 then "КД "..cd.." с" else "Найдено")
   swap.BackgroundColor3=color(L.Tier[id]);I18n.set(swap, if phone then "Заменить" else "Заменить   [F]")
  end
  return untilEvent
 end
end
return View
