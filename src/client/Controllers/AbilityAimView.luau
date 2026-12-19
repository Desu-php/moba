--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Ink = require(script.Parent.AimGuide)
local Shapes = require(Shared.Abilities.AimShapes)
local Fire = require(Shared.Abilities.SasukeFireRules)
local Katon = require(Shared.Abilities.MadaraKaton)
local Raiden = require(Shared.Abilities.KakashiRaiden)
local Guy = require(Shared.Abilities.GuyDefinitions)
local Units = require(Shared.Abilities.WorldUnits)
local View = {}
local draw = Ink.new("LocalAbilityAim")
local NpcViews = require(script.Parent.NpcViews)
local outline = Instance.new("Highlight")
outline.DepthMode = Enum.HighlightDepthMode.Occluded
outline.FillTransparency = .83
outline.Parent = draw.layer
local flat = Vector3.new(1,0,1)
local water = Color3.fromRGB(85,202,255)
local flame = Color3.fromRGB(255,168,71)
local rangeInk = Color3.fromRGB(145,221,238)

function View.clear()
	draw.hide()
	outline.Enabled = false
	outline.Adornee = nil
end

-- Precompute the silhouette of the actual overlapping fire pulses once.
local function contour(id: string): {Vector2}
	local zones: {Vector3} = {}
	local first,last = 0,0
	if id=="GreatFireFront" or id=="GreatFireLine" then
		local front = id=="GreatFireFront"
		for i=1,if front then 4 else 3 do
			local x,y,r = Katon.zone(front,Katon.ChannelTicks,i)
			table.insert(zones,Vector3.new(x,y,r))
		end
	else
		for _,circle in Fire.BreathCircles do table.insert(zones,Vector3.new(circle[1],0,circle[2])) end
	end
	for _,z in zones do
		first = math.min(first,z.X-z.Z)
		last = math.max(last,z.X+z.Z)
	end
	local result: {Vector2} = {}
	for i=0,24 do
		local x = first+(last-first)*(.5-.5*math.cos(math.pi*i/24))
		local width = 0
		for _,z in zones do
			local square = z.Z*z.Z-(x-z.X)^2
			if square >= 0 then width = math.max(width, math.abs(z.Y)+math.sqrt(square)) end
		end
		table.insert(result,Vector2.new(Units.toStuds(x),Units.toStuds(width)))
	end
	return result
end
local fire = contour("SasukeFireball")
local fronts: {[string]: {Vector2}} = {GreatFireFront=contour("GreatFireFront"),GreatFireLine=contour("GreatFireLine")}

-- Point-cast chains bend toward the centre by 4 degrees per tick. Draw the
-- extreme paths only. The random shots inside are resolved on the server.
local function chainEdge(degrees: number): {Vector2}
	local points = {Vector2.zero}
	for tick=1,30 do
		local angle = math.rad(math.max(0,degrees-4*(tick-1)))
		points[tick+1] = points[tick]+Vector2.new(math.cos(angle),math.sin(angle))*Units.toStuds(40)
	end
	return points
end
local chainEdges = {chainEdge(30),chainEdge(80)}

local function ribbon(a: Vector3, b: Vector3, dir: Vector3, r: number, color: Color3, endRadius: number?)
	local side = dir:Cross(Vector3.yAxis)
	local tail = endRadius or r
	draw.line(a,b,2*math.min(r,tail),color,.91)
	for sign=-1,1,2 do
		draw.line(a+side*r*sign,b+side*tail*sign,.19,color,.17)
	end
	draw.arc(a,-dir,r,math.pi*.5,.19,color,.29)
	draw.arc(b,dir,tail,math.pi*.5,.19,color,.17)
end

local function arrow(a: Vector3, b: Vector3, color: Color3)
	local delta = (b-a)*flat
	if delta.Magnitude < 1.8 then return end
	local dir = delta.Unit
	local length = delta.Magnitude
	local size = math.clamp(length*.15,.9,2.7)
	local start = a+dir*math.min(1.65,length*.3)
	local tip = b-dir*.25
	draw.line(start,tip-dir*size*.7,.35,Color3.fromRGB(19,48,56),.36)
	draw.line(start+Vector3.yAxis*.03,tip-dir*size*.7+Vector3.yAxis*.03,.16,color,.05)
	draw.tip(tip,dir,size,color)
	-- A second flight near the caster stays visible when the end is off screen.
	if length>15 then draw.tip(a+dir*math.min(length*.48,10),dir,1.8,color) end
end

function View.render(id: string, origin: Vector3, point: Vector3?, range: number, radius: number,
		target: Model?, valid: boolean, terrain: RaycastParams, root: BasePart)
	draw.begin()
	local fan = Shapes.fan(id)
	local lane = Shapes.lane(id)
	local breath = Shapes.breath(id)
	local color = if not valid then Ink.blocked
		elseif breath or id=="ObitoRanbu" or id=="DragonFlames" or id=="PhoenixFlowers" or id=="ItachiPhoenix" or id=="ItachiJump" then flame
		elseif id=="ZabuzaWave" or id=="ZabuzaDragon" or id=="KakashiWaterWall" then water else Ink.chakra
	local accent = if valid then Ink.paper else color
	outline.Adornee = if target then NpcViews.get(target) else nil
	outline.Enabled = target ~= nil
	outline.FillColor, outline.OutlineColor = color, color
	draw.disc(origin,1.6,Ink.chakra,1)
	if not Shapes.directional(id) then draw.disc(origin,range,rangeInk,.975,true) end
	if not point then draw.finish(); return end
	local delta = (point-origin)*flat
	local dir = if delta.Magnitude > .01 then delta.Unit else Vector3.zAxis
	local side = dir:Cross(Vector3.yAxis)
	local finish = point
	local width = math.clamp(range*.005,.16,.27)
	if id=="ObitoChains" and not target and valid then
		for _,path in chainEdges do
			for sign=-1,1,2 do
				local prev = origin
				for i=3,#path,2 do
					local offset = path[i]
					local p = origin + dir*offset.X + side*(offset.Y*sign)
					draw.line(prev,p,.18,color,.18)
					prev = p
				end
			end
		end
		finish = origin + dir*chainEdges[1][31].X
	elseif breath then
		local points = fronts[id] or fire
		for sign=-1,1,2 do
			local prev: Vector3? = nil
			for _,v in points do
				local p = origin+dir*v.X+side*v.Y*sign
				if prev then draw.line(prev,p,width,color,.12) end
				prev=p
			end
		end
		local endPoint = points[#points]
		finish = origin+dir*endPoint.X
		if endPoint.Y>0 then draw.line(finish-side*endPoint.Y,finish+side*endPoint.Y,width,color,.12) end
	elseif fan then
		finish = origin+dir*fan.length
		draw.arc(origin,dir,fan.length,fan.halfAngle,width,color,.16)
		for sign=-1,1,2 do
			local edge = dir*math.cos(fan.halfAngle)+side*(sign*math.sin(fan.halfAngle))
			draw.line(origin+edge*1.6,origin+edge*fan.length,width,color,.07)
		end
	elseif lane then
		local a = origin+dir*lane.start
		finish = origin+dir*lane.finish
		if id=="Enton" and root.Parent and ((root.Parent:GetAttribute("SusanooForm") or 0) :: number)>=2 then
			a = origin+dir*Units.toStuds(60)
			finish = a+dir*math.min(Units.toStuds(1550),(point-a).Magnitude+Units.toStuds(550))
		end
		if id=="ObitoWoodSpear" or id=="Enton" then
			local wall = workspace:Raycast(root.Position,finish-origin,terrain)
			if wall then finish=origin+dir*wall.Distance end
		end
		ribbon(a,finish,dir,lane.radius,color)
	elseif id=="KakashiRaiden" then
		local a = origin+side*Raiden.separation(0)*.5
		local n = Raiden.ticks-1
		finish = a+dir*Raiden.forward(n)
		ribbon(a,finish,dir,Raiden.separation(0),color,Raiden.separation(n))
	elseif id=="NejiPalm" then
		finish = origin+dir*Units.toStuds(85)
		draw.disc(finish,radius,color,.89)
	else
		local outer = Shapes.outerRadius(id)
		if id=="KakashiEarthWall" or id=="KakashiWaterWall" then
			draw.line(point-side*12,point+side*12,1.5,color,.34)
			draw.line(point-side*12,point+side*12,.2,accent,.06)
		elseif id=="GuyTiger" then
			ribbon(origin,point,dir,Units.toStuds(Guy.Tiger.travelRadius),color)
			outer=radius
			radius=Units.toStuds(Guy.Tiger.startRadius)
		elseif id=="ChoOdama" then
			finish=point+dir*Units.toStuds(100)
			radius=Units.toStuds(450)
		elseif id=="ChidoriSenbon" then
			for sign=-1,1,2 do draw.line(origin+side*(6*sign),point,.16,color,.18) end
		elseif id=="RasenshurikenThrow" then
			radius=Units.toStuds(300)
		end
		if outer>0 then draw.disc(finish,outer,color,1,true) end
		if radius>0 then draw.disc(finish,radius,color,.88) end
		-- Small seal marks the exact landing point even inside a large circle.
		if radius==0 or radius>4 then draw.disc(point,if target then 2.1 else 1.6,color,.78) end
		if not valid then
			for sign=-1,1,2 do
				local cross = (dir+side*sign)*1.4
				draw.line(point-cross,point+cross,.27,color,0)
			end
		end
		finish=point-dir*math.min(2,delta.Magnitude*.28)
	end
	arrow(origin,finish,accent)
	draw.finish()
end
return View
