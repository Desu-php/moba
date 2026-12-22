--!strict
local Run=game:GetService("RunService")
local Warp=require(script.Parent.KakashiKamuiVisual)
local Katon=require(script.Parent.KatonEffects)
local Effects={}
local function part(parent:Folder,size:Vector3,color:Color3,material:Enum.Material):Part
	local item=Instance.new("Part")
	item.Size=size;item.Color=color;item.Material=material
	item.Anchored=true;item.CastShadow=false;item.CanQuery=false;item.CanTouch=false;item.CanCollide=false
	item.Parent=parent
	return item
end
local function chainLink(folder:Folder):Part
	local link=part(folder,Vector3.one*.1,Color3.fromRGB(77,82,89),Enum.Material.Metal)
	link.Transparency=1
	local front=Instance.new("Attachment")
	front.Position=Vector3.new(0,0,-.57)
	front.Parent=link
	local back=Instance.new("Attachment")
	back.Position=Vector3.new(0,0,.57)
	back.Axis=-Vector3.xAxis
	back.Parent=link
	for _,curve in {-.55,.55} do
		local edge=Instance.new("Beam")
		edge.Attachment0,edge.Attachment1=front,back
		edge.CurveSize0,edge.CurveSize1=curve,curve
		edge.Width0,edge.Width1=.14,.14
		edge.Segments=8
		edge.FaceCamera=true
		edge.Color=ColorSequence.new(Color3.fromRGB(80,85,91),Color3.fromRGB(164,172,176))
		edge.LightInfluence=.75
		edge.Parent=link
	end
	return link
end
function Effects.play(msg:any)
	if Katon.message(msg,workspace) then return end
	local id=msg.id
	if id=="ObitoWood" or id=="ObitoWoodProc" or id=="ObitoWoodImpact" or id=="ObitoWoodSpikes" or id=="ObitoCapture" or id=="ObitoCaptureEnd" then
		require(script.Parent.ObitoWoodVisual).play(msg)
		return
	end
	if id=="ObitoDimension" or id=="ObitoTravel" or id=="ObitoVortex" then
		Warp.play({id=if id=="ObitoTravel" then "KamuiArrive" else "ObitoVortex",character=msg.character,
			origin=msg.origin,position=msg.position,victim=msg.victim,duration=msg.duration,at=msg.at})
		return
	end
	local folder=Instance.new("Folder");folder.Name=id;folder.Parent=workspace
	local pieces:{Part}={}
	local count=if id=="ObitoShuriken" then 4 elseif id=="ObitoChains" then 6 else 1
	for i=1,count do
		local item:Part
		if id=="ObitoShuriken" then
			item=part(folder,Vector3.new(.12,.54,1.16),Color3.fromRGB(102,112,123),Enum.Material.Metal)
			local bevel=Instance.new("SpecialMesh")
			bevel.MeshType=Enum.MeshType.Wedge
			bevel.Parent=item
		elseif id=="ObitoChains" then
			item=chainLink(folder)
		else
			item=part(folder,Vector3.new(.42,.42,4.8),Color3.fromRGB(112,74,49),Enum.Material.Wood)
		end
		table.insert(pieces,item)
	end
	local from:Vector3=msg.origin
	local to:Vector3=msg.position
	local delta=to-from
	local direction=if delta.Magnitude>.01 then delta.Unit else Vector3.zAxis
	local started=msg.at or workspace:GetServerTimeNow()
	local conn:RBXScriptConnection
	local function update()
		local age=math.max(0,workspace:GetServerTimeNow()-started)
		if age>=msg.duration or not msg.character.Parent then folder:Destroy();return end
		local progress=age/math.max(.01,msg.duration)
		local point=from:Lerp(to,progress)
		local facing=CFrame.lookAt(point,point+direction,if math.abs(direction.Y)>.97 then Vector3.xAxis else Vector3.yAxis)
		for i,item in pieces do
			local angle=2*math.pi*i/count
			if id=="ObitoShuriken" then
				item.CFrame=facing*CFrame.Angles(0,age*24+angle,0)*CFrame.new(.16,0,-.61)*CFrame.Angles(0,.22,math.pi/2)
			elseif id=="ObitoChains" then item.CFrame=facing*CFrame.new(0,0,(i-1)*.9)*CFrame.Angles(0,0,i*math.pi/2+.3)
			else item.CFrame=facing end
		end
	end
	conn=Run.PreRender:Connect(update)
	folder.Destroying:Once(function() conn:Disconnect() end)
	update()
end
return Effects
