--!strict
-- The root poses and bark come from Obito's 3obteff1_root_ptc00 in Storm Connections.
local Assets = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local Http = game:GetService("HttpService")
local Geometry = require(script.Parent.ObitoGeometry)
local assets = script.Parent:WaitForChild("ObitoWoodAssets")

type Station = {number}
type Profile = {{Station}}
type Surface = {part: MeshPart, center: Vector3}
local surfaces: {[string]: {Surface}} = {}
local profiles: {[string]: {Profile}} = {}
local started = false
local profilesReady = Instance.new("BindableEvent")
local Surface = {}

local function decode(text: string): buffer
	return Encoding:Base64Decode(buffer.fromstring(text))
end

local function content(object: Object): Content
	local status, baked = Assets:CreateDataModelContentAsync(Content.fromObject(object))
	assert(status == Enum.CreateContentResult.Success and baked)
	return baked
end

local function bark(): Content
	local data = decode(Geometry.read(assets:WaitForChild("Bark")))
	local size = Vector2.new(buffer.readu16(data, 0), buffer.readu16(data, 2))
	local pixels = buffer.create(size.X * size.Y * 4)
	buffer.copy(pixels, 0, data, 4)
	local image = assert(Assets:CreateEditableImage({Size=size}))
	local ok, result = pcall(function()
		image:WritePixelsBuffer(Vector2.zero, size, pixels)
		return content(image)
	end)
	image:Destroy()
	if not ok then error(result) end
	return result
end

local function poseMesh(topology: buffer, positions: buffer, texture: Content): Surface
	local count, faces = buffer.readu16(topology, 0), buffer.readu16(topology, 2)
	local mesh = assert(Assets:CreateEditableMesh())
	local lower, upper = Vector3.one * math.huge, Vector3.one * -math.huge
	local ok, result = pcall(function()
		local vertices, uvs = {}, {}
		for i=0,count-1 do
			local p = i*6
			local v = Vector3.new(buffer.readi16(positions,p), buffer.readi16(positions,p+2), buffer.readi16(positions,p+4))/2048
			lower, upper = lower:Min(v), upper:Max(v)
			vertices[i] = mesh:AddVertex(v)
			local uv = 4+i*4
			uvs[i] = mesh:AddUV(Vector2.new(buffer.readu16(topology,uv), buffer.readu16(topology,uv+2))/65535)
		end
		local center = (lower+upper)/2
		for _,id in vertices do mesh:SetPosition(id,mesh:GetPosition(id)-center) end
		for i=0,faces-1 do
			local p = 4+count*4+i*6
			local a,b,c = buffer.readu16(topology,p),buffer.readu16(topology,p+2),buffer.readu16(topology,p+4)
			local face = mesh:AddTriangle(vertices[a],vertices[b],vertices[c])
			mesh:SetFaceUVs(face,{uvs[a],uvs[b],uvs[c]})
		end
		return content(mesh)
	end)
	mesh:Destroy()
	if not ok then error(result) end
	local part = Assets:CreateMeshPartAsync(result,{CollisionFidelity=Enum.CollisionFidelity.Box})
	part.TextureContent=texture
	part.Color=Color3.new(1,1,1)
	part.DoubleSided=true
	part.Anchored=true
	part.CanCollide,part.CanTouch,part.CanQuery=false,false,false
	return {part=part,center=(lower+upper)/2}
end

function Surface.preload()
	if started then
		if not profiles.Root then profilesReady.Event:Wait() end
		return
	end
	started=true
	for _,name in {"Spear","Root"} do
		local asset = assets:WaitForChild(name)
		local shapes: {Profile} = {}
		for i=0,if name=="Root" then 8 else 0 do
			local entry = asset:WaitForChild(string.format("Shape%02d",i)) :: StringValue
			table.insert(shapes,Http:JSONDecode(entry.Value))
		end
		profiles[name]=shapes
	end
	profilesReady:Fire()
	task.spawn(function()
		local ok,texture=pcall(bark)
		if not ok then return end
		for _,name in {"Spear","Root"} do
			local asset = assets:WaitForChild(name)
			local topology=decode((asset:WaitForChild("Topology") :: StringValue).Value)
			local frames: {Surface} = {}
			for i=1,#profiles[name] do
				local pose=asset:WaitForChild(string.format("Pose%02d",i-1)) :: StringValue
				local built,surface=pcall(poseMesh,topology,decode(pose.Value),texture)
				if not built then break end
				table.insert(frames,surface)
				task.wait()
			end
			if #frames==#profiles[name] then surfaces[name]=frames
			else for _,surface in frames do surface.part:Destroy() end end
		end
	end)
end

-- The lightweight profile follows the same three animated limbs while meshes load,
-- and stays usable on clients without an editable-asset budget.
local function ribbon(parent: Folder, initial: Profile)
	local origin=Instance.new("Part")
	origin.Name="RootProfile"
	origin.Anchored,origin.CanCollide,origin.CanTouch,origin.CanQuery=true,false,false,false
	origin.Transparency=1
	origin.Size=Vector3.one*.1
	origin.Parent=parent
	local chains: {{{joint: Attachment, beam: Beam?}}} = {}
	for _,limb in initial do
		local nodes={}
		local previous: Attachment?=nil
		for _ in limb do
			local joint=Instance.new("Attachment")
			joint.Parent=origin
			local beam: Beam?=nil
			if previous then
				beam=Instance.new("Beam")
				beam.Attachment0,beam.Attachment1=previous,joint
				beam.FaceCamera=true
				beam.Segments=1
				beam.LightInfluence=.82
				beam.Color=ColorSequence.new(Color3.fromRGB(92,66,46),Color3.fromRGB(181,150,109))
				beam.Transparency=NumberSequence.new(0)
				beam.Parent=origin
			end
			table.insert(nodes,{joint=joint,beam=beam})
			previous=joint
		end
		table.insert(chains,nodes)
	end
	return origin, function(frame:CFrame,scale:number,shape:Profile)
		origin.CFrame=frame
		for i,limb in shape do
			for j,p in limb do
				local node=chains[i][j]
				node.joint.Position=Vector3.new(p[1],p[2],p[3])*scale
				local beam=node.beam
				if beam then beam.Width0=limb[j-1][4]*scale;beam.Width1=p[4]*scale end
			end
		end
	end
end

function Surface.piece(parent: Folder,name: string): (CFrame,number,number)->()
	Surface.preload()
	local shapes=profiles[name]
	local origin: Part?=nil
	local draw: ((CFrame,number,Profile)->())?=nil
	local mesh: MeshPart?=nil
	local current=0
	local lastFrame: CFrame?=nil
	local lastScale=-1
	return function(frame:CFrame,scale:number,pose:number)
		local i=math.clamp(math.round(pose)+1,1,#shapes)
		local cache=surfaces[name]
		if current==i and lastFrame==frame and lastScale==scale and (not cache or mesh) then return end
		lastFrame,lastScale=frame,scale
		if not cache then
			if not draw then origin,draw=ribbon(parent,shapes[i]) end
			if draw then draw(frame,scale,shapes[i]) end
			current=i
			return
		end
		if origin then origin:Destroy();origin=nil;draw=nil end
		local surface=cache[i]
		local part: MeshPart
		if mesh then
			part=mesh
			if current~=i then part:ApplyMesh(surface.part) end
		else
			part=surface.part:Clone() :: MeshPart
			part.Name=name
			part.Parent=parent
			mesh=part
		end
		current=i
		part.Size=surface.part.Size*math.max(.005,scale)
		part.CFrame=frame*CFrame.new(surface.center*scale)
	end
end
return Surface
