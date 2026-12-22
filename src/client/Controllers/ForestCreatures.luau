--!strict
-- Local, camera-culled rigs. Each visible animal shares its species' mesh
-- templates and has its own motion phase. Only the server rig takes hits.
local config = require(game.ReplicatedStorage.Shared.Config.JungleConfig)
local Http = game:GetService("HttpService")
local Library = require(script.Parent.CostumeLibrary)
local Media = script.Parent:WaitForChild("WildlifeMedia")
local V, At, Turn = Vector3.new, CFrame.new, CFrame.Angles

type Bone = {cf:CFrame, role:string, id:number}
type Piece = {template:BasePart, bone:Bone}
type Asset = {proxy:{Piece}?, surfaces:{Piece}?, ready:boolean}
local cache: {[string]:Asset} = {}

local function piece(template:BasePart, name:string, cf:CFrame): Piece
	local role, id = string.match(name,"^(%a+)(%-?%d+)$")
	assert(role and id, name)
	template.Name = name
	template.Anchored, template.Massless, template.CastShadow = true, true, false
	template.CanCollide, template.CanTouch, template.CanQuery = false, false, false
	template.Material = Enum.Material.SmoothPlastic
	return {template=template,bone={cf=cf,role=role,id=tonumber(id) :: number}}
end

local function detailed(asset:Asset, source:Instance)
	local templates:Library.Templates = {}
	local offsets:{[string]:CFrame} = {}
	local ok, reason = pcall(Library.load,source,templates,offsets)
	if not ok or not templates.head0 then
		for _,part in templates do part:Destroy() end
		warn("Using local primitive wildlife",source.Name,reason)
		return
	end
	local surfaces: {Piece} = {}
	for name,template in templates do
		table.insert(surfaces,piece(template,name,offsets[name]))
	end
	asset.surfaces = surfaces
	asset.ready = true
	if asset.proxy then
		for _,entry in asset.proxy do entry.template:Destroy() end
		asset.proxy = nil
	end
end

local function request(kind:string): Asset
	local cached = cache[kind]
	if cached then return cached end
	local source = Media:FindFirstChild(kind) :: Instance
	local proxies: {Piece} = {}
	local rows = Http:JSONDecode((source:FindFirstChild("Fallback") :: StringValue).Value)
	for _,row in rows do
		local part = Instance.new("Part")
		if row[2]=="Oval" then
			-- A Ball part clamps the axes to a sphere. Keep the authored
			-- proportions of the eyelids, fangs and shells in fallback too.
			local oval = Instance.new("SpecialMesh")
			oval.MeshType = Enum.MeshType.Sphere
			oval.Parent = part
		end
		part.Size = V(row[4][1],row[4][2],row[4][3])
		part.Color = Color3.fromHex(row[3])
		table.insert(proxies,piece(part,row[1],(CFrame.new :: any)(table.unpack(row[5]))))
	end
	local asset:Asset = {proxy=proxies, surfaces=nil, ready=false}
	cache[kind] = asset
	if not (game:GetService("RunService"):IsStudio() and workspace:GetAttribute("TestPrimitiveWildlife")) then
		task.defer(detailed,asset,source)
	end
	return asset
end

local function skin(model:Model, root:BasePart, kind:string)
	local asset = request(kind)
	local scale = if model:GetAttribute("PackSlot") ~= 1 then .68 else config.Profiles[kind].scale
	local art = Instance.new("Folder")
	art.Name = "Wildlife"
	local parts:{BasePart} = {}
	local bones:{Bone} = {}
	local frames:{CFrame} = {}
	local upgraded = false
	local function add(part:BasePart, bone:Bone)
		local cf = bone.cf
		part.Size *= scale
		part.CFrame = root.CFrame
		part.Parent = art
		table.insert(parts,part)
		table.insert(bones,{cf=At(cf.Position*scale)*cf.Rotation,role=bone.role,id=bone.id})
	end
	local function assemble()
		for _,part in parts do part:Destroy() end
		table.clear(parts)
		table.clear(bones)
		table.clear(frames)
		local pieces = asset.surfaces or asset.proxy :: {Piece}
		for _,entry in pieces do add(entry.template:Clone(),entry.bone) end
		if kind=="Toad" or kind=="Spider" then
			local tongue = kind=="Toad"
			local width = if tongue then .31 else .14
			local part = Instance.new("Part")
			part.Transparency = 1
			part.Size = V(width,width,.1)
			part.Color = if tongue then Color3.fromHex("EC6381") else Color3.fromHex("F2F6FF")
			local origin = if tongue then At(0,1.87,-2) else At(0,1.07,-1.91)
			add(part,piece(part,"lash0",origin).bone)
		end
		upgraded = asset.ready
		art:SetAttribute("Detailed",upgraded)
	end
	assemble()
	art.Parent = model
	local phase = root.Position.X % 6
	local function offset(x:number,y:number,z:number): CFrame
		return At(x*scale,y*scale,z*scale)
	end
	return function(now:number, dt:number)
		-- Upgrade only inside the existing visible tick. Culled rigs need no listeners.
		if not upgraded and asset.ready then assemble() end
		local speed = math.min(1, root.AssemblyLinearVelocity.Magnitude/8)
		phase += dt*(2+speed*10)
		-- Pull back before contact. Only a confirmed hit extends the tongue/web.
		local untilAt = model:GetAttribute("CampWindupUntil")
		local windup = if typeof(untilAt)=="number" then math.clamp(1-(untilAt-now)/config.Windup,0,1) else 0
		local brace = math.sin(math.pi * windup)
		local lunge = math.clamp((windup-.58)/.42,0,1)
		local elapsed = now-((model:GetAttribute("StrikeAt") or 0) :: number)
		local hit = if elapsed<0 then 0 else math.max(0,1-elapsed/.32)
		local extension = math.max(lunge,hit) - .5*brace
		local step = math.abs(math.sin(phase))
		local hop = if kind=="Toad" then .49 else .11
		local body = root.CFrame*At(0,-3,0)*offset(0,.045*math.sin(phase)+speed*hop*step-.14*brace,-extension*.29)
		local head = offset(0,-extension*.18,-extension*.46)*Turn(.18*brace,0,0)
		for i,b in bones do
			local cf, id = b.cf, b.id
			if b.role=="leg" or b.role=="paw" then
				local swing = math.sin(phase+math.abs(id)*1.7)*math.sign(id)*speed
				cf = offset(0,math.max(0,swing)*.25,swing*.39)*Turn(swing*.09,0,0)*cf
				if b.role=="paw" then
					cf = offset(.73,1.98,-1.31)*Turn(extension*1.16,0,0)*offset(-.73,-1.98,1.31)*cf
				end
			elseif b.role=="head" then
				cf = head*cf
			elseif b.role=="arm" then
				local raise = extension - .6*brace
				local swing = speed*id*math.sin(phase)*.17
				cf = offset(0,3.4,-.22)*Turn(raise*.81+swing,0,0)*offset(0,-3.4,.22)*cf
			elseif b.role=="tail" then
				cf = offset(math.sin(phase*.62-id*.18)*id*.14,0,0)*cf
			elseif b.role=="coil" then
				cf = offset(math.sin(phase*.7-id*.46)*id*.069,-extension*.18,-extension*.46*math.max(0,1-id*.24))*cf
			elseif b.role=="segment" then
				local j = math.abs(id)
				local wave = math.sin(phase-j*.88)
				if kind=="Leech" then
					cf = offset(0,.15*wave,-extension*.46*(1-j/8)+wave*.18)*cf
				else
					local stride = wave*speed*.34
					cf = offset(wave*j*.06,math.max(0,stride)*.23,stride*.36-extension*.46*math.max(0,1-j*.25))*cf
				end
			elseif b.role=="lash" then
				local p = parts[i]
				local length = math.max(.08,((model:GetAttribute("StrikeDistance") or 0) :: number)+cf.Z-.75*scale)*hit
				p.Transparency = if length>.06 then 0 else 1
				if length>.06 then
					p.Size = V(p.Size.X,p.Size.Y,length)
					cf = head*cf*At(0,0,-length*.5)
				end
			end
			frames[i] = body*cf
		end
		workspace:BulkMoveTo(parts,frames,Enum.BulkMoveMode.FireCFrameChanged)
	end
end
return skin
