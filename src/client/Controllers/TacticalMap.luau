--!strict
local HeroViews = require(script.Parent.HeroViews)
-- The map only moves the view. Even during Kamui a landing must be
-- confirmed on the battlefield, where obstacles and targets are visible.
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Gui = game:GetService("GuiService")
local Run = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Shared = Storage:WaitForChild("Shared")
local Sight = require(Shared.Combat.TeamSight)
local CameraRules = require(Shared.Combat.CombatCameraRules)
local CameraConfig = require(Shared.Config.CameraConfig)
local Camera = require(script.Parent.CameraController)
local Visibility = require(script.Parent.KamuiVisibility)
local Rules = require(script.Parent.TacticalMapRules)
local Layout = require(script.Parent.HUDLayout)
local View = require(script.Parent.MobaHUDView)
local player = Players.LocalPlayer
local ally = Color3.fromRGB(80,219,252)
local enemy = Color3.fromRGB(255,109,99)
local white = Color3.fromRGB(247,248,224)
local TacticalMap = {}
local started = false

type Chart = {
	arena: BasePart, size: Vector3, team: string, classic: boolean, boss: boolean, plot: Rules.Plot,
	refresh: (Instance,Model)->(), footprint: (Camera)->(),
}
local function draw(button: TextButton, arena: BasePart, team: string, classic: boolean, boss: boolean): Chart
	local size = arena.Size
	local origin = arena.Position
	local plot = Rules.plot(size.X,size.Z,CameraConfig.Yaw,team=="Red")
	local function point(p: Vector3): UDim2
		return UDim2.fromScale(Rules.project(plot,p.X,p.Z))
	end
	local function mark(name: string, color: Color3, layer: number): Frame
		local f = View.frame(button,name,UDim2.new(),UDim2.fromScale(.5,.5))
		f.AnchorPoint = Vector2.new(.5,.5)
		f.BackgroundColor3 = color
		f.ZIndex = layer
		return f
	end
	local function line(name: string, a: Vector3, b: Vector3, color: Color3, width: number, overlap: number)
		local delta = b-a
		local segment = mark(name,color,3)
		segment.Size = UDim2.new((delta.Magnitude+overlap)/plot.span,0,width/plot.span,if width==0 then 1 else 0)
		segment.Position = point((a+b)*.5)
		segment.Rotation = CameraConfig.Yaw+math.deg(math.atan2(delta.Z,delta.X))
	end
	local function road(route: {{number}}, width: number)
		for i=2,#route do
			local a,b = route[i-1],route[i]
			line("Road",Vector3.new(a[1],0,a[2]),Vector3.new(b[1],0,b[2]),Color3.fromRGB(165,151,116),width,width*.6)
		end
	end
	if classic then
		local config = require(Shared.Config.MapConfig)
		local plan = require(Shared.Game.MapSceneryPlan)
		local terrain = mark("Arena",Color3.fromRGB(29,48,53),1)
		terrain.Size = UDim2.fromScale(size.X/plot.span,size.Z/plot.span)
		terrain.Rotation = CameraConfig.Yaw
		line("Road",-Vector3.zAxis*size.Z*.48,Vector3.zAxis*size.Z*.48,Color3.fromRGB(46,104,130),32,32*.6)
		for _,camp in plan.Camps do
			local f = mark("Camp",View.Gold,3)
			f.Position = point(Vector3.new(camp[1],0,camp[2]))
			f.Size = UDim2.new(.01,1,.01,1)
			f.Rotation = 45
		end
		for _,lane in config.LaneOrder do road(plan.Routes[lane],config.LaneWidth) end
	else
		local valley = require(Shared.Game.ValleyPlan)
		-- The solid floor extends under cliffs. Outline only the playable
		-- corridor above the sight discs, and tint the two approaches below.
		local edge = Color3.fromRGB(132,142,131)
		for i=2,#valley.Edge do
			local a,b = valley.Edge[i-1],valley.Edge[i]
			local slices = math.max(1,math.ceil(math.abs(b[2]-a[2])/8))
			local step = (b[1]-a[1])/slices
			for j=1,slices do
				local x = a[1]+(j-.5)*step
				local tint = if x<0 then Color3.fromRGB(46,76,63) else Color3.fromRGB(75,55,64)
				local tile = mark("Valley",tint,1)
				tile.Position = point(Vector3.new(x,0,0))
				tile.Size = UDim2.new(step/plot.span,1,2*valley.halfWidth(x)/plot.span,0)
				tile.Rotation = CameraConfig.Yaw
			end
			for _,sign in {-1,1} do
				line("Ridge",Vector3.new(a[1],0,sign*a[2]),Vector3.new(b[1],0,sign*b[2]),edge,0,3)
			end
		end
		for _,trail in valley.Trails do
			for i=2,#trail do
				local a,b=trail[i-1],trail[i]
				line("Trail",Vector3.new(a[1],0,a[2]),Vector3.new(b[1],0,b[2]),
					Color3.fromRGB(126,146,106),valley.TrailWidth,6)
			end
		end
		road(valley.Route,valley.LaneWidth)
		for _,side in {-1,1} do
			line("Road",Vector3.new(side*valley.VillageStartX,0,0),Vector3.new(side*valley.VillageRoadEndX,0,0),
				Color3.fromRGB(165,151,116),valley.VillageRoadWidth,0)
		end
		local reach = valley.halfWidth(0)
		for i=-2,1 do
			local z0,z1 = i*reach/2,(i+1)*reach/2
			line("River",Vector3.new(valley.riverCenter(z0),0,z0),Vector3.new(valley.riverCenter(z1),0,z1),
				Color3.fromRGB(49,146,161),2*valley.riverHalfWidth((z0+z1)*.5),3)
		end
		for i,camp in valley.Camps do
			local encounter = i==#valley.Camps
			if encounter and not boss then continue end
			local f = mark("Camp",if encounter then Color3.fromRGB(255,148,85) else View.Gold,4)
			f.Position = point(Vector3.new(camp[1],0,camp[2]))
			local d = if encounter then .022 else .016
			f.Size = UDim2.new(d,1,d,1)
			f.Rotation = 45
		end
		for _,cover in valley.Covers do
			local f = mark("Cover",View.Ink,3)
			f.Position = point(Vector3.new(cover[1],0,cover[2]))
			local d = 2*cover[3]/plot.span
			f.Size = UDim2.new(d,1,d,1)
			f.Rotation = 45
		end
	end
	local viewport = mark("Camera",white,6)
	viewport.BackgroundTransparency = .88
	View.rim(viewport,white,1)
	local function footprint(cam: Camera)
		local w,h = cam.ViewportSize.X,cam.ViewportSize.Y
		local function ground(x: number, y: number): Vector3?
			local ray = cam:ViewportPointToRay(x,y)
			local distance = CameraRules.planeDistance(ray.Origin.Y,ray.Direction.Y,origin.Y+size.Y*.5)
			return if distance then ray.Origin+ray.Direction*distance-origin else nil
		end
		local top,bottom = ground(w*.5,0),ground(w*.5,h)
		local right = ground(w,h*.5)
		local middle = ground(w*.5,h*.5)
		if not top or not bottom or not right or not middle then viewport.Visible=false; return end
		viewport.Visible = true
		viewport.Position = point((top+bottom)*.5)
		viewport.Size = UDim2.fromScale(2*(right-middle).Magnitude/plot.span,(top-bottom).Magnitude/plot.span)
	end

	-- Nearby sources share a single disc on the small display. This never
	-- influences a hero's visibility or the legal targets for a spell.
	local pool: {Frame} = {}
	local count = 0
	local function pin(name: string, p: Vector3, color: Color3, layer: number, diameter: UDim2)
		count += 1
		if not pool[count] then
			local created=mark(name,color,layer)
			View.round(created)
			pool[count] = created
		end
		local f=pool[count]
		f.Visible = true
		f.Name, f.Position, f.Size = name, point(p-origin), diameter
		f.BackgroundColor3, f.ZIndex = color, layer
	end
	local occupied: {[number]: boolean} = {}
	local function refresh(map: Instance, own: Model)
		local previous = count
		count = 0
		table.clear(occupied)
		for _,source in Sight.sources(own) do
			local relative = source.position-origin
			local x,y = Rules.project(plot,relative.X,relative.Z)
			local key = math.round(x*80)*256+math.round(y*80)
			if occupied[key] then continue end
			occupied[key] = true
			local d = 2*source.radius/plot.span
			pin("Vision",source.position,Color3.fromRGB(57,103,94),2,UDim2.fromScale(d,d))
		end
		for _,name in {"Towers","Bases"} do
			local folder = map:FindFirstChild(name)
			if not folder then continue end
			local d = if name=="Bases" then .05 else .021
			for _,m in folder:GetChildren() do
				if m:GetAttribute("IsDestroyed") then continue end
				local root = m:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					local color = if m:GetAttribute("TeamId")==team then ally else enemy
					pin(name,root.Position,color,4,UDim2.new(d,1,d,1))
				end
			end
		end
		-- Mark the front of each visible wave. Merge nearby dots on the
		-- same side so overlapping melee units don't obscure the lane.
		local npcs = workspace:FindFirstChild("NPCs")
		local waves = if npcs then npcs:FindFirstChild("SurvivalMinions") else nil
		local function units(group: Instance?, guards: boolean)
			if not group then return end
			table.clear(occupied)
			for _,unit in group:GetChildren() do
				if not unit:IsA("Model") or unit:GetAttribute("EntityKind")~="Minion" then continue end
				local side = unit:GetAttribute("TeamId")
				if side~="Red" and side~="Blue" then continue end
				local hp = unit:FindFirstChildOfClass("Humanoid")
				local root = unit:FindFirstChild("HumanoidRootPart")
				if not hp or hp.Health<=0 or not root or not root:IsA("BasePart") or Visibility.hidden(unit) then continue end
				local p = root.Position-origin
				local x,y = Rules.project(plot,p.X,p.Z)
				local key = (math.round(x*60)*256+math.round(y*60))*2 + (if side==team then 0 else 1)
				if occupied[key] then continue end
				occupied[key] = true
				local size = if guards then .015 else .009
				pin(if guards then "Guard" else "Wave",root.Position,if side==team then ally else enemy,4,UDim2.new(size,1,size,1))
			end
		end
		units(waves,false)
		units(workspace:FindFirstChild("BaseGuards"),true)
		for _,m in HeroViews.models() do
			local member = Players:GetPlayerFromCharacter(m)
			local hp = if m then m:FindFirstChildOfClass("Humanoid") else nil
			if not hp or hp.Health<=0 or (member and member:GetAttribute("Spectating"))
				or (member and m:GetAttribute("EntityKind")~="Hero") or not m:GetAttribute("TeamId")
				or m:GetAttribute("RoundId")~=own:GetAttribute("RoundId") then continue end
			local entry = if m==own and Camera.IsTraveling() then m:GetAttribute("ObitoKamuiEntry") else nil
			if typeof(entry)=="Vector3" then
				pin("Entry",entry,View.Gold,8,UDim2.new(.04,3,.04,3))
			elseif not m:GetAttribute("ObitoRealm") and Visibility.presentation(m)<1 then
				local color = if m==own then white elseif m:GetAttribute("TeamId")==team then ally else enemy
				local layer = if m==own then 8 else 5
				local position = m:GetPivot().Position
				pin("Outline",position,View.Ink,layer,UDim2.new(.04,4,.04,4))
				pin("Hero",position,color,layer+1,UDim2.new(.04,2,.04,2))
			end
		end
		for i=count+1,previous do pool[i].Visible = false end
	end
	return {arena=arena, size=size, team=team, classic=classic, boss=boss, plot=plot, refresh=refresh, footprint=footprint}
end

function TacticalMap.Start()
	if started then return end
	started = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "TacticalMap"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 6
	gui.Enabled = false
	local button = Instance.new("TextButton")
	button.Name, button.Text, button.AutoButtonColor = "Browse","",false
	button.BackgroundColor3, button.BackgroundTransparency = View.Ink,.15
	button.BorderSizePixel = 0
	button.ClipsDescendants = true
	button.Parent = gui
	local rim = View.rim(button,View.Brass,1.5)
	local scene: Chart? = nil
	local held: InputObject? = nil
	local function release()
		if not held then return end
		held = nil
		rim.Color = View.Brass
		Camera.MapPoint(nil)
	end
	local function move(input: InputObject)
		local chart = scene
		if not chart or not gui.Enabled or button.AbsoluteSize.X<=0 then release(); return end
		local pixel = Vector2.new(input.Position.X,input.Position.Y)-button.AbsolutePosition
		local x,z = Rules.unproject(chart.plot,pixel.X/button.AbsoluteSize.X,pixel.Y/button.AbsoluteSize.Y)
		Camera.MapPoint(chart.arena.Position+Vector3.new(x,0,z))
	end
	button.InputBegan:Connect(function(input)
		if held or (input.UserInputType~=Enum.UserInputType.Touch and input.UserInputType~=Enum.UserInputType.MouseButton1) then return end
		held = input
		rim.Color = white
		move(input)
	end)
	Input.InputChanged:Connect(function(input:InputObject)
		local drag = held
		if drag and (drag==input or (drag.UserInputType==Enum.UserInputType.MouseButton1
			and input.UserInputType==Enum.UserInputType.MouseMovement)) then move(input) end
	end)
	Input.InputEnded:Connect(function(input)
		if input==held or (held and held.UserInputType==Enum.UserInputType.MouseButton1
			and input.UserInputType==Enum.UserInputType.MouseButton1) then release() end
	end)
	Input.WindowFocusReleased:Connect(release)
	Gui.MenuOpened:Connect(release)
	player.CharacterRemoving:Connect(release)
	require(script.Parent.RoundController).Watch(function()
		release()
		gui.Enabled=false
		scene=nil
		for _,child in button:GetChildren() do if child~=rim then child:Destroy() end end
	end)
	player:GetAttributeChangedSignal("KamuiAiming"):Connect(release)
	local function resize()
		release()
		local width,height = gui.AbsoluteSize.X,gui.AbsoluteSize.Y
		local touch = Input.PreferredInput==Enum.PreferredInput.Touch
		local side = Rules.size(width,height,touch)
		local strip = Layout.matchStrip(width,height,touch,5)
		button.Position = UDim2.fromOffset(6,math.max(58,strip.y+strip.height+5))
		button.Size = UDim2.fromOffset(side,side)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	Input:GetPropertyChangedSignal("PreferredInput"):Connect(resize)
	resize()
	local nextScan, nextFrame = 0,0
	Run.Heartbeat:Connect(function()
		local now = os.clock()
		local cam = workspace.CurrentCamera
		if held and (held.UserInputState==Enum.UserInputState.Cancel or held.UserInputState==Enum.UserInputState.End) then release() end
		if now>=nextScan then
			nextScan = now+.1
			local state = Storage:FindFirstChild("SurvivalState")
			local map = workspace:FindFirstChild("Map")
			local ground = if map then map:FindFirstChild("Ground") else nil
			local arena = if ground then ground:FindFirstChild("Arena") else nil
			local team = player:GetAttribute("TeamId")
			local own = player.Character
			local hp = if own then own:FindFirstChildOfClass("Humanoid") else nil
			if not state or state:GetAttribute("Phase")~="InProgress" or not map or not arena or not arena:IsA("BasePart")
				or (team~="Red" and team~="Blue") or not own or not hp or hp.Health<=0
				or (own:GetAttribute("ObitoRealm") and not Camera.IsTraveling()) or own:GetAttribute("KakashiDimension")
				or player:GetAttribute("Spectating") or player:GetAttribute("ShopOpen") or player:GetAttribute("StatsOpen")
				or player:GetAttribute("HeroSelectionOpen") or player:GetAttribute("DeveloperConsoleOpen") then
				release()
				gui.Enabled = false
				return
			end
			local classic = map:GetAttribute("BattlefieldMode")~="SingleLane"
			local boss = map:GetAttribute("ValleyBossEnabled")==true
			local chart = scene
			if not chart or chart.arena~=arena or chart.team~=team or chart.size~=arena.Size or chart.classic~=classic or chart.boss~=boss then
				release()
				for _,child in button:GetChildren() do if child~=rim then child:Destroy() end end
				chart = draw(button,arena,team,classic,boss)
				scene = chart
			end
			gui.Enabled = true
			assert(chart).refresh(map,own)
		end
		if held and held.UserInputState==Enum.UserInputState.Cancel then release() end
		if gui.Enabled and scene and cam and now>=nextFrame then
			nextFrame = now+1/30
			scene.footprint(cam)
		end
	end)
end

return TacticalMap
