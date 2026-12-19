--!strict
local Neji=require(game:GetService("ReplicatedStorage").Shared.Abilities.NejiDefinitions)
local Visibility=require(game:GetService("ReplicatedStorage").Shared.Combat.EnemyVisibility)
local Players=game:GetService("Players")
local viewer=Players.LocalPlayer
local config=require(game.ReplicatedStorage.Shared.Config.JungleConfig)
local profiles=config.Profiles
local View=require(script.Parent.MobaHUDView)
local Layout=require(script.Parent.HUDLayout)
local skin=require(script.Parent.ForestCreatures)
-- Keep all seven possible effects beside the inventory, below the spellbooks.
local function forestStatus(panel:Frame)
	local stack=View.frame(panel,"ForestStatus",UDim2.fromOffset(158,Layout.ConsoleHeight),UDim2.new(1,8,1,0))
	stack.BackgroundTransparency=1
	stack.AnchorPoint=Vector2.new(0,1)
	local scale=Instance.new("UIScale")
	scale.Parent=stack
	local function fit()
		local camera=workspace.CurrentCamera
		if not camera or panel.AbsoluteSize.X<=0 then return end
		local available=(camera.ViewportSize.X-panel.AbsoluteSize.X)/2
		local unit=panel.AbsoluteSize.X/panel.Size.X.Offset
		scale.Scale=math.clamp((available/unit-14)/158,.1,math.max(1,.85/unit))
	end
	panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	panel:GetPropertyChangedSignal("AbsolutePosition"):Connect(fit)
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
		label.Text=title
		label.TextXAlignment=Enum.TextXAlignment.Left
		local timer=View.label(row,"Remaining",UDim2.fromOffset(48,19),UDim2.fromOffset(103,0),13)
		timer.TextXAlignment=Enum.TextXAlignment.Right
		timer.TextColor3=color
		local bar=View.frame(row,"Time",UDim2.new(1,0,0,2),UDim2.new(0,0,1,-2))
		bar.BackgroundColor3=color
		return function(seconds:number)
			row.Visible=seconds>0
			if seconds<=0 or duration==0 then return end
			timer.Text=math.ceil(seconds).." с"
			bar.Size=UDim2.new(math.clamp(seconds/duration,0,1),0,0,2)
		end
	end
	local green=Color3.fromRGB(119,220,155)
	local blue=Color3.fromRGB(113,198,255)
	local cover=effect(1,"Brush","В укрытии",green,0)
	local spirit=effect(2,"Spirit","Дух",blue,config.SealDuration)
	local vitality=effect(3,"Vitality","Жизнь",green,config.SealDuration)
	local renewal=effect(4,"Renewal","Исцеление",green,config.TeamDuration)
	local siege=effect(5,"Siege","Осада",Color3.fromRGB(255,153,111),config.TeamDuration)
	local sky=effect(6,"Scroll1","Небо",View.Gold,config.ScrollDuration)
	local earth=effect(7,"Scroll2","Земля",View.Gold,config.ScrollDuration)
	stack.Visible=false
	return function(me:Model?,team:string?,scenery:Instance,now:number)
		local hp=if me then me:FindFirstChildOfClass("Humanoid") else nil
		if not me or not team or not hp or hp.Health<=0 then stack.Visible=false;return end
		local function scroll(name:string):number
			local part=scenery:FindFirstChild(name)
			return if part and part:GetAttribute("Owner")==team then (part:GetAttribute("Expires") or 0)-now else 0
		end
		cover(if me:GetAttribute("BrushHidden") then 1 else 0)
		spirit((me:GetAttribute("SpiritUntil") or 0)-now)
		vitality((me:GetAttribute("VitalityUntil") or 0)-now)
		renewal((workspace:GetAttribute("Renewal"..team) or 0)-now)
		siege((workspace:GetAttribute("Siege"..team) or 0)-now)
		sky(scroll("Scroll1"))
		earth(scroll("Scroll2"))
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
local function understory(tree:Model,trunk:BasePart)
	if tree:FindFirstChild("Understory") or not trunk.CanCollide then return end
	local foot=trunk.Position-Vector3.yAxis*trunk.Size.X*.5
	local yaw=math.rad((foot.X*13+foot.Z*31)%360)
	local cf=CFrame.new(foot)*CFrame.Angles(0,yaw,0)
	local ash=foot.X>0
	local leaf=if ash then Color3.fromRGB(63,80,66) else Color3.fromRGB(60,103,50)
	-- The additional foliage is visual only. Parent to the destructible tree so
	-- it disappears with the trunk and returns when the forest is restored.
	Trees.crown(tree,"Understory",cf*CFrame.new(1,1.6,0),Vector3.new(16,5,13),leaf)
	Trees.crown(tree,"Fern",cf*CFrame.new(-6,.6,3),Vector3.new(11,3,9),leaf:Lerp(Color3.fromRGB(153,168,78),.33))
	Trees.crown(tree,"LowBough",cf*CFrame.new(3,9,-1),Vector3.new(20,8,17),leaf)
end
local function start()
	local state = game:GetService("ReplicatedStorage"):WaitForChild("SurvivalState")
	while state:GetAttribute("MatchMode") == nil do state:GetAttributeChangedSignal("MatchMode"):Wait() end
	if state:GetAttribute("MatchMode") ~= "Classic" then return end
	local animals=workspace:WaitForChild("JungleCamps")
	local map=workspace:WaitForChild("Map")
	local scenery=map:WaitForChild("ShinobiScenery")
	local rigs:{[Model]:{tick:(number,number)->(),root:BasePart,last:number}}={}
	local hidden:{[BasePart]:number}={}
	local faded:{[BasePart]:boolean}={}
	local labels:{[BasePart]:TextLabel}={}
	local trees:{[Model]:BasePart}={}
	local function register(obj:Instance)
		if obj:IsA("Model") and obj.PrimaryPart and obj.PrimaryPart.Name=="Trunk" then trees[obj]=obj.PrimaryPart;understory(obj,obj.PrimaryPart) end
		if obj:IsA("BasePart") and obj.Name:match("^Scroll%d") then labels[obj]=label(obj,3.6) end
	end
	for _,obj in scenery:GetChildren() do register(obj) end
	scenery.ChildAdded:Connect(register)
	local markers=map:WaitForChild("Jungle")
	local function den(obj:Instance)
		if obj:IsA("BasePart") and obj:GetAttribute("Kind") then labels[obj]=label(obj,3) end
	end
	for _,obj in markers:GetChildren() do den(obj) end
	markers.ChildAdded:Connect(den)
	local hud=viewer:WaitForChild("PlayerGui"):WaitForChild("AbilityHUD")
	local updateStatus=forestStatus(hud:WaitForChild("Abilities") :: Frame)
	local nextScan=0
	local function scan(now:number,origin:Vector3,eye:Vector3)
		for model in rigs do if not model.Parent then rigs[model]=nil end end
		for _,model in animals:GetChildren() do
			if not model:IsA("Model") or rigs[model] then continue end
			local root=model:FindFirstChild("HumanoidRootPart")
			local kind=model:GetAttribute("ForestKind")
			if root and root:IsA("BasePart") and kind and (root.Position-origin).Magnitude<215 then
				rigs[model]={tick=skin(model,root,kind),root=root,last=now}
			end
		end
		for part,text in labels do
			-- BillboardGui.MaxDistance measures from the elevated lens.
			text.Visible=(part.Position-origin).Magnitude<=64
			if not text.Visible then continue end
			local spawnAt=part:GetAttribute("SpawnAt")
			if part.Name:match("^Scroll%d") then
				local title=if part.Name=="Scroll1" then "Небо" else "Земля"
				local progress=part:GetAttribute("Capture")
				local left=math.ceil((part:GetAttribute("Expires") or 0)-now)
				text.Text=title..(if progress then "  "..progress.."%" elseif left>0 then "  "..left.." с" else "")
			else
				local kind=part:GetAttribute("Kind")
				local name=if profiles[kind] then profiles[kind].name else ""
				text.Text=if spawnAt and spawnAt>now then name.."  "..math.ceil(spawnAt-now).." с" else ""
			end
		end
		local concealed:{[BasePart]:boolean}={}
		local team=viewer:GetAttribute("TeamId")
		for _,p in Players:GetPlayers() do
			local m=p.Character
			if not m or p==viewer then continue end
			local enemy=team~=nil and team~=p:GetAttribute("TeamId")
			local seeing=enemy and Neji.sees(viewer.Character,m)
			local hide=enemy and m:GetAttribute("BrushHidden")==true and not seeing
			if hide then
				for _,obj in m:GetDescendants() do
					if obj:IsA("BasePart") then
						if hidden[obj]==nil then hidden[obj]=obj.LocalTransparencyModifier end
						concealed[obj]=true;obj.LocalTransparencyModifier=1
					end
				end
			end
			local sight=m:FindFirstChild("ScrollSight")
			if enemy and not hide and not Visibility.concealed(m) and (seeing or m:GetAttribute("RiverSight")) then
				if not sight then
					local h=Instance.new("Highlight");h.Name="ScrollSight";h.FillTransparency=.8;h.OutlineColor=Color3.fromRGB(244,186,79);h.Parent=m;sight=h
				end
				if sight and sight:IsA("Highlight") then
					sight.OutlineColor=if seeing then Color3.fromRGB(200,229,255) else Color3.fromRGB(244,186,79)
					sight.FillColor=if seeing then Color3.fromRGB(82,153,236) else Color3.new(1,0,0)
				end
			elseif sight then sight:Destroy() end
		end
		for obj,old in hidden do
			if not concealed[obj] then if obj.Parent then obj.LocalTransparencyModifier=old end;hidden[obj]=nil end
		end
		for obj in faded do if obj.Parent then obj.LocalTransparencyModifier=0 end end
		table.clear(faded)
		local me=viewer.Character
		updateStatus(me,team,scenery,now)
		if not me then return end
		local pos=me:GetPivot().Position
		local toEye=eye-pos
		for model,trunk in trees do
			if not model.Parent then continue end
			local diff=trunk.Position-pos
			local t=math.clamp(diff:Dot(toEye)/math.max(1,toEye:Dot(toEye)),0,1)
			local off=diff-toEye*t
			if off.X^2+off.Z^2<144 and math.abs(off.Y)<40 then
				for _,obj in model:GetChildren() do if obj:IsA("BasePart") then obj.LocalTransparencyModifier=.78;faded[obj]=true end end
			end
		end
		local index=me:GetAttribute("BrushIndex")
		if index then
			for _,obj in scenery:GetChildren() do
				if obj:IsA("BasePart") and obj:GetAttribute("Bush")==index then obj.LocalTransparencyModifier=.78;faded[obj]=true end
			end
		end
	end
	game:GetService("RunService").RenderStepped:Connect(function()
		local camera=workspace.CurrentCamera;if not camera then return end
		local now=workspace:GetServerTimeNow();local origin=camera.Focus.Position
		if now>=nextScan then nextScan=now+.12;scan(now,origin,camera.CFrame.Position) end
		for m,r in rigs do
			if not r.root.Parent or not m.Parent then rigs[m]=nil;continue end
			local dist=(r.root.Position-origin).Magnitude
			if dist>210 or (dist>90 and now-r.last<.075) then continue end
			r.tick(now,math.min(.1,now-r.last));r.last=now
		end
	end)
end
return start
