--!strict
local Players=game:GetService("Players")
local viewer=Players.LocalPlayer
local skin=require(script.Parent.ForestCreatures)
local function label(part:BasePart,offset:number):TextLabel
	local gui=Instance.new("BillboardGui")
	gui.Name="ForestLabel";gui.Size=UDim2.fromOffset(190,25);gui.StudsOffsetWorldSpace=Vector3.yAxis*offset
	gui.MaxDistance=64;gui.Parent=part
	local text=Instance.new("TextLabel")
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
	-- Compact timed status line. Collapse it completely away from objectives.
	local gui=Instance.new("ScreenGui");gui.Name="ForestStatus";gui.ResetOnSpawn=false
	gui.Parent=viewer:WaitForChild("PlayerGui")
	local status=Instance.new("TextLabel");status.BackgroundColor3=Color3.fromRGB(15,27,30)
	status.BackgroundTransparency=.18;status.TextColor3=Color3.fromRGB(246,216,149)
	status.Font=Enum.Font.GothamMedium;status.TextSize=13;status.TextWrapped=true
	status.AnchorPoint=Vector2.new(.5,0);status.Position=UDim2.new(.5,0,0,53)
	status.Size=UDim2.new(.57,0,0,32);status.Visible=false;status.Parent=gui
	local corner=Instance.new("UICorner");corner.CornerRadius=UDim.new(0,6);corner.Parent=status
	local nextScan=0
	local function scan(now:number,eye:Vector3)
		for model in rigs do if not model.Parent then rigs[model]=nil end end
		for _,model in animals:GetChildren() do
			if not model:IsA("Model") or rigs[model] then continue end
			local root=model:FindFirstChild("HumanoidRootPart")
			local kind=model:GetAttribute("ForestKind")
			if root and root:IsA("BasePart") and kind and (root.Position-eye).Magnitude<215 then
				rigs[model]={tick=skin(model,root,kind),root=root,last=now}
			end
		end
		for part,text in labels do
			local spawnAt=part:GetAttribute("SpawnAt")
			if part.Name:match("^Scroll%d") then
				local title=if part.Name=="Scroll1" then "Небо" else "Земля"
				local progress=part:GetAttribute("Capture")
				local left=math.ceil((part:GetAttribute("Expires") or 0)-now)
				text.Text=title..(if progress then "  "..progress.."%" elseif left>0 then "  "..left.." с" else "")
			else
				local kind=part:GetAttribute("Kind")
				local name=if kind=="Elder" then "Древний змей" elseif kind=="Beast" then "Запечатанный зверь" elseif kind=="Spirit" then "Печать духа" elseif kind=="Golem" then "Печать жизни" else ""
				text.Text=if spawnAt and spawnAt>now then name.."  "..math.ceil(spawnAt-now).." с" else ""
			end
		end
		local concealed:{[BasePart]:boolean}={}
		local team=viewer:GetAttribute("TeamId")
		for _,p in Players:GetPlayers() do
			local m=p.Character
			if not m or p==viewer then continue end
			local enemy=team~=nil and team~=p:GetAttribute("TeamId")
			local hide=enemy and m:GetAttribute("BrushHidden")==true
			if hide then
				for _,obj in m:GetDescendants() do
					if obj:IsA("BasePart") then
						if hidden[obj]==nil then hidden[obj]=obj.LocalTransparencyModifier end
						concealed[obj]=true;obj.LocalTransparencyModifier=1
					end
				end
			end
			local sight=m:FindFirstChild("ScrollSight")
			if enemy and not hide and m:GetAttribute("RiverSight") then
				if not sight then
					local h=Instance.new("Highlight");h.Name="ScrollSight";h.FillTransparency=.8;h.OutlineColor=Color3.fromRGB(244,186,79);h.Parent=m
				end
			elseif sight then sight:Destroy() end
		end
		for obj,old in hidden do
			if not concealed[obj] then if obj.Parent then obj.LocalTransparencyModifier=old end;hidden[obj]=nil end
		end
		for obj in faded do if obj.Parent then obj.LocalTransparencyModifier=0 end end
		table.clear(faded)
		local me=viewer.Character
		if not me then status.Visible=false;return end
		local buffs={}
		if me:GetAttribute("BrushHidden") then table.insert(buffs,"В укрытии") end
		local function remaining(expiry:number?,title:string)
			if expiry and expiry>now then table.insert(buffs,title.." "..math.ceil(expiry-now).." с") end
		end
		remaining(me:GetAttribute("SpiritUntil"),"Дух")
		remaining(me:GetAttribute("VitalityUntil"),"Жизнь")
		remaining(workspace:GetAttribute("Renewal"..tostring(team)),"Исцеление")
		remaining(workspace:GetAttribute("Siege"..tostring(team)),"Осада")
		for obj in labels do
			if obj:GetAttribute("Owner")==team and team~=nil then
				remaining(obj:GetAttribute("Expires"),if obj.Name=="Scroll1" then "Небо" else "Земля")
			end
		end
		status.Text=table.concat(buffs,"   ·   ");status.Visible=#buffs>0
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
		local now=workspace:GetServerTimeNow();local eye=camera.CFrame.Position
		if now>=nextScan then nextScan=now+.12;scan(now,eye) end
		for m,r in rigs do
			if not r.root.Parent or not m.Parent then rigs[m]=nil;continue end
			local dist=(r.root.Position-eye).Magnitude
			if dist>210 or (dist>90 and now-r.last<.075) then continue end
			r.tick(now,math.min(.1,now-r.last));r.last=now
		end
	end)
end
return start
