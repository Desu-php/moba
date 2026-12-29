--!strict
-- Pixel adaptation of our OrangeNinja-R15 costume and the first tile of the draft atlas.
-- Pool five treetops, rotate them through the viewport and move whole layers only.
local Game = require(game:GetService("ReplicatedStorage").Shared.Game.TreeRun)
local View = {}
local xy = UDim2.fromOffset
local function block(parent: Instance, x: number, y: number, w: number, h: number, c: string?): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.Position, frame.Size = xy(x,y),xy(w,h)
	if c then frame.BackgroundColor3 = Color3.fromHex(c) else frame.BackgroundTransparency = 1 end
	frame.Parent = parent
	return frame
end
local function sprite(parent: Instance, x: number, y: number, rows: {string}, colors: {[string]: string}, px: number)
	local group = block(parent,x,y,0,0)
	for j,line in rows do
		local i = 1
		while i <= #line do
			local char = string.sub(line,i,i)
			local stop = i+1
			while string.sub(line,stop,stop) == char do stop+=1 end
			if colors[char] then block(group,(i-1)*px,(j-1)*px,(stop-i)*px,px,colors[char]) end
			i=stop
		end
	end
	return group
end
local costume = {
	k="19192D", n="313052", o="F87317", d="BE3D15", g="E69213", y="FFDB27", h="FFF894",
	s="FFA95B", f="FFD28D", w="F5FFFF", a="6CDAF0", r="CD2737", b="7E829F",
}
local function runner(scene: Frame)
	local pose = block(scene,Game.x,159,0,0)
	local legs = {}
	for i,lines in {
		{"....kddkook","...kook.kook","koook....kook","knnk.....knnk",".........kkkkk"},
		{".....kdooook",".....kddkkok","......kokkk","......knk","......kkkk"},
		{".....kddoook","....kookkddk","..koook..kk","..knnk..koook","..kkk....knnk"},
		{".....koooook","...koook..kk","...knkk.koook","....kk..knnk",".........kk"},
	} do table.insert(legs,sprite(pose,-17,-10,lines,costume,2)) end
	local coat = sprite(pose,-18,-37,{
		".........y..y",
		".......gyhyyhy.y",
		".....y.yyhhyyhy",
		"......yyhyyyyhyy",
		".....gyyygyyyyygy",
		"......gkkkkkbwbk",
		"....kkknknnbbkbk",
		"......gysffskwf",
		".......gsfffaaf",
		"........kkfsksff",
		"......kknnkkffk",
		".kkknnnkrknnok",
		"sfknnkkknnnok",
		".kkk.koooook",
		".....kdddddk",
	},costume,2)
	local strings = sprite(pose,-24,-26,{"kkkkkkk",".....kk","..kkkk"},costume,2)
	return function(s: Game.State,t: number)
		local frame = if not s.ground then 4 else if s.started then 1+math.floor(t*12)%3 else 2
		for i,leg in legs do leg.Visible = frame==i end
		pose.Position = xy(Game.x,math.floor(s.y+.5))
		coat.Position = xy(-18,-37+(if frame==2 then 1 else 0))
		strings.Position = xy(-24,-26+math.floor(math.sin(19*t)+.5))
	end
end

local function pine(root: Frame,x: number,y: number,scale: number,shade: string)
	block(root,x-scale,y-9*scale,2*scale,10*scale,shade)
	for i=1,4 do
		block(root,x-i*scale,y-(12-2*i)*scale,2*i*scale,scale*3,shade)
	end
end

local function ridge(root: Frame,base: number,shade: string,seed: number)
	local layer = block(root,0,0,0,0)
	for i=0,39 do
		local x=i*16
		local y=math.floor(base+12*math.sin(i*.63+seed)+7*math.sin(i*1.5))
		block(layer,x,y,16,220-y,shade)
		pine(layer,x+7,y,1+(i+seed)%3,shade)
	end
	return layer
end

local function branch(scene: Frame)
	local root=block(scene,0,0,0,0)
	block(root,54,7,42,93,"171932")
	block(root,58,7,34,93,"472545")
	block(root,58,20,5,75,"804048")
	block(root,74,36,6,49,"2C203F")
	for i=0,5 do
		block(root,26+5*i,12+4*i,13,8,"35203F")
		block(root,110-5*i,12+4*i,15,8,"211A39")
	end
	local canopy=block(root,0,0,148,24)
	block(canopy,0,3,1,1,"162C43").Size = UDim2.new(1,0,0,15)
	block(canopy,6,7,1,1,"17364A").Size = UDim2.new(1,-12,0,15)
	block(canopy,0,2,1,1,"187067").Size = UDim2.new(1,0,0,7)
	block(canopy,1,0,1,1,"9FD756").Size = UDim2.new(1,-2,0,3)
	for i=0,11 do
		block(root,i*12+2,3,7,3+(i%4)*2,"47AD63")
		block(root,i*12+5,12,7,5+(i%3)*4,"175054")
		if i%2 == 0 then block(root,i*12+7,-2,3,3,"CBEE72") end
	end
	local blades = sprite(root,62,-17,{
		".......k....","......kwk...",".....kwk....","kkk..kwk....",".kwkkrrkkkkk","..kskrwrrswk",
		"...kkrrkkk..","....kbk.kkk.","....kwk...kk","...kwk......","....k.......",
	},{k="341936",r="DF2644",w="FFFADA",s="C7C9DD",b="8B94B0"},2)
	return function(i: number, distance: number)
		local x,length,y,trap = Game.platform(i)
		root.Position = xy(math.floor(x-distance+.5),y)
		canopy.Size = xy(length,24)
		blades.Visible = trap ~= nil
	end
end

function View.new(scene: Frame)
	scene.ClipsDescendants = true
	local sky = block(scene,0,0,480,216,"FFFFFF")
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0,Color3.fromHex("394682")),
		ColorSequenceKeypoint.new(.26,Color3.fromHex("BC6892")),
		ColorSequenceKeypoint.new(.56,Color3.fromHex("FFA772")),
		ColorSequenceKeypoint.new(1,Color3.fromHex("FFD296")),
	})
	gradient.Parent = sky
	for i=1,25 do block(scene,i*173%471,i*37%50+5,1+i%2,1+i%2,"FFECC9") end
	for i=0,13 do
		local half = math.floor(math.sqrt(35*35-((i-6.5)*5)^2))
		block(scene,348-half,25+i*5,2*half,5,"FFEEA1")
	end
	for _,p in {{16,59},{97,31},{290,72},{364,47},{216,54}} do
		block(scene,p[1],p[2],77,3,"F7A88C")
		block(scene,p[1]+12,p[2]-3,44,3,"F7A88C")
		block(scene,p[1]+25,p[2]-6,20,3,"F7A88C")
	end
	-- Distant temple on a stepped, hazy ridge.
	for i=0,32 do
		local y=math.floor(106+math.sin(i*.5)*13+math.cos(i*.84)*11)
		block(scene,i*15,y,15,216-y,"915580")
	end
	for _,x in {71,285,413} do
		block(scene,x,45,2,70,"884774")
		for i=1,3 do
			local y=43+13*i
			block(scene,x-9-i,y,20+2*i,30,"884774")
			block(scene,x-11-i*2,y-3,24+i*4,5,"884774")
			block(scene,x-6-i,y-6,14+i*2,4,"884774")
			block(scene,x-4,y-9,10,4,"884774")
			for j=-1,1 do block(scene,x+j*6,y+3,3,4,"F8AE80") end
		end
	end
	local far=ridge(scene,122,"58456D",2)
	local near=ridge(scene,154,"293554",0)
	local trees = {}
	for _=1,5 do table.insert(trees,branch(scene)) end
	local animate = runner(scene)
	local leaves = {}
	for i=1,11 do
		local leaf = block(scene,0,0,3+i%3,2,if i%2 == 0 then "ED7791" else "FFE073")
		leaf.Rotation = if i%2==0 then 24 else -23
		table.insert(leaves,leaf)
	end
	return function(s: Game.State,t: number)
		far.Position=xy(-math.floor(s.distance*.08%144),0)
		near.Position=xy(-math.floor(s.distance*.26%144),0)
		local first = math.max(0,math.floor(s.distance/Game.stride)-1)
		for i,draw in trees do draw(first+i-1,s.distance) end
		animate(s,t)
		for i,leaf in leaves do
			leaf.Position=xy(math.floor((i*53-t*(10+i)-s.distance*.64)%488)-4,math.floor((i*29+t*13+math.sin(t+i)*6)%200))
		end
	end
end
return table.freeze(View)
