--!strict
local Run=game:GetService("RunService")
local Debris=game:GetService("Debris")
local Tween=game:GetService("TweenService")
local Rig=require(game.ReplicatedStorage.Shared.Combat.RigJoints)
local Raiden=require(game.ReplicatedStorage.Shared.Abilities.KakashiRaiden)
local activeRaiden: {[Model]: {at:number,folder:Folder}} = {}
local Effects={}
local function piece(parent:Instance,name:string,size:Vector3,cf:CFrame,color:Color3,material:Enum.Material):Part
	local p=Instance.new("Part");p.Name=name;p.Size=size;p.CFrame=cf;p.Anchored=true
	p.CanCollide=false;p.CanQuery=false;p.CanTouch=false;p.CastShadow=false;p.Material=material;p.Color=color;p.Parent=parent
	return p
end
local function fade(p:Part,seconds:number)
	Tween:Create(p,TweenInfo.new(seconds),{Transparency=1}):Play()
end
function Effects.cast(msg:any)
	local id=msg.id
	if id=="RaidenEnded" then
		local active=activeRaiden[msg.character]
		if active and active.at==msg.at then active.folder:Destroy();activeRaiden[msg.character]=nil end
		return
	end
	if id=="KakashiKamui" or id=="KakashiShelter" or id=="KakashiRescue" or id=="KamuiCancel" or id=="KamuiDepart" or id=="KamuiArrive" then
		require(script.Parent.KakashiKamuiVisual).play(msg);return
	end
	if require(script.Parent.KakashiJutsuEffects).play(msg) then return end
	if id=="KakashiRaikiri" or id=="KakashiWolf" then return end
	local folder=Instance.new("Folder");folder.Name=msg.id.."Effect";folder.Parent=workspace
	local duration=msg.duration
	Debris:AddItem(folder,math.max(duration+.1,2))
	local origin:Vector3=msg.origin
	local point:Vector3=msg.position
	if msg.id=="KakashiRaiden" then
		local delta=(point-origin)*Vector3.new(1,0,1)
		if delta.Magnitude<.01 then return end
		local frame=CFrame.lookAt(origin,origin+delta.Unit)
		local previous=activeRaiden[msg.character]
		if previous then previous.folder:Destroy() end
		activeRaiden[msg.character]={at=msg.at,folder=folder}
		folder.Destroying:Once(function()
			local active=activeRaiden[msg.character]
			if active and active.folder==folder then activeRaiden[msg.character]=nil end
		end)
		local decoy:Model
		do
			local source=msg.character :: Model
			local archive=source.Archivable;source.Archivable=true;decoy=source:Clone();source.Archivable=archive
			for _,v in decoy:GetDescendants() do
				if v:IsA("LuaSourceContainer") then v:Destroy()
				elseif v:IsA("BasePart") then v.CanCollide=false;v.CanQuery=false;v.CanTouch=false;v.Anchored=v.Name=="HumanoidRootPart" end
			end
			decoy.Name="Райден";decoy.Parent=folder
		end
		local original:{[string]:Rig.Joint}={}
		for _,entry in Rig.Collect(msg.character) do original[entry.key]=entry.joint end
		local pairsToMirror:{{from:Rig.Joint,to:Rig.Joint}}={}
		for _,entry in Rig.Collect(decoy) do
			local k=entry.key
			local other=if k:sub(1,4)=="Left" then "Right"..k:sub(5) elseif k:sub(1,5)=="Right" then "Left"..k:sub(6) else k
			if original[other] then table.insert(pairsToMirror,{from=original[other],to=entry.joint}) end
		end
		local cable=piece(folder,"LightningCable",Vector3.new(.18,.18,7),CFrame.new(origin),Color3.fromRGB(132,214,255),Enum.Material.Neon)
		local right=msg.character:FindFirstChild("RightHand")
		local left=decoy:FindFirstChild("LeftHand")
		local sparks: {Part}={}
		for i=1,10 do
			table.insert(sparks,piece(folder,"Arc",Vector3.one*.09,CFrame.new(origin),if i%2==0 then Color3.fromRGB(230,249,255) else Color3.fromRGB(92,171,255),Enum.Material.Neon))
		end
		local cores: {Part}={}
		for _=1,2 do
			local p=piece(folder,"Raikiri",Vector3.one*.7,CFrame.new(origin),Color3.fromRGB(195,238,255),Enum.Material.Neon)
			p.Shape=Enum.PartType.Ball;table.insert(cores,p)
		end
		local update:RBXScriptConnection
		update=Run.RenderStepped:Connect(function()
			local t=workspace:GetServerTimeNow()-msg.at
			if not folder.Parent or not msg.character.Parent or t>Raiden.duration+.05 then update:Disconnect();folder:Destroy();return end
			for _,pair in pairsToMirror do
				local cf=pair.from.Transform
				local x,y,z=cf:ToEulerAnglesXYZ();local pos=cf.Position
				pair.to.Transform=CFrame.new(-pos.X,pos.Y,pos.Z)*CFrame.Angles(x,-y,-z)
			end
			local hero=msg.character:GetPivot().Position
			local steps=Raiden.travel(t)
			local centre=frame:PointToWorldSpace(Vector3.new((Raiden.separation(0)+Raiden.separation(steps))*.5,0,-Raiden.forward(steps)))
			decoy:PivotTo(CFrame.new(centre.X,hero.Y,centre.Z)*frame.Rotation)
			if left and left:IsA("BasePart") and right and right:IsA("BasePart") then
				local a,b=right.Position,left.Position
				cores[1].Position=a;cores[2].Position=b
				local last=a
				for i,p in sparks do
					local pos=a:Lerp(b,i/#sparks)
					if i<#sparks then pos+=Vector3.yAxis*.43*math.noise(i*3,t*24)+frame.LookVector*.69*math.noise(i*7,t*30) end
					if (pos-last).Magnitude>.01 then p.Size=Vector3.new(.084,.084,(pos-last).Magnitude);p.CFrame=CFrame.lookAt((last+pos)*.5,pos) end
					last=pos
				end
				if (a-b).Magnitude>.02 then cable.Size=Vector3.new(.1+.045*math.sin(t*67),.13,(a-b).Magnitude);cable.CFrame=CFrame.lookAt((a+b)/2,b) end
			end
		end)
	elseif msg.id=="KakashiStrike" then
		local hand=(msg.character :: Model):FindFirstChild("RightHand")
		local start=if hand and hand:IsA("BasePart") then hand.Position else origin
		local previous=start
		for i=1,8 do
			local nextPoint=start:Lerp(point,i/8)
			if i<8 then nextPoint+=Vector3.new(math.sin(i*6.7)*.55,math.cos(i*2.4)*.6,math.sin(i)*.4) end
			local delta=nextPoint-previous
			if delta.Magnitude>.01 then
				local bolt=piece(folder,"Lightning",Vector3.new(.19,.19,delta.Magnitude),CFrame.lookAt((previous+nextPoint)/2,nextPoint),Color3.fromRGB(145,227,255),Enum.Material.Neon)
				fade(bolt,.25)
			end
			previous=nextPoint
		end
	elseif msg.id=="KakashiEarthWall" or msg.id=="KakashiWaterWall" then
		-- The physical wall is replicated by the server. Animate the rising crest locally.
		local heading=(point-origin)*Vector3.new(1,0,1)
		local base=CFrame.lookAt(point,point+(if heading.Magnitude>.01 then heading else Vector3.zAxis))
		local water=msg.id=="KakashiWaterWall"
		for i=1,12 do
			local height=1+math.abs(math.sin(i*3.8))*2
			local cf=base*CFrame.new((i-6.5)*1.95,0,0)
			local p=piece(folder,"Crest",Vector3.new(1.95,height,1.7),cf,if water then Color3.fromRGB(154,222,235) else Color3.fromRGB(103,80,61),if water then Enum.Material.Glass else Enum.Material.Slate)
			if water then
				p.Transparency=.52;p.Shape=Enum.PartType.Ball
				p.CFrame=cf*CFrame.Angles(0,0,math.sin(i*2.1)*.24)
			end
			Tween:Create(p,TweenInfo.new(.34),{CFrame=p.CFrame+Vector3.yAxis*(if water then 6.6 else 6.3)}):Play()
			if water then
				task.delay(.35,function()
					if p.Parent then Tween:Create(p,TweenInfo.new(.46+i%3*.09,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),{Size=p.Size*Vector3.new(1.08,1.38,1.1),Transparency=.66}):Play() end
				end)
			end
		end
	end
end
return Effects
