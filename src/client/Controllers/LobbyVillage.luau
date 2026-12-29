--!strict
-- The entire street is local scenery. The server owns the walkable floor,
-- its boundaries and the queues. Nothing here can intercept a tap or ray.
local Shared = game:GetService("ReplicatedStorage").Shared
local Trees = require(Shared.ForestTrees)
local Config = require(Shared.Config.VillageLobby)
local V, at, turn = Vector3.new, CFrame.new, CFrame.Angles
local color = Color3.fromHex
local ink, cedar, beam = color("362736"), color("6B392B"), color("9C5137")
local clay, lacquer, orange = color("B6422C"), color("87232A"), color("EB7736")
local gold, paper, plaster = color("EEAF59"), color("FFE8B6"), color("E8B47B")
local window, jade, slate = color("233847"), color("30777A"), color("405972")
local vertical = turn(0,0,math.pi/2)
local Village = {}

local function part(parent: Instance, name: string, cf: CFrame, size: Vector3, tint: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name, p.CFrame, p.Size, p.Color = name, cf, size, tint
	if shape then p.Shape = shape end
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.CastShadow = size.X > 2 and size.Y > .4 and size.Z > 2
	p.Parent = parent
	return p
end

local function drum(root: Instance, cf: CFrame, y: number, height: number, diameter: number, tint: Color3)
	part(root, "Course", cf*at(0,y,0)*vertical, V(height,diameter,diameter), tint, Enum.PartType.Cylinder)
end

local function lantern(root: Instance, cf: CFrame, tint: Color3)
	part(root,"Paper lantern",cf,V(1.15,1.64,1.15),tint,Enum.PartType.Ball)
	drum(root,cf,.73,.19,.69,ink)
	drum(root,cf,-.73,.19,.69,ink)
	part(root,"Tassel",cf*at(0,-1.01,0),V(.13,.45,.13),gold)
end

-- Compact version of the three-tiered AllianceFortress headquarters. Brush
-- strokes are geometry so that the Fire seal reads even while fonts load.
local function residence(root: Instance, cf: CFrame)
	drum(root,cf,.43,.86,20.4,cedar)
	for floor=0,2 do
		local level = cf*at(0,.85+floor*4.65,0)
		local width = 19.8 - floor*1.6
		drum(root,level,2,4.1,width,clay)
		drum(root,level,2.69,1.97,width+.18,window)
		drum(root,level,1.64,.22,width+.41,orange)
		for j=-5,5 do
			local frame = level*turn(0,j*math.pi/11,0)*at(0,2.69,width*.5)
			part(root,"Window frame",frame,V(.22,2,.38),beam)
		end
		drum(root,level,3.95,.38,width+2.3,lacquer)
		drum(root,level,4.21,.22,width+2.6,gold)
		drum(root,level,4.45,.36,width+2.27,orange)
		drum(root,level,4.79,.37,width+1.18,clay)
	end
	drum(root,cf,15.57,.47,15.6,orange)
	drum(root,cf,15.9,.24,14,lacquer)
	drum(root,cf,16.05,.18,13.28,gold)
	local porch = cf*at(0,0,10)
	part(root,"Steps",porch*at(0,.24,1),V(9.2,.48,3.5),plaster)
	part(root,"Portal",porch*at(0,2.51,0),V(7.7,4.88,1.83),ink)
	part(root,"Lintel",porch*at(0,4.9,.9),V(9.2,.53,2.91),orange)
	for _,s in {-1,1} do
		part(root,"Door",porch*at(1.39*s,2.48,1),V(2.68,4.22,.33),beam)
		part(root,"Door pull",porch*at(.4*s,2.4,1.22),V(.18,1.07,.16),gold)
		lantern(root,porch*at(3.81*s,3.82,1.24),gold)
	end
	local seal = cf*at(0,8.73,10.8)*turn(-.16,math.pi/2,0)
	local function badge(depth: number, diameter: number, tint: Color3)
		part(root,"Fire medallion",seal*at(-depth,0,0),V(.39,diameter,diameter),tint,Enum.PartType.Cylinder)
	end
	badge(0,7.6,ink)
	badge(.31,7.26,gold)
	badge(.58,6.74,paper)
	local face = seal*at(-.83,0,0)*turn(0,-math.pi/2,0)
	local function stroke(x: number,y: number,u: number,v: number)
		local transform = face*at((x+u)/2,(y+v)/2,0)*turn(0,0,math.atan2(v-y,u-x))
		part(root,"Fire calligraphy",transform,V(math.sqrt((x-u)^2+(y-v)^2)+.13,.47,.15),lacquer)
	end
	stroke(.12,2.38,-.12,-.18)
	stroke(-.12,-.18,-.81,-1.26)
	stroke(-.81,-1.26,-2.17,-2.02)
	stroke(-.04,.14,.82,-1.14)
	stroke(.82,-1.14,2.19,-1.98)
	stroke(-2.09,1.45,-1.54,.13)
	stroke(1.23,.2,2.23,1.51)
end

local function house(root: Instance, cf: CFrame, height: number, tile: Color3)
	drum(root,cf,height*.5,height,11.2,plaster)
	drum(root,cf,.5,1,11.55,cedar)
	drum(root,cf,height-2.07,2.3,11.42,window)
	drum(root,cf,height-3.31,.22,11.65,beam)
	for j=-3,3 do
		part(root,"Mullion",cf*turn(0,j*.52,0)*at(0,height-2.07,5.69),V(.17,2.32,.23),gold)
	end
	drum(root,cf,height-.35,.44,13,ink)
	for i=0,3 do drum(root,cf,height+i*.38,.42,13-i*1.18,tile:Lerp(ink,i*.065)) end
	drum(root,cf,height+2,1.48,4.85,beam)
	drum(root,cf,height+2.87,.38,5.8,tile)
	part(root,"Door",cf*at(0,2.4,5.5),V(3.5,4.8,.46),cedar)
	part(root,"Awning",cf*at(0,4.82,5.94)*turn(.24,0,0),V(5.95,.37,2.35),tile)
end

local function shop(root: Instance, cf: CFrame, ramen: boolean)
	local roof = if ramen then jade else slate
	local cloth = if ramen then lacquer else window
	part(root,"Plaster",cf*at(0,3.71,-.2),V(14.4,7.42,7.7),paper)
	part(root,"Counter recess",cf*at(0,3.27,3.67),V(13.7,6.56,.14),cedar)
	part(root,"Serving window",cf*at(0,3.41,3.77),V(11.41,4.26,.21),ink)
	part(root,"Counter",cf*at(0,1.21,4.36),V(11.56,2.42,1.62),beam)
	part(root,"Bar",cf*at(0,2.47,4.45),V(12.11,.25,2.12),gold)
	for _,s in {-1,1} do
		part(root,"Cedar post",cf*at(s*6.44,3.6,4.23),V(.55,7.2,.62),cedar)
		lantern(root,cf*at(s*6.42,5.52,5.19),if ramen then orange else gold)
		-- Two pitches flatten towards the lip of the tiled roof.
		local ridge = cf*at(0,8.39,1.89*s)*turn(.41*s,0,0)
		local eave = cf*at(0,7.35,4.98*s)*turn(.14*s,0,0)
		part(root,"Tiles",ridge,V(16,.62,4.3),roof)
		part(root,"Eaves",eave,V(16.36,.64,2.78),roof)
		part(root,"Fascia",eave*at(0,-.36,1.21*s),V(16.51,.29,.49),clay)
		for k=-3,3 do
			part(root,"Tile rib",ridge*at(k*2.5,.3,0),V(.15,.19,4.3),roof:Lerp(ink,.28))
		end
	end
	part(root,"Roof spine",cf*at(0,9.31,0),V(17.02,.65,.9),ink)
	for i,glyph in {"ラ","ー","メ","ン"} do
		local x = (i-2.5)*2.65
		local panel = cf*at(x,5.51,5.4)
		local flap = part(root,"Noren",panel,V(2.58,2.89,.12),cloth)
		if ramen then
			local sign = Instance.new("SurfaceGui")
			sign.Face, sign.CanvasSize, sign.LightInfluence = Enum.NormalId.Back, Vector2.new(96,108), .25
			sign.Name, sign.MaxDistance, sign.Active = "Ramen", 180, false
			local text = Instance.new("TextLabel")
			text.Size, text.BackgroundTransparency = UDim2.fromScale(1,1), 1
			text.TextScaled, text.TextColor3, text.Text, text.Font = true, paper, glyph, Enum.Font.GothamBold
			text.Parent, sign.Parent = sign, flap
			part(root,"Bowl",cf*at(x,2.73,4.57),V(.95,.63,.95),paper,Enum.PartType.Ball)
		else
			part(root,"Diamond",panel*at(0,0,.08)*turn(0,0,math.pi/4),V(.98,.98,.1),gold)
			part(root,"Inlay",panel*at(0,0,.14)*turn(0,0,math.pi/4),V(.56,.56,.1),cloth)
		end
	end
end

-- A single inlaid border joins the seats on each side of the road. The
-- paving never reaches the next row, so even the outer seats have a safe
-- approach along the lighter strip immediately in front of their court.
local function court(root: Instance, cf: CFrame, first: Config.Pad, last: Config.Pad)
	local start, finish = first.Offset.X, last.Offset.X
	local span = math.abs(finish-start)
	local side = math.sign(start)
	local frame = cf*at(0,0,first.Offset.Z)
	local inlay = first.Color:Lerp(ink,.36)
	local function band(radius: number, top: number, tint: Color3)
		drum(root,frame*at(start,0,0),top-.1,.2,2*radius,tint)
		if span == 0 then return end
		drum(root,frame*at(finish,0,0),top-.1,.2,2*radius,tint)
		part(root,"Court",frame*at((start+finish)/2,top-.1,0),V(span,.2,2*radius),tint)
	end
	band(5,.012,color("AD7F57"))
	band(4.78,.024,inlay)
	band(4.46,.036,paper:Lerp(first.Color,.27))
	-- The arrows point to the two choices without stretching into the seals.
	for _,q in {-1,1} do
		part(root,"Turn",frame*at(side*6.17,-.049,q*.65)*turn(0,q*side*.73,0),V(2.04,.2,.47),inlay)
	end
	local count = math.ceil((math.abs(finish)-4)/5)
	local width = (math.abs(finish)-4)/count
	for i=1,count do
		local flag = frame*at(side*(7.92+(i-.5)*width),-.082,9)
		part(root,"Walkway",flag,V(width-.14,.2,3.62),if i%2==0 then color("EDCD9D") else color("EBC998"))
	end
end

local function paving(root: Instance, cf: CFrame)
	local length = Config.MaxZ-Config.MinZ
	local stone = {color("F6D9AD"),color("F0CFA0"),color("F4D4A6"),color("F9DDB0")}
	local count = math.ceil(length/4.5)
	local step = length/count
	for i=1,count do
		local z = Config.MinZ+(i-.5)*step
		local shift = if i%2==0 then 1.24 else -1.24
		for _,s in {-1,1} do
			local flag = cf*at(s*3.58+shift,-.078,z)
			part(root,"Flagstone",flag,V(7.03-s*shift*2,.2,step-.14),stone[(i+s)%#stone+1])
		end
	end
	for _,s in {-1,1} do
		local mid = cf*at(0,0,Config.MinZ+length/2)
		part(root,"Curb",mid*at(s*7.41,-.081,0),V(.49,.2,length),color("AA7957"))
		part(root,"Glaze",mid*at(s*7.82,-.08,0),V(.2,.2,length),paper)
		part(root,"Sidewalk",mid*at(s*(Config.MaxX-1.2),-.082,0),V(2.4,.2,length),color("EBC998"))
		for index,row in Config.Rows do
			if index%2 == 1 then
				-- Up the avenue, a double chevron between pairs of formats.
				for n=0,1 do
					local arrow = cf*at(s*1.03,-.058,row.Z+8+n*1.35)*turn(0,-s*.48,0)
					part(root,"Forward",arrow,V(2.52,.2,.44),if n==0 then color("B48255") else color("CA9D68"))
				end
			end
		end
	end
	local outer: {[string]: Config.Pad} = {}
	for _,pad in Config.Pads do
		local last = outer[pad.Wing]
		if not last or math.abs(pad.Offset.X) > math.abs(last.Offset.X) then outer[pad.Wing] = pad end
	end
	for wing,last in outer do court(root,cf,Config.Pads[wing],last) end
end

-- A tiled gate and two cloth banners at each end of the northern terrace.
local function gate(root: Instance, cf: CFrame, tint: Color3)
	for _,s in {-1,1} do
		local post = cf*at(6.06*s,0,0)
		drum(root,post,4.67,9.34,.94,clay)
		drum(root,post,.62,1.24,1.3,ink)
		drum(root,post,1.24,.23,1.32,gold)
		part(root,"Lintel support",post*at(0,9.54,0),V(1.74,.64,2.44),clay)
		part(root,"Streamer",post*at(-s*1.48,4.52,.17),V(1.75,5.31,.09),tint)
		part(root,"Crest",post*at(-s*1.48,5.03,.26)*turn(0,0,math.pi/4),V(1,1,.12),gold)
		lantern(root,post*at(s*1.93,6.18,.31),orange)
	end
	part(root,"Lintel",cf*at(0,7.35,0),V(17.09,.72,.71),clay)
	part(root,"Plaque",cf*at(0,8.34,.23),V(3,3.35,.53),gold)
	part(root,"Plaque face",cf*at(0,8.34,.55),V(2.67,3.04,.17),tint)
	part(root,"Crest",cf*at(0,8.34,.68)*turn(0,0,math.pi/4),V(1.23,1.23,.12),paper)
	for i=-1,1 do
		local tile = cf*at(i*6.33,10.32+math.abs(i)*.43,0)*turn(0,0,i*.135)
		part(root,"Vermilion",tile,V(6.6,.74,1.34),clay)
		part(root,"Copper cap",tile*at(0,.51,0),V(6.65,.39,1.92),ink)
	end
end

local function garden(root: Instance, cf: CFrame, cherry: boolean): Model
	local diameter = Config.GardenRadius*2
	drum(root,cf,.27,.54,diameter,color("8E705B"))
	drum(root,cf,.62,.2,diameter,plaster)
	drum(root,cf,.73,.22,diameter-.59,color("77924F"))
	local tree = Instance.new("Model")
	tree.Name = if cherry then "Cherry" else "Maple"
	Trees.draw(tree,"Cedar",cf*at(0,.76,0),9.4,3.5,false,.8,if cherry then color("FFABBE") else color("A2C653"))
	for i=0,4 do
		local bush = cf*turn(0,i*math.pi*2/5,0)*at(0,.98,2.22)
		Trees.crown(root,"Fern",bush,V(2.96,1.54,1.91),if i%2==0 then color("638244") else color("99AC48"))
	end
	tree.Parent = root
	return tree
end

local function lamp(root: Instance, cf: CFrame, s: number)
	drum(root,cf,.54,1.08,1.08,ink)
	part(root,"Lamp post",cf*at(0,2.91,0),V(.4,5.82,.4),cedar)
	part(root,"Bracket",cf*at(-s*.72,5.72,0),V(2.57,.31,.41),ink)
	lantern(root,cf*at(-s*1.46,4.79,0),orange)
end

local function hills(root: Instance, cf: CFrame, s: number)
	for i=0,10 do
		local x, z = s*(6.6+12.75*i), Config.MinZ-36+math.sin(i*2.1)*3
		local height = 27+math.sin(1.73*i+s)*6
		local cliff = cf*at(x,height/2-2,z)*turn(.08,i*.35,s*.1)
		part(root,"Bluff",cliff,V(19,height,21),color("927F6E"))
		part(root,"Sunlit shelf",cliff*at(0,height/2,0),V(18.9,2.3,20.98),color("C3A171"))
		Trees.crown(root,"Ridge",cf*at(x,height-1,z),V(21,9.8,18.5),color("789850"))
	end
	for i=0,math.ceil((Config.MaxZ-Config.MinZ+26)/15) do
		local z = Config.MinZ-21+i*15
		local height = 20+math.sin(i*2.31+s)*5
		local foot = cf*at(s*(79+i%2*3),0,z)
		part(root,"Foothill",foot*at(0,height*.5-1,0)*turn(0,i*.64,s*.13),V(18,height,17),color("927F6E"))
		Trees.crown(root,"Woodland",foot*at(0,height-1,0),V(23,10,18),color("66884C"))
		Trees.crown(root,"Woodland",foot*at(-s*8,7,1),V(11,16,14),color("547440"))
	end
end

local function district(root: Instance, cf: CFrame, s: number)
	local blue = s<0
	local tile = if blue then jade else clay
	local north = cf*at(0,0,Config.MinZ)
	shop(root,north*at(s*21.58,0,-8.48)*turn(0,-s*.17,0),blue)
	gate(root,north*at(s*40.6,0,-2.77),if blue then jade else lacquer)
	house(root,north*at(s*14.5,0,-20),16+s*2,if blue then slate else jade)
	house(root,north*at(s*28,0,-21)*turn(0,-s*.4,0),13-s*2,orange)
	house(root,north*at(s*39,0,-16),15.7,slate)
	house(root,north*at(s*54,0,-10.3)*turn(0,-s*.74,0),11.1,tile)
	Trees.draw(root,"Cedar",north*at(s*11.82,0,-3.78)*turn(0,s,0),12.5,4.53,false,.6,color("FFA7B5"))
	Trees.draw(root,"Forked",north*at(s*30.51,0,-5.53)*turn(0,s,0),16.5,6.3,false,.4)
	Trees.draw(root,"Cedar",north*at(s*50.12,0,-3.71)*turn(0,s*.1,0),10.9,4.7,false,.85)
	local roofs = {orange,slate,tile,if blue then clay else jade}
	for i=0,11 do
		local z = Config.MinZ+10+i*18
		local houseFrame = cf*at(s*(64+i%2),0,z)*turn(0,-s*(1.48+.17*math.sin(i)),0)
		if i==4 then
			shop(root,houseFrame,not blue)
		else
			house(root,houseFrame,12+3.2*math.sin(i*2.4+s),roofs[(i+s)%#roofs+1])
		end
		if i==11 then continue end
		local foot = cf*at(s*60.95,0,z+9)*turn(0,i-s,0)
		Trees.draw(root,"Cedar",foot,12.7,4.7,false,.85,if i%3==0 then color("FAA0B6") else nil)
		if i%2==0 then lamp(root,cf*at(s*56.78,0,z),s) end
	end
	for i=0,math.ceil((Config.MaxZ-Config.MinZ)/6) do
		local y = math.cos(i*1.77)*.26
		Trees.crown(root,"Hedge",north*at(s*58.5,y,i*6),V(4.26,2.82,7.5),
			if i%2==0 then color("789F46") else color("507A42"))
	end
end

type Obstacle = {
	at: Vector3, width: number, reach: number, faded: boolean,
	parts: {BasePart}, signs: {SurfaceGui},
}

local function obstacle(model: Model, offset: Vector3, width: number, reach: number): Obstacle
	local parts: {BasePart} = {}
	local signs: {SurfaceGui} = {}
	for _,item in model:GetDescendants() do
		if item:IsA("BasePart") then table.insert(parts,item)
		elseif item:IsA("SurfaceGui") then table.insert(signs,item) end
	end
	return {at=offset, width=width, reach=reach, faded=false, parts=parts, signs=signs}
end

function Village.build(parent: Instance, origin: Vector3)
	local root = Instance.new("Model")
	root.Name = "Konoha"
	local cf = at(origin)
	part(root,"Hillside",cf*at(0,-4,0),V(330,5,Config.MaxZ-Config.MinZ+160),color("637642"))
	paving(root,cf)
	residence(root,cf*at(0,0,Config.MinZ-13.2))
	for _,s in {-1,1} do
		hills(root,cf,s)
		district(root,cf,s)
	end
	local south = cf*at(0,0,Config.MaxZ+.87)
	part(root,"South rail",south*at(0,.72,0),V(114,.51,.61),beam)
	for i=-8,8 do
		part(root,"Rail post",south*at(i*6.9,.63,0),V(.78,1.26,.78),cedar)
		Trees.crown(root,"South hedge",south*at(i*7.1,.32,2.98),V(9,3.17,4.6),color("628946"))
	end
	local obstacles: {Obstacle} = {}
	for _,offset in Config.Gardens do
		local tree = garden(root,cf*at(offset),offset.Z>0 or offset.Z< -70)
		if math.abs(offset.X)<40 then
			local side = math.sign(offset.X)
			lamp(tree,cf*at(offset)*at(-side*2.48,.7,1.42),side)
		end
		table.insert(obstacles,obstacle(tree,offset,6,16))
	end
	for _,offset in Config.Stalls do
		local stall = Instance.new("Model")
		local frame = cf*at(offset)
		local ramen = (offset.X<0)==(offset.Z>Config.Spawn.Z-25)
		stall.Name = if ramen then "Ramen stand" else "Trading post"
		part(root,"Foundation",frame*at(0,-.045,0),V(10.4,.2,15.42),cedar)
		shop(stall,frame*turn(0,-math.sign(offset.X)*math.pi/2,0),ramen)
		table.insert(obstacles,obstacle(stall,offset,8.4,23))
		stall.Parent = root
	end
	root.Parent = parent

	-- Camera always faces north. Keep the planter rims and shop footprints
	-- visible while walking behind a tree or a roof.
	return function(position: Vector3)
		local point = position-origin
		for _,object in obstacles do
			local delta = point-object.at
			local blocked = math.abs(delta.X)<object.width and delta.Z<0 and delta.Z> -object.reach
			if object.faded ~= blocked then
				object.faded = blocked
				for _,piece in object.parts do piece.LocalTransparencyModifier = if blocked then .94 else 0 end
				for _,sign in object.signs do sign.Enabled = not blocked end
			end
		end
	end
end

return Village
