--!strict
local I18n = require(script.Parent.Parent.Localization)
local HeroViews = require(script.Parent.HeroViews)
local NpcViews = require(script.Parent.NpcViews)
local Neji=require(game:GetService("ReplicatedStorage").Shared.Abilities.NejiDefinitions)
local CameraRules=require(game:GetService("ReplicatedStorage").Shared.Combat.CombatCameraRules)
local Visibility=require(script.Parent.KamuiVisibility)
local Costume=require(script.Parent.HeroAppearanceTransition)
local MapRules=require(script.Parent.TacticalMapRules)
local Players=game:GetService("Players")
local Rounds=require(script.Parent.RoundController)
local viewer=Players.LocalPlayer
local config=require(game.ReplicatedStorage.Shared.Config.JungleConfig)
local profiles=config.Profiles
local View=require(script.Parent.MobaHUDView)
local Layout=require(script.Parent.HUDLayout)
local skin=require(script.Parent.ForestCreatures)
local Ink=require(script.Parent.AimGuide)
local function deadline(source: Instance, key: string): number
	local value = source:GetAttribute(key)
	return if typeof(value) == "number" then value else 0
end
-- Keep all seven possible effects beside the inventory, below the spellbooks.
local function forestStatus(panel:Frame, valley:boolean, stage:Rounds.Field)
	local stackHeight=if valley then 69 else Layout.ForestHeight
	local stack=View.frame(panel,"ForestStatus",UDim2.fromOffset(158,stackHeight),UDim2.new(1,8,1,0))
	stack.BackgroundTransparency=1
	stack.AnchorPoint=Vector2.new(0,1)
	local scale=Instance.new("UIScale")
	scale.Parent=stack
	local function fit()
		local camera=workspace.CurrentCamera
		if not camera or panel.AbsoluteSize.X<=0 then return end
		local unit=panel.AbsoluteSize.X/panel.Size.X.Offset
		local touch=game:GetService("UserInputService").PreferredInput==Enum.PreferredInput.Touch
		if touch then
			stack.AnchorPoint=Vector2.new(0,0)
			local screen=panel.Parent :: ScreenGui
			local offset=screen.AbsolutePosition-panel.AbsolutePosition
			local mapSize=MapRules.size(screen.AbsoluteSize.X,screen.AbsoluteSize.Y,true)
			stack.Position=UDim2.fromOffset((offset.X+14+mapSize)/unit,(offset.Y+62)/unit)
			scale.Scale=if valley then math.clamp((screen.AbsoluteSize.Y*.45-66)/stackHeight,.64,.84)/unit
				else math.clamp((screen.AbsoluteSize.Y*.45-66)/stackHeight/unit,.55,.94)
			return
		end
		stack.AnchorPoint=Vector2.new(0,1)
		stack.Position=UDim2.new(1,8,1,0)
		local available=(camera.ViewportSize.X-panel.AbsoluteSize.X)/2
		scale.Scale=math.clamp((available/unit-14)/158,.1,math.max(1,.85/unit))
	end
	local size=panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local position=panel:GetPropertyChangedSignal("AbsolutePosition"):Connect(fit)
	table.insert(stage.cleanup,function()
		size:Disconnect()
		position:Disconnect()
		stack:Destroy()
	end)
	fit()
	local layout=Instance.new("UIListLayout")
	layout.VerticalAlignment=Enum.VerticalAlignment.Bottom
	layout.SortOrder=Enum.SortOrder.LayoutOrder
	layout.Padding=UDim.new(0,3)
	layout.Parent=stack
	local function effect(order:number,name:string,title:string,color:Color3,duration:number)
		local row=View.frame(stack,name,UDim2.new(1,0,0,20),UDim2.new())
		row.Visible=false
		row.LayoutOrder=order
		row.BackgroundTransparency=.1
		local label=View.label(row,"Title",UDim2.fromOffset(96,19),UDim2.fromOffset(7,0),14)
		I18n.set(label, title)
		label.TextXAlignment=Enum.TextXAlignment.Left
		local timer=View.label(row,"Remaining",UDim2.fromOffset(48,19),UDim2.fromOffset(103,0),13)
		timer.TextXAlignment=Enum.TextXAlignment.Right
		timer.TextColor3=color
		local bar=View.frame(row,"Time",UDim2.new(1,0,0,2),UDim2.new(0,0,1,-2))
		bar.BackgroundColor3=color
		return function(seconds:number)
			row.Visible=seconds>0
			if seconds<=0 or duration==0 then return end
			I18n.set(timer, math.ceil(seconds).." с")
			bar.Size=UDim2.new(math.clamp(seconds/duration,0,1),0,0,2)
		end
	end
	local green=Color3.fromRGB(119,220,155)
	local blue=Color3.fromRGB(113,198,255)
	local cover=effect(1,"Brush","В укрытии",green,0)
	local sealDuration = if valley then config.ValleySealDuration else config.SealDuration
	local teamDuration = if valley then config.ValleyTeamDuration else config.TeamDuration
	local spirit=effect(2,"Spirit","Дух",blue,sealDuration)
	local vitality=effect(3,"Vitality","Жизнь",green,sealDuration)
	local renewal=effect(4,"Renewal","Исцеление",green,teamDuration)
	local siege=effect(5,"Siege","Осада",Color3.fromRGB(255,153,111),teamDuration)
	local sky=effect(6,"Scroll1","Небо",View.Gold,config.ScrollDuration)
	local earth=effect(7,"Scroll2","Земля",View.Gold,config.ScrollDuration)
	-- SingleLane only. Share the forest panel, its scale and its round cleanup.
	local hint: Frame? = nil
	local message: TextLabel? = nil
	if valley then
		local row=View.frame(stack,"ValleyTip",UDim2.fromOffset(158,37),UDim2.new())
		row.BackgroundColor3=View.Ink
		row.Visible=false
		View.round(row,6)
		View.border(row,View.Brass)
		local text=View.label(row,"Advice",UDim2.fromOffset(146,31),UDim2.fromOffset(6,3),14)
		text.TextWrapped=true
		View.fit(text,14)
		hint,message=row,text
	end
	local focused=false
	local opened=false
	local shownBoss=false
	local untilAt=0
	local function advise(team:string,now:number,serpent:boolean)
		local label=message
		if not hint or not label then return end
		hint.Visible=false
		if viewer:GetAttribute("ShopOpen") or viewer:GetAttribute("StatsOpen") then return end
		local towers=stage.map:FindFirstChild("Towers")
		if not towers then return end
		for _,tower in towers:GetChildren() do
			if tower:GetAttribute("TeamId")==team or tower:GetAttribute("EntityKind")~="Tower" then continue end
			if tower:GetAttribute("TowerFocus")==viewer.UserId and not tower:GetAttribute("IsDestroyed") then
				if not focused then
					focused=true
					untilAt=now+4
					I18n.set(label,"Башня целится в тебя. Выйди из круга!")
				end
				hint.Visible=untilAt>now
				return
			end
			if focused then focused=false;untilAt=0 end
			if not opened and tower:GetAttribute("IsDestroyed") then
				opened=true
				untilAt=now+5
				I18n.set(label,"Трон открыт. Стражи не держат щит.")
			end
		end
		if serpent and not shownBoss and now>=untilAt then
			shownBoss=true
			untilAt=now+5
			I18n.set(label,"Победи Змея для лечения команды.")
		end
		hint.Visible=untilAt>now
	end
	stack.Visible=false
	return function(me:Model?,team:string?,scenery:Instance,now:number,serpent:boolean)
		local hp=if me then me:FindFirstChildOfClass("Humanoid") else nil
		if not me or not team or not hp or hp.Health<=0 then stack.Visible=false;return end
		local function scroll(name:string):number
			local part=scenery:FindFirstChild(name)
			return if part and part:GetAttribute("Owner")==team then deadline(part,"Expires")-now else 0
		end
		cover(if me:GetAttribute("BrushHidden") then 1 else 0)
		spirit(deadline(me,"SpiritUntil")-now)
		vitality(deadline(me,"VitalityUntil")-now)
		renewal(deadline(workspace,"Renewal"..team)-now)
		siege(deadline(workspace,"Siege"..team)-now)
		sky(scroll("Scroll1"))
		earth(scroll("Scroll2"))
		if valley then advise(team,now,serpent) end
		stack.Visible=true
	end
end
local function label(part:BasePart,offset:number):TextLabel
	local gui=Instance.new("BillboardGui")
	gui.Name="ForestLabel";gui.Size=UDim2.fromOffset(220,25);gui.StudsOffsetWorldSpace=Vector3.yAxis*offset
	gui.Parent=part
	local text=Instance.new("TextLabel")
	text.Visible=false
	text.Size=UDim2.fromScale(1,1);text.BackgroundTransparency=1;text.Font=Enum.Font.GothamBold
	text.TextColor3=Color3.fromRGB(246,226,163);text.TextStrokeTransparency=.24;text.TextSize=13;text.Parent=gui
	return text
end
local Trees=require(game.ReplicatedStorage.Shared.ForestTrees)
local shadeTexture = Content.fromUri("rbxasset://textures/particles/smoke_main.dds")
local function groundCover(tree: Model, trunk: BasePart)
	local foot = trunk.Position - Vector3.yAxis * (trunk.Size.X * .5)
	local cf = CFrame.new(foot) * CFrame.Angles(0,math.rad((foot.X*13 + foot.Z*31)%360),0)
	local ash = foot.X > 40
	local seed = (foot.X*3 + foot.Z*13)%7
	-- Short, uneven clusters stay within the crown and mark the solid footprint.
	local leaf = if ash then Color3.fromRGB(57,75,65) else Color3.fromRGB(61,95,48)
	Trees.crown(tree,"Fern",cf*CFrame.new(-1,1.1,0),Vector3.new(6.4,2.2,5.4),leaf)
	if seed ~= 1 then
		local dark = if ash then Color3.fromRGB(46,64,55) else Color3.fromRGB(42,78,46)
		Trees.crown(tree,"SideLeaf",cf*CFrame.new(2.9,3,0)*CFrame.Angles(0,.7,.21),Vector3.new(6,4.65+seed*.19,6.2),dark)
	end
	-- Soft contact shadow on the flat forest floor. No dynamic shadow pass.
	local patch = Instance.new("Part")
	patch.Name = "RootShade"
	patch.Size = Vector3.new(13,.04,13)
	patch.CFrame = cf*CFrame.new(0,.02,0)
	patch.Anchored,patch.CanCollide,patch.CanTouch,patch.CanQuery = true,false,false,false
	patch.Transparency,patch.CastShadow = 1,false
	local shade = Instance.new("Decal")
	shade.Face = Enum.NormalId.Top
	shade.ColorMapContent = shadeTexture
	shade.Color3 = Color3.fromRGB(5,16,14)
	shade.Transparency = .14
	shade.Parent = patch
	patch.Parent = tree
end
local function mount(stage:Rounds.Field)
	local hud=viewer:WaitForChild("PlayerGui"):WaitForChild("AbilityHUD")
	local panel=hud:WaitForChild("Abilities") :: Frame
	if not stage.active then return end
	local state,valley=stage.state,stage.valley
	local animals,scenery,markers=stage.animals,stage.scenery,stage.markers
	if valley then
		local shared = game.ReplicatedStorage.Shared
		Trees.brush(scenery,require(shared.Config.MapConfig).Origin+Vector3.yAxis,require(shared.Game.ValleyPlan).Brush)
	end
	local rigs:{[Model]:{tick:(number,number)->(),root:BasePart,last:number,drawn:Vector3,hidden:boolean}}={}
	local faded:{[BasePart]:boolean}={}
	local labels:{[BasePart]:TextLabel}={}
	local trees:{[Model]:BasePart}={}
	local bushes: {[number]: {BasePart}}={}
	local function register(obj:Instance)
		if obj:IsA("Model") then
			local trunk = obj.PrimaryPart
			if trunk and trunk.Name == "Trunk" then trees[obj] = trunk end
		end
		if obj:IsA("BasePart") then
			if obj.Name:match("^Scroll%d") then labels[obj]=label(obj,3.6) end
			local index=obj:GetAttribute("Bush")
			if typeof(index)=="number" then
				if not bushes[index] then bushes[index]={} end
				table.insert(bushes[index],obj)
			end
		end
	end
	for _,obj in scenery:GetChildren() do register(obj) end
	local addTree=scenery.ChildAdded:Connect(register)
	local removeTree=scenery.ChildRemoved:Connect(function(obj)
		if obj:IsA("Model") then trees[obj]=nil end
	end)
	local function den(obj:Instance)
		if obj:IsA("BasePart") and obj:GetAttribute("Kind") then labels[obj]=label(obj,3) end
	end
	for _,obj in markers:GetChildren() do den(obj) end
	local addCamp=markers.ChildAdded:Connect(den)
	local updateStatus=forestStatus(panel,valley,stage)
	local leash = Ink.new("CampLeash")
	local function drawLeash(view: CameraRules.View)
		local character = viewer.Character
		local hp = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if not character or not hp or hp.Health<=0 or viewer:GetAttribute("Spectating")
			or state:GetAttribute("Phase")~="InProgress" then leash.hide();return end
		local position = character:GetPivot().Position
		local nearest = config.Leash+config.ChaseMargin
		local selected: Vector3? = nil
		local warning = false
		for actor,rig in rigs do
			if rig.hidden then continue end
			local patience = actor:GetAttribute("CampPatience")
			if typeof(patience)~="number" or patience<=0 then continue end
			local home = actor:GetAttribute("CampHome")
			if typeof(home)~="Vector3" then continue end
			local distance = (home-position).Magnitude
			if distance < nearest and CameraRules.intersects(view,home,config.Leash) then
				selected,nearest,warning = home,distance,patience < 100
			end
		end
		if not selected then leash.hide();return end
		leash.begin()
		leash.disc(selected-Vector3.yAxis*2.76,config.Leash,if warning then Ink.blocked else Ink.gold,1,not warning)
		leash.finish()
	end
	local nextScan=0
	local function scan(now:number,origin:Vector3,eye:Vector3,view:CameraRules.View)
		for model,rig in rigs do
			if not model.Parent or not rig.root.Parent then
				Costume.conceal(model,0)
				rigs[model]=nil
				continue
			end
			local hidden=Visibility.presentation(model)==1
			if hidden~=rig.hidden then
				Costume.conceal(model,if hidden then 1 else 0)
				rig.hidden,rig.last=hidden,0
			end
		end
		for _,model in animals:GetChildren() do
			if not model:IsA("Model") or rigs[model] then continue end
			local root=model:FindFirstChild("HumanoidRootPart")
			local kind=model:GetAttribute("ForestKind")
			if root and root:IsA("BasePart") and typeof(kind)=="string" and CameraRules.intersects(view,root.Position,40)
				and Visibility.presentation(model)<1 then
				rigs[model]={tick=skin(model,root,kind),root=root,last=0,drawn=root.Position,hidden=false}
			end
		end
		drawLeash(view)
		local serpent=false
		for part,text in labels do
			-- BillboardGui.MaxDistance measures from the elevated lens.
			text.Visible=(part.Position-origin).Magnitude<=64 and Visibility.visibleAt(part.Position)
			if not text.Visible then continue end
			local spawnAt=deadline(part,"SpawnAt")
			if part.Name:match("^Scroll%d") then
				local title=if part.Name=="Scroll1" then "Небо" else "Земля"
				local progress=part:GetAttribute("Capture") :: number?
				local left=math.ceil(deadline(part,"Expires")-now)
				I18n.set(text, title..(if progress then "  "..progress.."%" elseif left>0 then "  "..left.." с" else ""))
			else
				local kind=part:GetAttribute("Kind")
				if kind=="CaveSerpent" and not part:GetAttribute("SpawnAt") then serpent=true end
				local name=if typeof(kind)=="string" and profiles[kind] then profiles[kind].name else ""
				I18n.set(text, if spawnAt>now then name.."  "..math.ceil(spawnAt-now).." с" else "")
			end
		end
		local team=viewer:GetAttribute("TeamId") :: string?
		for _,m in HeroViews.models() do
			if m==viewer.Character then continue end
			local enemy=team~=nil and team~=m:GetAttribute("TeamId")
			local seeing=enemy and Neji.sees(viewer.Character,m)
			local sight=m:FindFirstChild("ScrollSight")
			if enemy and (seeing or m:GetAttribute("RiverSight")) and Visibility.presentation(m)==0 then
				if not sight then
					local h=Instance.new("Highlight");h.Name="ScrollSight";h.FillTransparency=.8;h.OutlineColor=Color3.fromRGB(244,186,79);h.Parent=m;sight=h
				end
				if sight and sight:IsA("Highlight") then
					sight.Adornee=NpcViews.get(m)
					sight.OutlineColor=if seeing then Color3.fromRGB(200,229,255) else Color3.fromRGB(244,186,79)
					sight.FillColor=if seeing then Color3.fromRGB(82,153,236) else Color3.new(1,0,0)
				end
			elseif sight then sight:Destroy() end
		end
		for obj in faded do if obj.Parent then obj.LocalTransparencyModifier=0 end end
		table.clear(faded)
		local me=viewer.Character
		updateStatus(me,team,scenery,now,serpent)
		if not me then return end
		local pos=me:GetPivot().Position
		local toEye=eye-pos
		local lengthSquared = math.max(1,toEye:Dot(toEye))
		for model,trunk in trees do
			-- Build the local details once, on first approach. Parent them to
			-- the destructible tree so they are removed and restored with it.
			if trunk.CanCollide and CameraRules.intersects(view,trunk.Position,24) and not model:FindFirstChild("RootShade") then
				groundCover(model,trunk)
			end
			-- Check the crown against the actual sight line. Trees beside the
			-- player stay opaque even at minimum zoom or on the mirrored camera.
			local height = trunk.Size.X
			local delta = trunk.Position + Vector3.yAxis * (height*.22) - pos
			local t = delta:Dot(toEye) / lengthSquared
			if t <= 0 or t >= 1 then continue end
			local off = delta - toEye*t
			local radius = math.min(height*.51,5.6) + 1.35
			if off:Dot(off) < radius*radius then
				for _,obj in model:GetChildren() do
					if obj:IsA("MeshPart") and obj.Name ~= "Fern" then
						obj.LocalTransparencyModifier=.78
						faded[obj]=true
					end
				end
			end
		end
		local index=me:GetAttribute("BrushIndex")
		if typeof(index)=="number" and bushes[index] then
			for _,obj in bushes[index] do
				if obj.Parent then obj.LocalTransparencyModifier=.78;faded[obj]=true end
			end
		end
	end
	local render=game:GetService("RunService").RenderStepped:Connect(function()
		local camera=workspace.CurrentCamera;if not camera then return end
		local now=workspace:GetServerTimeNow();local origin=camera.Focus.Position
		local view=CameraRules.view(camera)
		if not view then return end
		if now>=nextScan then nextScan=now+.12;scan(now,origin,camera.CFrame.Position,view) end
		for m,r in rigs do
			if r.hidden or not r.root.Parent or not m.Parent then continue end
			-- The local animal consists of anchored parts. If its old position
			-- re-enters first, move it away before it can appear as a ghost.
			local position=r.root.Position
			local visible=CameraRules.intersects(view,position,18)
			if not visible and not CameraRules.intersects(view,r.drawn,18) then continue end
			if visible and (position-origin).Magnitude>90 and now-r.last<.075 then continue end
			r.tick(now,math.min(.1,now-r.last));r.last=now;r.drawn=position
		end
	end)
	table.insert(stage.cleanup,function()
		render:Disconnect()
		addTree:Disconnect()
		removeTree:Disconnect()
		addCamp:Disconnect()
		leash.layer:Destroy()
		for part in faded do if part.Parent then part.LocalTransparencyModifier=0 end end
		for _,text in labels do if text.Parent then text.Parent:Destroy() end end
		for model in rigs do
			Costume.conceal(model,0)
			local art=model:FindFirstChild("Wildlife")
			if art then art:Destroy() end
		end
		if valley then
			for _,leaves in bushes do
				for _,part in leaves do if part.Parent then part:Destroy() end end
			end
		end
		for _,model in HeroViews.models() do
			local sight=model:FindFirstChild("ScrollSight")
			if sight then sight:Destroy() end
		end
	end)
end
return function()
	Rounds.WatchField(mount)
end
