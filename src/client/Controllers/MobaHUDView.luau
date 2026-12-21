--!strict
local View = {}
View.Background = Color3.fromRGB(20, 24, 29)
View.Card = Color3.fromRGB(35, 41, 47)
View.Gold = Color3.fromRGB(224, 182, 102)
View.Text = Color3.fromRGB(229, 229, 220)
function View.frame(parent: Instance, name: string, size: UDim2, position: UDim2): Frame
	local f = Instance.new("Frame"); f.Name = name; f.Size = size; f.Position = position
	f.BackgroundColor3 = View.Background; f.BorderSizePixel = 0; f.Parent = parent; return f
end
function View.label(parent: Instance, name: string, size: UDim2, position: UDim2, textSize: number): TextLabel
	local t = Instance.new("TextLabel"); t.Name = name; t.Size = size; t.Position = position
	t.BackgroundTransparency = 1; t.Font = Enum.Font.GothamMedium; t.TextSize = textSize; t.TextColor3 = View.Text
	t.Text = ""; t.TextTruncate = Enum.TextTruncate.AtEnd; t.Parent = parent; return t
end
function View.border(parent: GuiObject, color: Color3)
	local stroke = Instance.new("UIStroke"); stroke.Color = color; stroke.Transparency = .35; stroke.Parent = parent
end
-- The round seals share the same art, rank state and key bindings as the spellbooks.
local Layout = require(script.Parent.HUDLayout)
View.Ink = Color3.fromRGB(13, 21, 34)
View.Brass = Color3.fromRGB(222, 173, 94)
View.Ember = Color3.fromRGB(246, 101, 51)
local cyan = Color3.fromRGB(102, 228, 244)
local muted = Color3.fromRGB(115, 131, 156)
local numerals = {"I","II","III","IV","V","VI","VII","VIII","IX","X"}
function View.round(object: GuiObject, radius: number?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = if radius then UDim.new(0,radius) else UDim.new(1,0)
	corner.Parent = object
end

function View.rim(object: GuiObject, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = object
	return stroke
end

function View.tint(object: GuiObject, top: Color3, bottom: Color3)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Rotation = 90
	gradient.Parent = object
end

function View.fit(label: TextLabel, size: number)
	label.TextTruncate = Enum.TextTruncate.None
	label.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = size
	cap.Parent = label
end

function View.skill(panel: Frame, name: string, index: number): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	-- The bottom of the key badge is part of the clickable area.
	button.Size = UDim2.fromOffset(Layout.SkillSize,Layout.SkillSize+13)
	button.Visible = false
	button:SetAttribute("SkillIndex",index)
	local shadow = View.frame(button,"Shadow",UDim2.fromOffset(62,62),UDim2.fromOffset(-3,-2))
	shadow.BackgroundColor3 = View.Ink
	View.round(shadow)
	local disc = View.frame(button,"Disc",UDim2.fromOffset(56,56),UDim2.new())
	disc.BackgroundColor3 = View.Ink
	View.round(disc)
	View.rim(disc,View.Brass,1.5)
	local art = View.frame(button,"Symbol",UDim2.fromOffset(50,50),UDim2.fromOffset(3,3))
	art.BackgroundTransparency = 1
	art:SetAttribute("RoundArt",true)
	local dim = View.frame(button,"Dim",art.Size,art.Position)
	dim.ZIndex = 2
	dim.BackgroundColor3 = View.Ink
	dim.BackgroundTransparency = .52
	dim.Visible = false
	View.round(dim)
	local key = View.label(button,"Key",UDim2.fromOffset(23,23),UDim2.new(.5,0,0,57),16)
	key.AnchorPoint = Vector2.new(.5,.5)
	key.Font = Enum.Font.GothamBold
	key.BackgroundTransparency = 0
	key.BackgroundColor3 = View.Ink
	key.TextColor3 = Color3.new(1,1,1)
	key.ZIndex = 4
	View.round(key)
	View.rim(key,View.Brass,1)
	View.fit(key,16)
	local rank = View.label(button,"Rank",UDim2.fromOffset(22,16),UDim2.new(1,-17,0,0),11)
	rank.TextColor3 = Color3.fromRGB(255,223,158)
	rank.Font = Enum.Font.GothamBold
	rank.BackgroundColor3 = View.Ink
	rank.BackgroundTransparency = .04
	rank.ZIndex = 3
	View.round(rank,6)
	View.fit(rank,11)
	local seal = View.frame(button,"Book",disc.Size,disc.Position)
	seal.BackgroundTransparency = 1
	seal.ZIndex = 4
	seal.Visible = false
	local hint = View.label(button,"Hint",UDim2.fromOffset(64,17),UDim2.fromOffset(-4,33),12)
	hint.Font = Enum.Font.GothamBold
	hint.BackgroundTransparency = .04
	hint.BackgroundColor3 = View.Ink
	hint.TextColor3 = Color3.fromRGB(255,215,139)
	hint.ZIndex = 3
	hint.Visible = false
	View.fit(hint,12)
	View.round(hint,5)
	for _,field in {"Name","Status"} do
		local label = View.label(button,field,UDim2.new(),UDim2.new(),12)
		label.Visible = false
	end
	button.Parent = panel
	return button
end

function View.skillState(button: TextButton, active: boolean, selected: boolean, book: boolean, rank: number, disabled: boolean)
	local color = if selected then cyan elseif active then View.Ember elseif disabled then muted else View.Brass
	local rim = (button:FindFirstChild("Disc") :: Frame):FindFirstChildOfClass("UIStroke")
	if rim then rim.Color = color end
	local shadow = button:FindFirstChild("Shadow") :: Frame
	shadow.BackgroundColor3 = if selected or active then color:Lerp(View.Ink,.32) else View.Ink
	local key = button:FindFirstChild("Key") :: TextLabel
	local ring = key:FindFirstChildOfClass("UIStroke")
	if ring then ring.Color = color end
	key.BackgroundColor3 = if selected or active then color else View.Ink
	key.TextColor3 = if selected or active then View.Ink else Color3.new(1,1,1)
	local medal = button:FindFirstChild("Rank") :: TextLabel
	medal.Visible = rank > 0
	medal.Text = numerals[rank] or tostring(rank)
	local seal = button:FindFirstChild("Book") :: Frame
	seal.Visible = book
	if rank > 0 then
		local compact = seal.Size.X.Offset < Layout.SkillSize
		if book and seal:GetAttribute("Wide") then
			medal.Position = if compact then UDim2.fromOffset(18.5,41) else UDim2.fromOffset(41,54)
		else
			medal.Position = if compact then UDim2.fromOffset(36,2) else UDim2.new(1,-17,0,0)
		end
	end
	local dim = button:FindFirstChild("Dim") :: Frame
	local clock = (button:FindFirstChild("Symbol") :: Frame):FindFirstChild("Cooldown")
	dim.Visible = disabled and not active and not selected and not (clock and clock:IsA("Frame") and clock.Visible)
	local hint = button:FindFirstChild("Hint") :: TextLabel
	local action = button:GetAttribute("ActionHint")
	hint.Visible = typeof(action) == "string"
	hint.Text = if typeof(action) == "string" then action else ""
end

-- Secondary seals share the art and input state with the main row. Put
-- the letter on the lower left to leave the middle free for cooldowns.
function View.bookSkill(deck: Frame, key: string): TextButton
	local button = View.skill(deck,key,0)
	button:SetAttribute("SkillIndex",nil)
	button.Size = UDim2.fromOffset(Layout.DeckStep,68)
	local shadow = button:FindFirstChild("Shadow") :: Frame
	shadow.Size = UDim2.fromOffset(48,48)
	shadow.Position = UDim2.fromOffset(6,0)
	local disc = button:FindFirstChild("Disc") :: Frame
	disc.Size = UDim2.fromOffset(44,44)
	disc.Position = UDim2.fromOffset(8,2)
	local art = button:FindFirstChild("Symbol") :: Frame
	art.Size = UDim2.fromOffset(39,39)
	art.Position = UDim2.fromOffset(10.5,4.5)
	local dim = button:FindFirstChild("Dim") :: Frame
	dim.Size = art.Size
	dim.Position = art.Position
	local hotkey = button:FindFirstChild("Key") :: TextLabel
	hotkey.Size = UDim2.fromOffset(21,21)
	hotkey.Position = UDim2.fromOffset(11,38)
	hotkey.Text = key
	local caption = View.label(button,"Caption",UDim2.fromOffset(60,15),UDim2.fromOffset(0,51),13)
	caption.Font = Enum.Font.GothamBold
	caption.TextColor3 = Color3.fromRGB(133,211,255)
	View.fit(caption,13)
	View.skillState(button,false,false,false,0,false)
	return button
end

-- Remember the rank while a slot is hidden so its first unlock also flashes.
function View.showRank(button: GuiObject, hero: string, rank: number)
 local previous = button:GetAttribute("ShownRank")
 if button:GetAttribute("RankOwner") == hero and rank == previous then return end
 if button:GetAttribute("RankOwner") == hero and typeof(previous) == "number" and rank > previous then
  local border = (button:FindFirstChild("Disc") or button):FindFirstChildOfClass("UIStroke")
  if border then
   border.Thickness = 3
   game:GetService("TweenService"):Create(border,TweenInfo.new(.55),{Thickness=1.5}):Play()
  end
 end
 button:SetAttribute("RankOwner",hero)
 button:SetAttribute("ShownRank",rank)
end
export type Portrait = { viewport: ViewportFrame, source: Model?, copy: Model?, appearance: string,
 generation:number,pending:string?,pendingSource:Model?,hero:string? }
function View.portrait(parent: Instance, size: UDim2, position: UDim2): Portrait
	local viewport = Instance.new("ViewportFrame"); viewport.Name = "Portrait"; viewport.Size = size; viewport.Position = position
	viewport.BackgroundColor3 = View.Card; viewport.BorderSizePixel = 0; viewport.LightDirection = Vector3.new(-1,-1,-2)
	viewport.Ambient = Color3.fromRGB(180,180,180); viewport.Parent = parent
	return { viewport = viewport, source = nil, copy = nil, appearance = "",generation=0,pending=nil,pendingSource=nil }
end
local function clearBust(viewport: ViewportFrame)
	for _,child in viewport:GetChildren() do
		if child:IsA("WorldModel") or child:IsA("Camera") then child:Destroy() end
	end
end
-- The server outfit version is stable while the client's meshes and eyes change.
local function portraitKey(source: Model?, costume: Instance?, hero: string?): string
 if not source then return "" end
 local version=tostring(source:GetAttribute("HeroAppearanceVersion"))
 if hero~="Madara" or not costume then return version end
 local rank=if source:GetAttribute("MadaraEye") then source:GetAttribute("MadaraEyeRank") or 1 else 0
 return version..(if costume:GetAttribute("MadaraDetailed") then ":mesh:" else ":fallback:")..tostring(rank)
end
function View.updatePortrait(portrait: Portrait, source: Model?)
	local costume = if source then source:FindFirstChild("HeroAppearance") else nil
 local owner=if source then game:GetService("Players"):GetPlayerFromCharacter(source) else nil
 local heroValue=if owner then owner:GetAttribute("HeroId") else if source then source:GetAttribute("HeroId") else nil
 local hero=if typeof(heroValue)=="string" then heroValue else nil
 if portrait.hero~=hero then
  portrait.generation+=1
  clearBust(portrait.viewport)
  portrait.hero=hero
  portrait.copy=nil
  portrait.source=nil
  portrait.pending=nil
  portrait.pendingSource=nil
 end
 if source and hero and source:GetAttribute("HeroId")~=hero then return end
 local appearance=portraitKey(source,costume,hero)
	if portrait.source == source and portrait.appearance == appearance and (not source or portrait.copy) then
  if portrait.pending then portrait.generation+=1;portrait.pending=nil;portrait.pendingSource=nil end
  return
 end
	if not source then
  portrait.generation+=1;portrait.pending=nil;portrait.pendingSource=nil
  portrait.source=nil;portrait.appearance="";portrait.copy=nil;clearBust(portrait.viewport);return
 end
 -- Keep the current portrait through partial replication and texture loading.
 if not costume or costume:GetAttribute("AppearanceVersion")~=source:GetAttribute("HeroAppearanceVersion") then return end
 if (hero=="Itachi" or hero=="Zabuza" or hero=="Neji" or hero=="Guy" or hero=="Madara" or hero=="Obito" or hero=="Nagato" or hero=="Kakashi") and costume:GetAttribute("AppearanceForm")~=hero then return end
 local count=costume:GetAttribute("AppearanceParts")
 local descendants=costume:GetAttribute("AppearanceDescendants")
 if typeof(count)~="number" or #costume:GetChildren()<count or typeof(descendants)~="number" or #costume:GetDescendants()<descendants then return end
 if portrait.pendingSource==source and portrait.pending==appearance then return end
 if hero=="Madara" then
  require(script.Parent.MadaraCostume).dress(source,costume)
  if not costume:FindFirstChildWhichIsA("BasePart") then return end
  appearance=portraitKey(source,costume,hero)
 end
	local head = source:FindFirstChild("Head"); if not head or not head:IsA("BasePart") then portrait.source = nil; return end
 portrait.generation+=1;local generation=portrait.generation
 portrait.pending=appearance;portrait.pendingSource=source
 -- A fixed cosmetic bust keeps combat poses, helper clones and live effects out of the portrait.
 local copy=Instance.new("Model");copy.Name="HeroPortrait";copy:SetAttribute("HeroId",hero)
 local upper=source:FindFirstChild("UpperTorso")
 local torsoHeight=if upper and upper:IsA("BasePart") then upper.Size.Y else 1.6
 local headY=torsoHeight/2+head.Size.Y/2+.1
 local frames: {[string]: CFrame}={Head=CFrame.new(0,headY,0),UpperTorso=CFrame.identity,
  LowerTorso=CFrame.new(0,-1,0),LeftUpperArm=CFrame.new(-1.5,.1,0),RightUpperArm=CFrame.new(1.5,.1,0)}
 local kurama=costume:GetAttribute("AppearanceForm")=="Kurama"
 local complete=source:GetAttribute("HeroId")=="Sasuke" and ((source:GetAttribute("SusanooForm") or 0) :: number)>=3
 if kurama or complete then frames.HumanoidRootPart=CFrame.identity end
 local function visualClone(original: BasePart, frame: CFrame): BasePart
  local part=original:Clone()
  local target=original:GetAttribute("AppearanceTransparency")
  if typeof(target)=="number" then part.Transparency=target end
  for _,child in part:GetDescendants() do
   if not child:IsA("DataModelMesh") and not child:IsA("Decal") and not child:IsA("SurfaceAppearance") then child:Destroy() end
  end
  part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false
  part.LocalTransparencyModifier=0;part.CFrame=frame;part.Parent=copy;return part
 end
 if hero=="Obito" then
  local rig=costume:FindFirstChild("ObitoStoreRig")
  if rig and rig:IsA("Model") then
   for _,item in rig:GetChildren() do
    if item:IsA("BasePart") then
     local frame=item:GetAttribute("PortraitFrame")
     if typeof(frame)=="CFrame" then
      local part=visualClone(item,frame)
      if part.Name=="Head" then headY=frame.Y end
      for _,child in part:GetChildren() do
       if child:IsA("Decal") then child.LocalTransparencyModifier=0 end
      end
     end
    elseif item:IsA("Clothing") or item:IsA("Humanoid") then
     local child=item:Clone()
     child:ClearAllChildren()
     child.Parent=copy
    end
   end
  end
 else
  for name,frame in frames do
   local original=source:FindFirstChild(name)
   if original and original:IsA("BasePart") then visualClone(original,frame) end
  end
  if costume then for _,original in costume:GetChildren() do
   if not original:IsA("BasePart") then continue end
   local body=original:GetAttribute("CosmeticBody");local offset=original:GetAttribute("CosmeticOffset")
   if typeof(body)=="string" and frames[body] and typeof(offset)=="CFrame" then visualClone(original,frames[body]*offset) end
  end end
  for _,item in source:GetChildren() do if item:IsA("Shirt") or item:IsA("Pants") then item:Clone().Parent=copy end end
  local sourceHumanoid=source:FindFirstChildOfClass("Humanoid")
  if sourceHumanoid then
   local humanoid=sourceHumanoid:Clone();humanoid:ClearAllChildren();humanoid.AutomaticScalingEnabled=false
   humanoid.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None;humanoid.Parent=copy
  end
 end
 local world=Instance.new("WorldModel");copy.Parent=world
 local camera=Instance.new("Camera");camera.FieldOfView=35
 camera.CFrame=CFrame.lookAt(Vector3.new(0,headY+.3,-4.8),Vector3.new(0,headY-.25,0))
 if complete then camera.CFrame=CFrame.lookAt(Vector3.new(0,14.3,-7),Vector3.new(0,13.8,0)) end
 if kurama then
  -- Frame the fox's face, rather than the invisible humanoid head inside its body.
  local config=require(game:GetService("ReplicatedStorage").Shared.Config.KuramaAvatarConfig)
  local lift=Vector3.new(0,config.Lift,0)
  camera.CFrame=CFrame.lookAt(Vector3.new(0,2,-12)*config.Scale+lift,Vector3.new(0,.8,-2)*config.Scale+lift)
 end
 -- Build and preload a replacement off-screen, then swap in one non-yielding step.
 task.spawn(function()
  -- Locally generated parts already own their loaded mesh or fallback.
  local ready=hero=="Madara" or pcall(function() game:GetService("ContentProvider"):PreloadAsync({copy}) end)
  if not ready or portrait.generation~=generation or not portrait.viewport.Parent or not source.Parent
   or costume.Parent~=source or portraitKey(source,costume,hero)~=appearance or source:GetAttribute("HeroId")~=hero then
   world:Destroy();camera:Destroy()
   if portrait.generation==generation then portrait.pending=nil;portrait.pendingSource=nil end
   return
  end
  clearBust(portrait.viewport)
  world.Parent=portrait.viewport;camera.Parent=portrait.viewport;portrait.viewport.CurrentCamera=camera
  portrait.copy=copy;portrait.source=source;portrait.appearance=appearance;portrait.pending=nil;portrait.pendingSource=nil
 end)
end
return View
