--!strict
-- Shapes and bark colours sampled from MojutonStrela2 and ObitoMokutonFull in Naruto Legend.
local Run=game:GetService("RunService")
local Http=game:GetService("HttpService")
local Geometry=require(script.Parent.ObitoGeometry)
local assets=script.Parent:WaitForChild("ObitoWoodAssets")
local templates: {[string]: Model}={}
local loading: {[string]: boolean}={}
local shots: {[Model]: Model}={}
local captures: {[Model]: Folder}={}
local Wood={}
local up=Vector3.yAxis

local function fallback(asset: Instance): Model
	local model=Instance.new("Model")
	local anchor=Instance.new("Part")
	anchor.Name="BranchOrigin"
	anchor.Anchored=true
	anchor.Transparency=1
	anchor.CanCollide=false
	anchor.CanTouch=false
	anchor.CanQuery=false
	anchor.Size=Vector3.one*.1
	anchor.CFrame=CFrame.identity
	anchor.Parent=model
	local profiles=Http:JSONDecode((asset:WaitForChild("Curves") :: StringValue).Value)
	for _,row in profiles do
		local previous: Attachment?=nil
		for i=1,16,4 do
			local joint=Instance.new("Attachment")
			joint.Position=Vector3.new(row[i],row[i+1],row[i+2])
			joint.Parent=anchor
			if previous then
				local beam=Instance.new("Beam")
				beam.Attachment0=previous
				beam.Attachment1=joint
				beam.Width0=row[i-1]
				beam.Width1=row[i+3]
				beam.Color=ColorSequence.new(Color3.fromRGB(86,64,45),Color3.fromRGB(150,123,87))
				beam.Transparency=NumberSequence.new(0)
				beam.FaceCamera=true
				beam.LightInfluence=.85
				beam.Segments=1
				beam.Parent=anchor
			end
			previous=joint
		end
	end
	model.PrimaryPart=anchor
	return model
end

local function prepare(name: string)
	if loading[name] then return end
	loading[name]=true
	local asset=assets:WaitForChild(name)
	templates[name]=fallback(asset)
	task.spawn(function()
		local ok,surface=pcall(function() return Geometry.build(Geometry.read(asset:WaitForChild("Geometry")),512) end)
		if not ok then return end
		local model=Instance.new("Model")
		local mesh=surface.part
		mesh.Name=name
		mesh.Anchored=true
		mesh.DoubleSided=true
		mesh.CFrame=CFrame.new(surface.center)
		mesh.Parent=model
		model.WorldPivot=CFrame.identity
		local old=templates[name]
		templates[name]=model
		old:Destroy()
	end)
end

function Wood.preload()
	for _,name in {"Shaft","Fork","Grove0","Grove1"} do prepare(name) end
end

local function piece(parent: Folder,name: string): Model
	prepare(name)
	local model=templates[name]:Clone()
	model.Name=name
	model.Parent=parent
	return model
end

local function place(model: Model,frame: CFrame,scale: number)
	scale=math.max(.012,scale)
	if math.abs(model:GetScale()-scale)>.001 then model:ScaleTo(scale) end
	model:PivotTo(frame)
end

local function palm(source: Model): BasePart?
	local rig=source:FindFirstChild("HeroAppearance")
	local hand=if rig then rig:FindFirstChild("Bone_4_0") else nil
	if hand and hand:IsA("BasePart") then return hand end
	local root=source:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function ground(point: Vector3,source: Model,victim: Model?): Vector3
	local params=RaycastParams.new()
	local excluded: {Instance}={source}
	if victim then table.insert(excluded,victim) end
	params.FilterDescendantsInstances=excluded
	params.RespectCanCollide=true
	local hit=workspace:Raycast(point+up*2,-up*16,params)
	return if hit then hit.Position else point-up*3
end

local function animate(folder: Folder,msg: any,update: (number)->())
	local start=msg.at or workspace:GetServerTimeNow()
	local function advance()
		local age=math.max(0,workspace:GetServerTimeNow()-start)
		if age>=msg.duration or not msg.character.Parent or (msg.victim and not msg.victim.Parent) then
			folder:Destroy()
			return
		end
		update(age)
	end
	local connection=Run.PreRender:Connect(advance)
	folder.Destroying:Once(function() connection:Disconnect() end)
	advance()
end

local function facing(point: Vector3,direction: Vector3): CFrame
	return CFrame.lookAt(point,point+direction,if math.abs(direction.Unit.Y)>.97 then Vector3.xAxis else up)
end

function Wood.play(msg: any)
	local id=msg.id
	local source: Model=msg.character
	if not source or not source.Parent then return end
	if id=="ObitoCaptureEnd" then
		local active=captures[source]
		if active then active:Destroy() end
		return
	end
	local folder=Instance.new("Folder")
	folder.Name=id
	folder.Parent=workspace
	local from: Vector3=msg.origin
	local to: Vector3=msg.position
	local delta=to-from
	local dir=if delta.Magnitude>.001 then delta.Unit else -Vector3.zAxis

	if id=="ObitoWood" then
		local shaft=piece(folder,"Shaft")
		shots[source]=shaft
		folder.Destroying:Once(function() if shots[source]==shaft then shots[source]=nil end end)
		animate(folder,msg,function(age)
			local t=math.clamp(age/math.max(.001,msg.duration),0,1)
			place(shaft,facing(from:Lerp(to,t),dir),1)
		end)
	elseif id=="ObitoWoodSpikes" then
		local floor=ground(from,source,msg.victim)
		local woods={piece(folder,"Grove0"),piece(folder,"Grove1")}
		local flat=Vector3.new(dir.X,0,dir.Z)
		local frame=facing(floor,if flat.Magnitude>.01 then flat.Unit else -Vector3.zAxis)
		animate(folder,msg,function(age)
			for index,model in woods do
				local t=math.clamp((age-(index-1)*.06)/.27,0,1)
				local sink=math.clamp((age-msg.duration+.7)/.7,0,1)
				local level=1-(1-t)^3
				place(model,frame*CFrame.new(0,-13*(1-level+sink*sink),0),.77+.23*level)
			end
		end)
	elseif id=="ObitoCapture" then
		local victim: Model=msg.victim
		local old=captures[source]
		if old then old:Destroy() end
		captures[source]=folder
		folder.Destroying:Once(function() if captures[source]==folder then captures[source]=nil end end)
		local roots={piece(folder,"Fork"),piece(folder,"Fork"),piece(folder,"Fork")}
		local floor=ground(to,source,victim)
		animate(folder,msg,function(age)
			local chest=victim:GetPivot().Position+up*.55
			for i,model in roots do
				local angle=i*math.pi*2/3
				local radial=Vector3.new(math.cos(angle),0,math.sin(angle))
				local t=math.clamp((age-(i-1)*.055)/.32,0,1)
				local strength=(1-(1-t)^3)*math.clamp((msg.duration-age)/.22,0,1)
				local foot=Vector3.new(chest.X,floor.Y-.3,chest.Z)+radial*1.85
				local axis=(chest+radial*.35-foot).Unit
				place(model,facing(foot,axis)*CFrame.Angles(0,0,angle*.55),strength*1.08)
			end
		end)
	else
		local victim: Model=msg.victim
		local hand=palm(source)
		if not hand or not victim then folder:Destroy();return end
		local shaft: Model?=nil
		if id=="ObitoWoodImpact" then
			local moving=shots[source]
			if moving and moving.Parent then moving.Parent:Destroy() end
		else
			shaft=piece(folder,"Shaft")
		end
		local fork=piece(folder,"Fork")
		local passive=id=="ObitoWoodProc"
		animate(folder,msg,function(age)
			local chest=victim:GetPivot().Position+up*.5
			local start=hand.Position
			local direction=if passive and (chest-start).Magnitude>.02 then (chest-start).Unit else dir
			local burst=if passive then .2 else 0
			local fade=math.clamp((msg.duration-age)/.18,0,1)
			if shaft then
				local t=math.clamp(age/.2,0,1)
				place(shaft,facing(start,direction),math.clamp((chest-start).Magnitude/3.34,.3,2)*t*fade)
			end
			local t=math.clamp((age-burst)/.14,0,1)
			place(fork,facing(chest-direction*.35,direction),(1-(1-t)^3)*fade)
		end)
	end
end
return Wood
