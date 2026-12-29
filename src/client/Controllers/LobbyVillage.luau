--!strict
-- The entire courtyard is local scenery. The server owns the walkable floor,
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

local function paving(root: Instance, cf: CFrame)
	-- A continuous light stone street separates the two formats. Cross
	-- streets run in the gaps, so following them never triggers a queue.
	local stone = {color("EACC99"),color("E5C18F"),color("ECCA97"),color("EFCF9C")}
	local function flag(frame: CFrame, width: number, depth: number, index: number)
		part(root,"Flagstone",frame*at(0,-.079,0),V(width,.2,depth),stone[index%#stone+1])
	end
	for i=0,24 do
		local z = -41.28+i*3.44
		local shift = if i%2==0 then .93 else -.93
		flag(cf*at(-2.95+shift,0,z),5.72+shift*2,3.31,i)
		flag(cf*at(2.95+shift,0,z),5.72-shift*2,3.31,i+1)
	end
	for _,s in {-1,1} do
		local inlay = if s<0 then color("689887") else color("CA7745")
		for _,x in {6.17,53.1} do
			part(root,"Curb",cf*at(s*x,-.082,0),V(.52,.2,86),color("B88A62"))
			part(root,"Glaze",cf*at(s*(x+.46),-.083,0),V(.17,.2,86),inlay)
		end
		for i=0,21 do flag(cf*at(54.88*s,0,-41+i*3.9),2.08,3.78,i) end
		for _,z in {-18,2,22} do
			for i=0,8 do
				flag(cf*at(s*(8.95+i*4.25),0,z),4.08,3.85,i)
			end
			-- Subtle stone chevrons point along the walkable branch.
			for _,q in {-1,1} do
				part(root,"Arrow",cf*at(s*8.92,-.065,z+q*.6)*turn(0,q*s*.77,0),V(1.9,.2,.36),inlay)
			end
		end
	end
	-- A different paving colour beneath each group, with the intervening
	-- strips of hard-packed earth left unobstructed.
	for _,pad in Config.Pads do
		local underlay = cf*at(pad.Offset)
		drum(root,underlay,-.09,.2,15.68,if pad.Training then color("C19865") else color("CEAA78"))
		drum(root,underlay,-.075,.2,15.19,if pad.Mode == "SingleLane" then color("D8BE91") else color("EDBE83"))
		for j=0,3 do
			local corner = underlay*turn(0,math.pi*j/2,0)*at(0,-.061,6.63)
			part(root,"Stone inlay",corner*turn(0,math.pi/4,0),V(.89,.2,.89),color("B89367"))
		end
	end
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

local function garden(root: Instance, cf: CFrame, cherry: boolean): {BasePart}
	local diameter = Config.GardenRadius*2
	drum(root,cf,.27,.54,diameter,color("8E705B"))
	drum(root,cf,.62,.2,diameter,plaster)
	drum(root,cf,.73,.22,diameter-.59,color("77924F"))
	local tree = Instance.new("Model")
	tree.Name = if cherry then "Cherry" else "Maple"
	Trees.draw(tree,"Cedar",cf*at(0,.76,0),9.4,3.5,false,.8,if cherry then color("FFABBE") else color("A2C653"))
	for i=0,6 do
		local bush = cf*turn(0,i*math.pi*2/7,0)*at(0,.98,2.24)
		Trees.crown(root,"Fern",bush,V(2.4,1.54,1.82),if i%2==0 then color("638244") else color("99AC48"))
	end
	tree.Parent = root
	local parts: {BasePart} = {}
	for _,child in tree:GetChildren() do
		if child:IsA("BasePart") then table.insert(parts,child) end
	end
	return parts
end

local function hills(root: Instance, cf: CFrame, s: number)
	for i=0,10 do
		local x, z = s*(6.6+12.75*i), -79+math.sin(i*2.1)*3
		local height = 27+math.sin(1.73*i+s)*6
		local cliff = cf*at(x,height/2-2,z)*turn(.08,i*.35,s*.1)
		part(root,"Bluff",cliff,V(19,height,21),color("927F6E"))
		part(root,"Sunlit shelf",cliff*at(0,height/2,0),V(18.9,2.3,20.98),color("C3A171"))
		Trees.crown(root,"Ridge",cf*at(x,height-1,z),V(21,9.8,18.5),color("789850"))
	end
	for i=0,10 do
		local z = -65+i*11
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
	shop(root,cf*at(s*21.58,0,-51.48)*turn(0,-s*.17,0),blue)
	gate(root,cf*at(s*40.6,0,-45.77),if blue then jade else lacquer)
	house(root,cf*at(s*14.5,0,-63),16+s*2,if blue then slate else jade)
	house(root,cf*at(s*28,0,-64)*turn(0,-s*.4,0),13-s*2,orange)
	house(root,cf*at(s*39,0,-59),15.7,slate)
	house(root,cf*at(s*54,0,-53.3)*turn(0,-s*.74,0),11.1,tile)
	house(root,cf*at(s*64,0,-37)*turn(0,-s*1.4,0),12.3,orange)
	house(root,cf*at(s*64,0,-19)*turn(0,-s*1.56,0),15.7,if blue then clay else jade)
	shop(root,cf*at(s*64,0,0)*turn(0,-s*1.47,0),not blue)
	house(root,cf*at(s*64,0,19)*turn(0,-s*1.74,0),10.5,slate)
	house(root,cf*at(s*63.6,0,38)*turn(0,-s*1.79,0),9.19,tile)
	Trees.draw(root,"Cedar",cf*at(s*11.82,0,-46.78)*turn(0,s,0),12.5,4.53,false,.6,color("FFA7B5"))
	Trees.draw(root,"Forked",cf*at(s*30.51,0,-48.53)*turn(0,s,0),16.5,6.3,false,.4)
	Trees.draw(root,"Cedar",cf*at(s*50.12,0,-46.71)*turn(0,s*.1,0),10.9,4.7,false,.85)
	for i=0,3 do
		local foot = cf*at(s*60.62,0,-28+i*18.9)*turn(0,i-s,0)
		Trees.draw(root,"Cedar",foot,12.7,4.7,false,.85,if i%2==0 then color("FAA0B6") else nil)
	end
	for i=0,22 do
		local y = math.cos(i*1.77)*.26
		Trees.crown(root,"Hedge",cf*at(s*58.5,y,-42+i*3.83)*turn(0,i,0),V(4.26,2.82,5.6),
			if i%2==0 then color("789F46") else color("507A42"))
	end
	for i=0,4 do
		local lamp = cf*at(s*56.78,0,-37+i*18.5)
		part(root,"Lamp post",lamp*at(0,2.91,0),V(.4,5.82,.4),cedar)
		part(root,"Bracket",lamp*at(-s*.72,5.72,0),V(2.57,.31,.41),ink)
		lantern(root,lamp*at(-s*1.46,4.79,0),orange)
	end
end

function Village.build(parent: Instance, origin: Vector3)
	local root = Instance.new("Model")
	root.Name = "Konoha"
	local cf = at(origin)
	part(root,"Hillside",cf*at(0,-4,0),V(330,5,275),color("637642"))
	paving(root,cf)
	residence(root,cf*at(0,0,-56.2))
	for _,s in {-1,1} do
		hills(root,cf,s)
		district(root,cf,s)
	end
	part(root,"South rail",cf*at(0,.72,43.87),V(114,.51,.61),beam)
	for i=-8,8 do
		part(root,"Rail post",cf*at(i*6.9,.63,43.87),V(.78,1.26,.78),cedar)
		Trees.crown(root,"South hedge",cf*at(i*7.1,.32,46.85),V(9,3.17,4.6),color("628946"))
	end
	local groves: {{BasePart}} = {}
	for i,offset in Config.Gardens do
		groves[i] = garden(root,cf*at(offset),offset.Z>0)
	end
	root.Parent = parent

	-- The moving camera looks along -Z. Fade only nearby crowns between
	-- it and the player, never the stone curb of the physical obstacle.
	local faded: {[number]: boolean} = {}
	return function(position: Vector3)
		for i,offset in Config.Gardens do
			local delta = position-origin-offset
			local blocked = math.abs(delta.X)<5.9 and delta.Z<0 and delta.Z>-15.5
			if faded[i] ~= blocked then
				faded[i] = blocked
				for _,piece in groves[i] do piece.LocalTransparencyModifier = if blocked then .79 else 0 end
			end
		end
	end
end

return Village
