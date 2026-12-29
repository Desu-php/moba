--!strict
-- Wait for the host's actual choice. Classic and authored maps must not
-- allocate art, change lighting or install a valley update loop.
local Run = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ctrl = script.Parent.Controllers
local Rounds = require(ctrl.RoundController)

local function mount(stage: Rounds.Field)
if not stage.valley or stage.map:GetAttribute("AuthoredSurvivalMap") then return end
local Plan = require(Shared.Game.ValleyPlan)
local Rules = require(Shared.Combat.CombatCameraRules)
local layout = require(ctrl.ValleyScenery)
local Media = require(ctrl.LocalRigMedia)
local Surface = require(ctrl.ValleySurface)
local Water = require(ctrl.ValleyWater)
local Fallback = require(ctrl.ValleyFallback)
local storage = ctrl:WaitForChild("ValleyMedia")
local sizes = storage:WaitForChild("Metrics")
if not stage.active then return end
local ground,arena = stage.ground,stage.arena
local origin = arena.Position+Vector3.yAxis*arena.Size.Y*.5
local art = Instance.new("Folder")
art.Name,art.Parent = "ValleyArt",workspace
local rgb = Color3.fromRGB


local lighting: {[string]: any} = {
	ClockTime=Lighting.ClockTime, Brightness=Lighting.Brightness, Ambient=Lighting.Ambient,
	OutdoorAmbient=Lighting.OutdoorAmbient, ColorShift_Top=Lighting.ColorShift_Top,
	FogColor=Lighting.FogColor, FogStart=Lighting.FogStart, FogEnd=Lighting.FogEnd,
	ExposureCompensation=Lighting.ExposureCompensation, GlobalShadows=Lighting.GlobalShadows,
}
Lighting.ClockTime, Lighting.Brightness, Lighting.GlobalShadows = 14.1,2.04,true
Lighting.Ambient,Lighting.OutdoorAmbient = rgb(119,135,151),rgb(155,164,171)
Lighting.ColorShift_Top,Lighting.ExposureCompensation = rgb(16,10,2),.025
Lighting.FogColor,Lighting.FogStart,Lighting.FogEnd = rgb(177,207,216),170,580
local grade = Instance.new("ColorCorrectionEffect")
grade.Name,grade.TintColor,grade.Contrast,grade.Saturation = "ValleyDay",rgb(255,252,244),.045,.07
grade.Parent=Lighting
local clouds: Clouds? = nil
if not workspace.Terrain:FindFirstChildOfClass("Clouds") then
	local layer=Instance.new("Clouds")
	layer.Name,layer.Cover,layer.Density,layer.Color = "ValleyClouds",.37,.27,rgb(255,248,228)
	layer.Parent=workspace.Terrain
	clouds=layer
end

type Prop = {part: BasePart, frame: CFrame, height: number, radius: number, wind: number, trim: boolean,
	fade: number, children: {BasePart}?}
local scenery = {} :: {Prop}
local hidden: {[BasePart]:number} = {[arena]=arena.LocalTransparencyModifier}
local moving = {} :: {Prop}
local wind: {[string]: number} = {SunBanner=.049,MoonBanner=.049,Tuft=.105,Brush=.037,
	Pine=.012,Maple=.016,Sakura=.021,Bamboo=.032}
local function place(piece: layout.Piece, template: MeshPart?)
	local kit=piece.kit
	local size=(sizes:WaitForChild(kit) :: Vector3Value).Value*piece.scale
	if not stage.active then return end
	local anchor = CFrame.new(origin)*piece.foot
	local frame = anchor*CFrame.new(0,size.Y/2,0)
	local part: BasePart
	local children: {BasePart}?=nil
	if template then
		local p=template:Clone()
		p.Size,p.Color=size,piece.tint
		p.CastShadow=(kit=="Boulder" and size.Y>2.7) or kit=="WatchHouse" or kit=="RockGate"
			or kit=="CedarGate" or kit=="Sakura" or kit=="Maple" or kit=="Pine"
		part=p
	else
		local p=Fallback(kit,size)
		if not p then return end
		local components={} :: {BasePart}
		for _,child in p:GetChildren() do
			if child:IsA("BasePart") then
				child.CFrame=frame*child.CFrame
				table.insert(components,child)
			end
		end
		children=components
		part=p
	end
	part.Name,part.CFrame,part.Anchored=kit,frame,true
	part.Parent=art
	if piece.cover then
		local block=ground:FindFirstChild("ValleyCover"..piece.cover)
		if block and block:IsA("BasePart") then
			hidden[block]=block.LocalTransparencyModifier
			block.LocalTransparencyModifier=1
		end
	end
	local sway=if template then wind[kit] or 0 else 0
	local small=kit=="Tuft" or kit=="Brush" or kit=="Bamboo" or kit=="SunLamp" or kit=="MoonLamp"
	if small or sway~=0 or size.Y>5.6 then
		table.insert(scenery,{part=part,frame=frame,height=size.Y,radius=size.Magnitude*.5,
			wind=sway,trim=small,fade=0,children=children} :: Prop)
	end
end

-- Project the tops of foreground scenery onto the playable ground. Never
-- consult enemy positions, so a hidden unit cannot make a tree fade.
local function occlusion(info: Prop, eye: Vector3): number
	local p=info.frame.Position-origin
	local h=p.Y+info.height*.5
	if h<5.6 or eye.Y>265 then return 0 end
	local t=math.min(.97,h/math.max(eye.Y,1))
	local u=1/(1-t)
	local x,z=(p.X-t*eye.X)*u,(p.Z-t*eye.Z)*u
	if Plan.contains(x,z,5) or Plan.contains((x+p.X)*.5,(z+p.Z)*.5,5) then return .77 end
	return 0
end
local function refresh(camera: Camera, view: Rules.View?)
	table.clear(moving)
	local eye=camera.CFrame.Position
	for _,prop in scenery do
		local p=prop.frame.Position
		local near=(p-eye).Magnitude
		local visible=Rules.intersects(view,p,prop.radius+10)
		local fade=0
		if prop.trim and near>166 then fade=1
		elseif visible then
			fade=occlusion(prop,eye-origin)
			if prop.wind~=0 and near<132 then table.insert(moving,prop) end
		end
		if prop.fade~=fade then
			prop.fade=fade
			prop.part.LocalTransparencyModifier=fade
			if prop.children then
				for _,child in prop.children do child.LocalTransparencyModifier=fade end
			end
		end
	end
end

local stepWater=Water.new(art,origin)
local elapsed,dt,scan=0,0,1
local last: CFrame?=nil
local tickConnection=Run.Heartbeat:Connect(function(delta)
	dt+=delta
	if dt<1/25 then return end
	local camera=workspace.CurrentCamera
	if not camera then return end
	local view=Rules.view(camera)
	elapsed+=dt
	scan+=dt
	local now=camera.CFrame
	if scan>.18 or not last or (last.Position-now.Position).Magnitude>6 or last.LookVector:Dot(now.LookVector)<.98 then
		refresh(camera,view)
		last,scan=now,0
	end
	for _,prop in moving do
		local cf=prop.frame
		local a=math.sin(elapsed*2.1+cf.X*.21+cf.Z*.05)*prop.wind
		local lift=prop.height*.5
		prop.part.CFrame=cf*CFrame.new(0,-lift,0)*CFrame.Angles(0,0,a)*CFrame.new(0,lift,0)
	end
	stepWater(dt,camera,view)
	dt=0
end)
table.insert(stage.cleanup,function()
	tickConnection:Disconnect()
	grade:Destroy()
	if clouds then clouds:Destroy() end
	for key,value in lighting do (Lighting :: any)[key]=value end
	for part,original in hidden do if part.Parent then part.LocalTransparencyModifier=original end end
	art:Destroy()
end)

-- Bake each kit once and discard its empty template after placing all
-- copies. MeshParts retain shared DataModel content for the round.
Surface.build(art,origin)
if not stage.active then return end
if not art:WaitForChild("ValleySurface"):GetAttribute("Simplified") then
	-- Keep the solid, queried floor. Its visual surface would fight the
	-- painted channel when the camera zooms out for long-range travel.
	arena.LocalTransparencyModifier=1
end
local groups: {[string]: {layout.Piece}} = {}
local order={} :: {string}
for _,piece in layout() do
	if not groups[piece.kit] then groups[piece.kit]={}; table.insert(order,piece.kit) end
	table.insert(groups[piece.kit],piece)
end
local success,texture=pcall(Media.readTexture,storage:WaitForChild("Pixels"))
local reduced=0
for _,kit in order do
	if not art.Parent then return end
	local model: MeshPart?=nil
	if success then
		local ok,loaded=pcall(Media.readMesh,storage:WaitForChild(kit),texture,nil)
		if ok then
			model=loaded
		else
			warn("Valley kit",kit,loaded)
		end
	end
	if not stage.active then
		if model then model:Destroy() end
		return
	end
	if not model then reduced+=1 end
	for _,piece in groups[kit] do place(piece,model) end
	if model then model:Destroy() end
	task.wait()
end
if not stage.active then return end
art:SetAttribute("SimplifiedKits",reduced)
art:SetAttribute("Ready",true)
end

Rounds.WatchField(mount)
