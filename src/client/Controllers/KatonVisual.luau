--!strict
-- The only hard silhouettes are the blade and the dragon's face. All fire,
-- including their wakes, is advected in Blender and animated at runtime.
local Atlas = require(script.Parent.EffectAtlas)
local Media = require(script.Parent.LocalRigMedia)
local Visual = {}
local ready: {[string]: MeshPart} = {}
local requested: {[string]: boolean} = {}
local queue: {string} = {}
local working = false
local texture: Content? = nil
local unavailable = false
local pool: {[string]: {MeshPart}} = {}
local spare: {Part} = {}
local V, angles = Vector3.new, CFrame.Angles

type Piece = {size: Vector3, offset: Vector3, turn: CFrame, hue: Color3, shape: Enum.PartType}
type Sheet = {create: (BillboardGui | SurfaceGui | Frame)->Atlas.Sprite, show: (Atlas.Sprite,number)->()}
type Cel = {part: Part, gui: BillboardGui, plane: Frame, sprite: Atlas.Sprite, sheet: Sheet, key: string}
export type Handle = {anchor: Part?, cel: Cel?, parent: Instance, name: string, simple: boolean, mesh: MeshPart?, parts: {Part}, mane: {Handle}?, released: boolean}
local recipes: {[string]: {Piece}} = {}
local function recipe(name: string): {Piece}
	if recipes[name] then return recipes[name] end
	local parts: {Piece} = {}
	local function add(size: Vector3, offset: Vector3, color: string, turn: CFrame?, kind: Enum.PartType?)
		table.insert(parts, {size=size,offset=offset,turn=turn or CFrame.identity,hue=Color3.fromHex(color),shape=kind or Enum.PartType.Ball})
	end
	if name=="Shuriken" then
		for i=0,3 do
			local turn=angles(0,i*math.pi/2,0)
			add(V(.19,.77,.46),turn:VectorToWorldSpace(V(0,0,-.19)),"202333",turn,Enum.PartType.Wedge)
			add(V(.12,.62,.34),turn:VectorToWorldSpace(V(.14,0,-.22)),"FF751B",turn*angles(0,.74,0))
		end
	else
		add(V(.92,.94,.59),V(0,0,-.115),"FF5D15")
		add(V(.69,.72,.41),V(0,0,-.275),"FFD044")
		for s=-1,1,2 do
			add(V(.35,.38,.73),V(.20*s,.09,.116),"F64018",angles(-.16,s*.31,0),Enum.PartType.Wedge)
			if name=="Dragon" then
				add(V(.22,.09,.25),V(.32*s,.25,-.286),"411925",angles(-.38,.3*s,0))
			end
		end
		if name=="Dragon" then
			add(V(.58,.17,.33),V(0,-.162,-.321),"4B1120")
			add(V(.53,.14,.47),V(0,-.287,-.254),"FF821B",angles(-.15,0,0))
		end
	end
	recipes[name]=parts
	return parts
end

local function loadQueue()
	local data=script.Parent:FindFirstChild("KatonMedia")
	if not texture then
		local ok,result=pcall(function()
			assert(data, "missing KatonMedia")
			return Media.readTexture(data:FindFirstChild("Pixels") :: Instance)
		end)
		if not ok then
			unavailable=true
			table.clear(queue)
			working=false
			warn("Katon: using simplified shapes",result)
			return
		end
		texture=result
	end
	while #queue>0 do
		local name=table.remove(queue,1) :: string
		local ok,result=pcall(function()
			local surfaces=(data :: Instance):FindFirstChild("Surfaces") :: Instance
			local mesh=Media.readMesh(surfaces:FindFirstChild(name) :: Instance,texture :: Content)
			mesh.Anchored=true
			mesh.CastShadow=false
			mesh.DoubleSided=true
			mesh.Name=name
			mesh.Transparency=1
			mesh.Material=Enum.Material.Neon
			return mesh
		end)
		if ok then ready[name]=result else warn("Katon: simplified "..name, result) end
		task.wait()
	end
	working=false
end

function Visual.new(parent: Instance, name: string, simple: boolean?): Handle
	if (name=="Dragon" or name=="Shuriken") and not simple and not unavailable and not requested[name] then
		requested[name]=true
		table.insert(queue,name)
		if not working then working=true;task.defer(loadQueue) end
	end
	return {anchor=nil,cel=nil,parent=parent,name=name,simple=simple==true,mesh=nil,parts={},released=false}
end

local function returnParts(h: Handle)
	for _,p in h.parts do
		if #spare<64 and p.Parent then
			p.Parent=nil
			table.insert(spare,p)
		else p:Destroy() end
	end
	table.clear(h.parts)
end

-- One decoded texture per pair of loops. Sprite instances are pooled by atlas
-- so an overlap cannot attach the wrong image to a recycled billboard.
local sheets:{[string]:Sheet}={}
local spareCels:{[string]:{Cel}}={}
local maps:{[string]:string}={Black="Aura",Ward="Aura",Burst="Fallout",Ash="Fallout",Shuriken="Fallout"}
local second:{[string]:boolean}={Jet=true,Ash=true,Ward=true}
local speeds:{[string]:number}={Sun=19,Jet=24,Burst=22,Black=16,Ash=11,Ward=20}
local function acquire(h:Handle):Cel
	local group=maps[h.name] or "Breath"
	local key=group..(if h.simple then "Simple" else "")
	local stock=spareCels[key]
	local cel=stock and table.remove(stock)
	if not cel then
		local sheet=sheets[key]
		if not sheet then
			sheet=Atlas.new(script,16,function()
				local media=script.Parent:FindFirstChild("KatonMedia") :: Instance
				return Media.readAsset(media:FindFirstChild(group) :: Instance)
			end,h.simple)
			sheets[key]=sheet
		end
		local p=Instance.new("Part")
		p.Anchored=true
		p.CanCollide,p.CanTouch,p.CanQuery,p.CastShadow=false,false,false,false
		p.Transparency=1
		p.Size=Vector3.one*.05
		local gui=Instance.new("BillboardGui")
		gui.Name="Flame"
		gui.LightInfluence=0
		gui.MaxDistance=480
		gui.ClipsDescendants=false
		gui.Parent=p
		local plane=Instance.new("Frame")
		plane.Name="Plane"
		plane.BackgroundTransparency=1
		plane.AnchorPoint=Vector2.new(.5,.5)
		plane.Position=UDim2.fromScale(.5,.5)
		plane.Parent=gui
		cel={part=p,gui=gui,plane=plane,sprite=sheet.create(plane),sheet=sheet,key=key}
	end
	local c=cel :: Cel
	c.part.Name=if h.name=="Dragon" or h.name=="Shuriken" then "Wake" else h.name
	c.part.Parent=h.parent
	h.cel=c
	h.anchor=c.part
	return c
end

-- Project direction into the view plane. Keep both endpoints of the jet in
-- world space and cancel perspective foreshortening in the camera-facing cel.
local function paint(h:Handle,cf:CFrame,size:Vector3,alpha:number,age:number)
	if alpha>=1 then
		if h.cel then h.cel.gui.Enabled=false end
		return
	end
	local c=h.cel or acquire(h)
	local name=h.name
	local gui=c.gui
	local offset=Vector3.zero
	local center=cf.Position
	local width,height=size.X,size.Y
	local degrees=0
	local cam=workspace.CurrentCamera
	local dir=cf.LookVector
	local projected=1
	local jet=name=="Jet"
	if cam and (jet or name=="Dragon" or name=="Phoenix" or name=="Spiral" or name=="Sun") then
		local dx,dy=dir:Dot(cam.CFrame.RightVector),dir:Dot(cam.CFrame.UpVector)
		projected=math.sqrt(dx*dx+dy*dy)
		degrees=math.deg(math.atan2(-dy,dx))
	end
	if jet then
		offset=dir*size.Z*.5
		center-=offset
		width=math.max(size.Z*projected,.02)
		height=size.X*1.18
	elseif name=="Dragon" then
		center-=dir*size.Z*.34
		width,height=size.Z*1.05,size.X*1.22
		alpha+=.05
	elseif name=="Shuriken" then
		width,height=size.X*1.22,size.X*1.4
		alpha+=.33
	elseif name=="Phoenix" or name=="Spiral" then
		width,height=math.max(size.X,size.Z*projected),size.X*1.42
	elseif name=="Sun" then
		width,height=size.X*1.26,size.X*1.19
	elseif name=="Ward" then
		width=size.Z*1.46
	elseif name=="Ash" then
		height=math.max(size.X*.59,height)
		width=math.max(width,size.Z)
	end
	if alpha>=1 then gui.Enabled=false;return end
	c.part.CFrame=CFrame.new(center)
	local edge=math.max(width,height,.03)
	local ratio=1
	if cam then
		-- Preserve the projected size when raising the sprite clear of the ground.
		local ray=center+offset-cam.CFrame.Position
		local depth=ray:Dot(cam.CFrame.LookVector)
		if depth>.1 then
			local lift=math.abs(offset:Dot(cam.CFrame.LookVector))+edge*(if jet then .16 else .36)
			ratio=math.max(.1,1-lift/depth)
			offset-=ray*(1-ratio)
		end
	end
	gui.StudsOffsetWorldSpace=offset
	gui.Size=UDim2.fromScale(edge*ratio,edge*ratio)
	c.plane.Size=UDim2.fromScale(width/edge,height/edge)
	c.plane.Rotation=degrees
	gui.Enabled=true
	local sprite=c.sprite
	Atlas.opacity(sprite,alpha)
	c.sheet.show(sprite,(if second[name] then 16 else 0)+math.floor(age*(speeds[name] or 25))%16)
end

function Visual.draw(h: Handle, cf: CFrame, size: Vector3, transparency: number, age: number?)
	if h.released then return end
	local alpha=math.clamp(transparency,0,1)
	local clock=age or os.clock()
	paint(h,cf,size,alpha,clock)
	if h.name=="Dragon" then
		local mane=h.mane
		if not mane and alpha<1 then
			mane={Visual.new(h.parent,"Sun",h.simple),Visual.new(h.parent,"Sun",h.simple)}
			h.mane=mane
		end
		if mane then
			for i,wisp in mane do
				local k=2*i-3
				local wave=math.sin(clock*15+k)
				local trailing=cf*CFrame.new(size.X*k*(.31+.09*wave),.08*size.Y,size.Z*(.31+.05*wave))
				local phase=clock+.14*i
				paint(wisp,trailing*angles(0,k*.24+.2*wave,0),size*(.73+.09*wave),alpha,phase)
			end
		end
	end
	if h.name~="Dragon" and h.name~="Shuriken" then return end
	if alpha==1 then
		if h.mesh then h.mesh.Transparency=1 end
		for _,p in h.parts do p.Transparency=1 end
		return
	end
	local mesh=h.mesh
	local template=ready[h.name]
	if not mesh and template and not h.simple then
		returnParts(h)
		local stock=pool[h.name]
		mesh=(stock and table.remove(stock)) or template:Clone()
		h.mesh=mesh
		mesh.Parent=h.parent
	end
	if mesh then
		mesh.CFrame=cf
		mesh.Size=size
		mesh.Transparency=alpha
		return
	end
	for i,piece in recipe(h.name) do
		local p=h.parts[i]
		if not p then
			p=table.remove(spare) or Instance.new("Part")
			p.Anchored=true
			p.CanCollide,p.CanTouch,p.CanQuery,p.CastShadow=false,false,false,false
			p.Name=h.name
			p.Material=if h.name=="Black" or h.name=="Ash" or h.name=="Shuriken" and i%2==1 then Enum.Material.SmoothPlastic else Enum.Material.Neon
			-- Ball parts force uniform scaling. Use a sphere mesh on a block
			-- so a long jet retains its aspect ratio without the mesh APIs.
			local shape=p:FindFirstChildOfClass("SpecialMesh") or Instance.new("SpecialMesh",p)
			shape.MeshType=if piece.shape==Enum.PartType.Wedge then Enum.MeshType.Wedge else Enum.MeshType.Sphere
			p.Color=piece.hue
			p.Parent=h.parent
			h.parts[i]=p
		end
		p.Size=size*piece.size
		p.CFrame=cf*CFrame.new(size*piece.offset)*piece.turn
		p.Transparency=alpha
	end
end

function Visual.release(h: Handle)
	if h.released then return end
	h.released=true
	if h.mane then
		for _,wisp in h.mane do Visual.release(wisp) end
		h.mane=nil
	end
	local c=h.cel
	if c then
		local stock=spareCels[c.key] or {}
		spareCels[c.key]=stock
		if #stock<24 and c.part.Parent then
			c.part.Parent=nil
			table.insert(stock,c)
		else c.part:Destroy() end
		h.anchor,h.cel=nil,nil
	end
	returnParts(h)
	local mesh=h.mesh
	if mesh then
		local stock=pool[h.name] or {}
		pool[h.name]=stock
		if #stock<16 and mesh.Parent then
			mesh.Parent=nil
			table.insert(stock,mesh)
		else mesh:Destroy() end
		h.mesh=nil
	end
end
return Visual
