--!strict
local Tween=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local Paths=require(script.Parent.NagatoPathVisuals)
local Art=require(script.Parent.NagatoKingArt)
local V={}
local kings:{[Model]:{folder:Folder,flap:Part,frame:CFrame}}={}
local ink=Color3.fromRGB(41,29,50)
local gold=Color3.fromRGB(191,146,75)
local kingScale=1.32
local plum=Color3.fromRGB(137,87,150)
function V.play(message:any,parent:Folder)
	local origin:Vector3=message.position
	local camera=workspace.CurrentCamera
	if camera and (camera.CFrame.Position-origin).Magnitude>300 then return end
	local owner=message.character
	if message.id=="AsuraBeam" or message.id=="ReceiverHit" then
		local name=if message.id=="AsuraBeam" then "AsuraFlight" else "ReceiverFlight"
		for _,flight in parent:GetChildren() do
			local marker=flight:FindFirstChild("Caster")
			if flight.Name==name and marker and marker:IsA("ObjectValue") and marker.Value==owner then flight:Destroy() end
		end
	end
	local group=Instance.new("Folder");group.Name=message.id
	if message.id=="AsuraFlight" or message.id=="ReceiverFlight" then
		local marker=Instance.new("ObjectValue");marker.Name="Caster";marker.Value=owner;marker.Parent=group
	end
	group:SetAttribute("NagatoEffect",true);group.Parent=parent
	if message.id=="NarakaJudge" or message.id=="RinneRebirth" then
		local king=kings[message.character]
		if king and king.folder.Parent then
			local open=king.frame*CFrame.new(Vector3.new(0,5.175,-2.25)*kingScale)*CFrame.Angles(1.74,0,0)*CFrame.new(0,-.705*kingScale,0)
			Tween:Create(king.flap,TweenInfo.new(.20),{CFrame=open}):Play()
			task.delay(message.duration*.8,function() if king.flap.Parent then Tween:Create(king.flap,TweenInfo.new(.22),{CFrame=king.frame*CFrame.new(Vector3.new(0,4.47,-2.25)*kingScale)}):Play() end end)
			message=table.clone(message)
			message.kingMouth=king.frame:PointToWorldSpace(Vector3.new(0,4.45,-2.35)*kingScale)
			if message.id=="RinneRebirth" then message.position=message.kingMouth end
		end
	end
	if Paths.play(group,message) then return end
	if message.id~="KingOfHell" then group:Destroy();return end
	Debris:AddItem(group,message.duration)
	local facing=message.character:GetPivot().Rotation
	local frame:CFrame=CFrame.new(origin-Vector3.yAxis*2.65)*facing
	local function localPose(x:number,y:number,z:number):CFrame
		return CFrame.new(Vector3.new(x,y,z)*kingScale)
	end
	local function piece(name:string,x:number,y:number,z:number,sx:number,sy:number,sz:number,color:Color3,ball:boolean?,roll:number?):Part
		local p=Instance.new("Part");p.Name=name;p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false
		p.Shape=if ball then Enum.PartType.Ball else Enum.PartType.Block;p.Size=Vector3.new(sx,sy,sz)*kingScale
		local cf=frame*localPose(x,y,z)*CFrame.Angles(0,0,math.rad(roll or 0))
		p.CFrame=cf-Vector3.yAxis*(6.1*kingScale);p.Color=color;p.Material=Enum.Material.SmoothPlastic;p.Parent=group
		Tween:Create(p,TweenInfo.new(.62,Enum.EasingStyle.Cubic,Enum.EasingDirection.Out),{CFrame=cf}):Play()
		return p
	end
	local template=Art.template()
	if not group.Parent then return end
	for _,original in template:GetChildren() do if original:IsA("BasePart") then
		local part=original:Clone();local pose=frame*localPose(original.Position.X,original.Position.Y,original.Position.Z)*original.CFrame.Rotation
		part.Size*=kingScale
		part.CFrame=pose-Vector3.yAxis*(6.1*kingScale);part.Parent=group
		Tween:Create(part,TweenInfo.new(.62,Enum.EasingStyle.Cubic,Enum.EasingDirection.Out),{CFrame=pose}):Play()
	end end
	local tablet=piece("KingSeal",0,7.58,-1.93,1.50,1.35,.15,gold)
	local face=Instance.new("SurfaceGui");face.Face=Enum.NormalId.Front;face.CanvasSize=Vector2.new(128,128);face.Parent=tablet
	local glyph=Instance.new("TextLabel");glyph.Size=UDim2.fromScale(1,1);glyph.BackgroundTransparency=1;glyph.Text="王";glyph.TextScaled=true;glyph.TextColor3=ink;glyph.Parent=face
	local flap=piece("JudgementFlap",0,4.47,-2.25,2.19,1.41,.13,Color3.fromRGB(169,150,134))
	local paper=Instance.new("SurfaceGui");paper.Face=Enum.NormalId.Front;paper.CanvasSize=Vector2.new(220,140);paper.Parent=flap
	for i=1,7 do
		local crease=Instance.new("Frame");crease.BorderSizePixel=0;crease.BackgroundColor3=if i%2==0 then Color3.fromRGB(196,177,157) else Color3.fromRGB(128,109,103)
		crease.Size=UDim2.fromScale(if i%2==0 then .035 else .016,.91);crease.Position=UDim2.fromScale(i/8,.04);crease.Parent=paper
	end
	local record:{folder:Folder,flap:Part,frame:CFrame}={folder=group,flap=flap,frame=frame};kings[message.character]=record
	group.Destroying:Once(function() if kings[message.character]==record then kings[message.character]=nil end end)
	for i=1,12 do
		local a=i*math.pi/6
		local mist=piece("SpiritFlame",math.cos(a)*3.4,1.45,math.sin(a)*2.6,.6,2.25,.6,plum,true)
		mist.Material=Enum.Material.Neon;mist.Color=if i%3==0 then Color3.fromRGB(74,34,91) else Color3.fromRGB(100,51,139);mist.Transparency=.55
		local fire=Instance.new("Fire");fire.Color=Color3.fromRGB(95,50,147);fire.SecondaryColor=Color3.fromRGB(39,19,54);fire.Heat=3;fire.Size=3.1;fire.Parent=mist
		Tween:Create(mist,TweenInfo.new(.5+i%4*.13,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),{Size=Vector3.new(.22,4,.22)*kingScale,Transparency=.77}):Play()
	end
end
return V
