--!strict
-- The entire courtyard is local scenery. The server owns the walkable floor,
-- its boundaries and the two queues. Nothing here can intercept a tap or ray.
local Trees = require(game:GetService("ReplicatedStorage").Shared.ForestTrees)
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
	-- The sandy server floor shows between the stones. Keep a clear space
	-- around the seals and leave the centre of the square visually quiet.
	local stone = {color("EACC99"),color("E5C18F"),color("ECCA97"),color("EFCF9C")}
	local function flag(frame: CFrame, width: number, depth: number, index: number)
		part(root,"Flagstone",frame*at(0,-.079,0),V(width,.2,depth),stone[index%#stone+1])
	end
	for i=0,7 do
		for j=-1,1 do
			local width = if j==0 then 3.67 else 2.84
			flag(cf*at(j*3.37,0,11.26+i*1.78),width,1.68,i+j)
		end
	end
	for _,s in {-1,1} do
		for i=0,4 do
			flag(cf*at(s*(3.78+1.19*i),0,8.49-1.2*i)*turn(0,-s*.78,0),3.58,1.55,i)
		end
		for i=0,11 do
			flag(cf*at(s*25.24,0,-14.35+3.27*i),2.62,3.11,i)
		end
		part(root,"Curb",cf*at(s*23.53,-.086,3.65),V(.32,.2,39.15),color("B68C63"))
	end
	for i=0,7 do flag(cf*at(0,0,-15.49+1.84*i),6.3,1.72,i) end
end

function Village.build(parent: Instance, origin: Vector3)
	local root = Instance.new("Model")
	root.Name = "Konoha"
	local cf = at(origin)
	paving(root,cf)
	residence(root,cf*at(0,0,-29.1))
	for _,s in {-1,1} do
		shop(root,cf*at(s*20.46,0,-24.25)*turn(0,-s*.19,0),s<0)
		house(root,cf*at(s*14.5,0,-36),16+s*2,if s<0 then slate else jade)
		house(root,cf*at(s*30,0,-31)*turn(0,-s*.42,0),14-s*2,orange)
		house(root,cf*at(s*34.57,0,-7)*turn(0,-s*1.2,0),11.72,if s<0 then clay else jade)
		house(root,cf*at(s*34.9,0,13)*turn(0,-s*1.58,0),9.19,slate)
		-- Frame the walkable boundary with the game's forest models. The two
		-- trees closest to the camera stay low to keep the avatars in view.
		Trees.draw(root,"Cedar",cf*at(s*11.64,0,-19.2)*turn(0,s,0),11.5,4.35,false,.6,color("FFA7B5"))
		Trees.draw(root,"Forked",cf*at(s*30.52,0,-16)*turn(0,s,0),15.4,6.03,false,.4)
		Trees.draw(root,"Cedar",cf*at(s*31.29,0,3.36)*turn(0,-s,0),12,4.4,false,.8)
		Trees.draw(root,"Cedar",cf*at(s*30.53,0,22.1),8.3,3.12,false,.5,color("F099AA"))
		for i=0,6 do
			local x, z = s*(5.4+10.23*i), -51+math.sin(i*2.1)*3
			local height = 23+math.sin(1.73*i+s)*5
			local cliff = cf*at(x,height/2-2,z)*turn(.08,i*.35,s*.1)
			part(root,"Bluff",cliff,V(14,height,16),color("927F6E"))
			part(root,"Sunlit shelf",cliff*at(0,height/2,0),V(13.9,1.7,15.98),color("C3A171"))
			Trees.crown(root,"Ridge",cf*at(x,height-1,z),V(17,7.8,14.5),color("789850"))
		end
		-- Close the corners of the valley on wide screens and at the
		-- outermost camera position, beyond the roofs of the shops.
		for i=0,5 do
			local z = -36+i*10
			local height = 16+math.sin(i*2.31+s)*4
			local foot = cf*at(s*(49+i%2*3),0,z)
			part(root,"Foothill",foot*at(0,height*.5-1,0)*turn(0,i*.64,s*.13),V(18,height,16),color("927F6E"))
			Trees.crown(root,"Woodland",foot*at(0,height-1,0),V(23,10,18),color("66884C"))
			Trees.crown(root,"Woodland",foot*at(-s*8,7,1),V(10,14,13),color("547440"))
		end
		for i=0,11 do
			local y = math.cos(i*1.77)*.26
			Trees.crown(root,"Hedge",cf*at(s*29.4,y,-18+i*3.72)*turn(0,i,0),V(4.22,2.82,5.6),
				if i%2==0 then color("789F46") else color("507A42"))
		end
		for i=0,2 do
			local lamp = cf*at(s*27.59,0,-12.6+i*15.5)
			part(root,"Lamp post",lamp*at(0,2.91,0),V(.4,5.82,.4),cedar)
			part(root,"Bracket",lamp*at(-s*.72,5.72,0),V(2.57,.31,.41),ink)
			lantern(root,lamp*at(-s*1.46,4.79,0),orange)
		end
	end
	part(root,"South rail",cf*at(0,.72,23.91),V(56,.51,.61),beam)
	for i=-4,4 do part(root,"Rail post",cf*at(i*6.9,.63,23.91),V(.78,1.26,.78),cedar) end
	root.Parent = parent
end

return Village
