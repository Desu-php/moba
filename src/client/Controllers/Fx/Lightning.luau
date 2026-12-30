--!strict
-- Lightning element: a jagged burst with ground arcs, sparks and round smoke.
local Core = require(script.Parent.Core)

local KirinMesh = require(script.Parent.KirinMesh)
local Lightning = {}
Lightning.Required = 13 -- the flash and the first three bolts keep the burst readable

local WHITE = Color3.fromRGB(244, 252, 255)
local PALE = Color3.fromRGB(150, 222, 255)
local DEEP = Color3.fromRGB(70, 140, 255)
local SMOKE = Color3.fromRGB(196, 208, 224)
local BOLTS, SEGMENTS, ARCS, PUFFS = 9, 4, 7, 9

local function noise(i: number, salt: number): number
	return math.abs(math.sin(i * 12.9898 + salt * 78.233) * 43758.5453) % 1
end

local function paint(part: BasePart, shape: Enum.PartType, color: Color3, material: Enum.Material, frame: CFrame, size: Vector3, transparency: number)
	(part :: Part).Shape = shape
	part.Color, part.Material, part.Size, part.CFrame, part.Transparency = color, material, size, frame, transparency
end
local axis = CFrame.Angles(0, math.pi / 2, 0)
local boltNames: {string} = {}
local arcNames: {string} = {}
for i = 1, BOLTS do
	for s = 1, SEGMENTS do table.insert(boltNames, "Bolt" .. i .. "_" .. s) end
end
for i = 1, ARCS do
	for s = 1, 3 do table.insert(arcNames, "Arc" .. i .. "_" .. s) end
end
local function stroke(part: BasePart?, a: Vector3, b: Vector3, thick: number, color: Color3, transparency: number)
	if not part then return end
	if (b-a).Magnitude < .02 then part.Transparency=1; return end
	paint(part, Enum.PartType.Cylinder, color, Enum.Material.Neon,
		CFrame.lookAt((a + b) / 2, b) * axis,
		Vector3.new((b - a).Magnitude, thick, thick), transparency)
end

-- `centre` is the caster's torso; `power` scales the reach (a discharge is stronger than a cast).
function Lightning.burst(owner: Instance, centre: Vector3, power: number, at: number)
	local drawn = -1
	local duration = .5 + .1 * power
	Core.play(owner, at, duration, function(age: number, scope: Core.Scope)
		if not Core.visible(centre, 8 * power) then return end
		local k = age / duration
		local out = math.clamp((k - .55) / .45, 0, 1)
		local reach = power * 4.2 * (1 - (1 - math.min(1, age / .12)) ^ 3)
		local tick = math.floor(age * 22) -- the bolts jump to a new zigzag
		local flash = scope:part("Flash")
		if flash then
			local grow = math.min(1, age / .07)
			paint(flash, Enum.PartType.Ball, WHITE, Enum.Material.Neon, CFrame.new(centre),
				Vector3.one * (1 + 3 * power * grow * (1 - math.min(1, age / .22))), math.min(1, .15 + age / .2))
		end
		local floor = centre - Vector3.new(0, 2.75, 0)
		-- Full reach and no fade: between two zigzags the arcs are
		-- identical. Retry refused decorations when the budget frees up.
		local stable = age >= .12 and out == 0
		if not stable or tick ~= drawn then
			local complete = true
			for i = 1, BOLTS do
				local angle = i * 2.39996 + tick * .7
				local tilt = -.35 + 1.1 * noise(i, 1)
				local heading = Vector3.new(math.cos(angle) * math.cos(tilt), math.sin(tilt), math.sin(angle) * math.cos(tilt))
				local previous = centre
				for s = 1, SEGMENTS do
					local jag = Vector3.new(noise(i + s, tick + 2) - .5, noise(i + s, tick + 3) - .5, noise(i + s, tick + 4) - .5)
					local point = centre + heading * (reach * s / SEGMENTS) + jag * (1.5 * power)
					local part = scope:part(boltNames[(i-1)*SEGMENTS+s], i > 3)
					if not part then complete = false end
					stroke(part, previous, point, (.34 - .06 * s) * (1 - out),
						if s == 1 then WHITE elseif s < SEGMENTS then PALE else DEEP, out)
					previous = point
				end
			end
			for i = 1, ARCS do
				local angle = i / ARCS * math.pi * 2 + noise(i, 5)
				local previous = floor
				for s = 1, 3 do
					local turn = angle + (noise(i + s, tick + 6) - .5) * 1.1
					local point = floor + Vector3.new(math.cos(turn), 0, math.sin(turn)) * (reach * 1.15 * s / 3)
					local part = scope:part(arcNames[(i-1)*3+s], true)
					if not part then complete = false end
					stroke(part, previous, point, .18 * (1 - out), if s == 3 then DEEP else PALE, out)
					previous = point
				end
			end
			drawn = if stable and complete then tick else -1
		end
		for i = 1, 14 do
			local part = scope:part("Spark" .. i, true)
			if part then
				local angle = i * 2.39996
				local far = power * (1.5 + 5 * k * (.6 + .4 * noise(i, 7)))
				local rise = 3.5 * k * noise(i, 8) - 4 * k * k
				paint(part, Enum.PartType.Ball, if i % 3 == 0 then WHITE else PALE, Enum.Material.Neon,
					CFrame.new(centre + Vector3.new(math.cos(angle) * far, rise, math.sin(angle) * far)),
					Vector3.one * (.34 * (1 - k)), out)
			end
		end
		for i = 1, PUFFS do
			local part = scope:part("Puff" .. i, true)
			if part then
				local angle = i / PUFFS * math.pi * 2
				local far = power * (.8 + 2.4 * math.sqrt(k))
				paint(part, Enum.PartType.Ball, SMOKE, Enum.Material.SmoothPlastic,
					CFrame.new(floor + Vector3.new(math.cos(angle) * far, .6 + 1.6 * k * noise(i, 9), math.sin(angle) * far)),
					Vector3.one * ((1 + 1.8 * k) * (.7 + .5 * noise(i, 10))), .25 + .75 * k)
			end
		end
	end)
end

-- A jagged line between two moving points, redrawn many times a second.
local function thread(scope: Core.Scope, name: string, a: Vector3, b: Vector3, seed: number, sway: number, thick: number,
	color: Color3, steps: number, decorative: boolean, fade: number?)
	local previous = a
	for s = 1, steps do
		local point = a:Lerp(b, s / steps)
		if s < steps then
			point += Vector3.new(noise(s, seed) - .5, noise(s, seed + 11) - .5, noise(s, seed + 23) - .5) * sway
		end
		stroke(scope:part(name .. "_" .. s, decorative), previous, point, thick, color, fade or 0)
		previous = point
	end
end

-- A short bolt that flies from `from` to `to`: a thrown blade or a released beast.
function Lightning.streak(owner: Instance, from: Vector3, to: Vector3, at: number, travel: number)
	Core.play(owner, at, travel + .18, function(age: number, scope: Core.Scope)
		if not Core.visible(to, (to - from).Magnitude + 3) then return end
		local head = from:Lerp(to, math.min(1, age / travel))
		local tail = from:Lerp(to, math.clamp((age - .1) / travel, 0, 1))
		local tick = math.floor(age * 30)
		thread(scope, "Core", tail, head, tick, .7, .24, WHITE, 6, false)
		thread(scope, "Side", tail, head, tick + 5, 1.7, .12, PALE, 6, true)
		local tip = scope:part("Tip", true)
		if tip then
			paint(tip, Enum.PartType.Ball, WHITE, Enum.Material.Neon, CFrame.new(head), Vector3.one * .75, math.clamp((age - travel) / .18, 0, 1))
		end
	end)
end

-- Lightning held between two hands. `ends` returns both, or nil to hide it.
function Lightning.link(owner: Instance, ends: () -> (Vector3?, Vector3?), at: number, duration: number)
	Core.play(owner, at, duration, function(age: number, scope: Core.Scope)
		local a, b = ends()
		if not a or not b then return end
		if not Core.visible((a + b) / 2, (a - b).Magnitude / 2 + 4) then return end
		local tick = math.floor(age * 24)
		thread(scope, "Main", a, b, tick, 1.3, .3, WHITE, 12, false)
		thread(scope, "Wild", a, b, tick + 7, 3.2, .13, PALE, 12, true)
		thread(scope, "Deep", a, b, tick + 13, 2.2, .18, DEEP, 10, true)
		for i = 1, 8 do -- forks licking the ground under the cable
			local foot = a:Lerp(b, (i - .5) / 8)
			local hit = Vector3.new(foot.X + (noise(i, tick) - .5) * 3, math.min(a.Y, b.Y) - 3, foot.Z + (noise(i, tick + 2) - .5) * 3)
			if noise(i, tick + 4) > .45 then thread(scope, "Fork" .. i, foot, hit, tick + i, 1.2, .1, PALE, 3, true) end
		end
		for i, hand in { a, b } do
			local ball = scope:part("Grip" .. i, true)
			if ball then
				paint(ball, Enum.PartType.Ball, PALE, Enum.Material.Neon, CFrame.new(hand),
					Vector3.one * (.9 + .25 * math.sin(age * 38 + i)), .2)
			end
		end
	end)
end

-- Arcs crawling around a charged hand. `where` returns nil once the charge is gone.
function Lightning.hand(owner: Instance, where: () -> Vector3?, at: number, duration: number)
	Core.play(owner, at, duration, function(age: number, scope: Core.Scope)
		local centre = where()
		if not centre then return end
		if not Core.visible(centre, 5) then return end
		local tick = math.floor(age * 20)
		for i = 1, 6 do
			local angle = i * 2.39996 + tick * 1.3
			local far = 1.1 + 1.5 * noise(i, tick)
			local tip = centre + Vector3.new(math.cos(angle) * far, (noise(i, tick + 3) - .45) * 2.4, math.sin(angle) * far)
			thread(scope, "Arc" .. i, centre, tip, tick + i, .9, .14, if i % 3 == 0 then WHITE else PALE, 4, i > 3)
		end
		for i = 1, 4 do -- sparks drip to the ground
			local t = (age * 2.4 + i / 4) % 1
			local part = scope:part("Drip" .. i, true)
			if part then
				paint(part, Enum.PartType.Ball, PALE, Enum.Material.Neon,
					CFrame.new(centre + Vector3.new(math.cos(i * 1.9) * t * 1.4, -2.2 * t * t, math.sin(i * 1.9) * t * 1.4)),
					Vector3.one * (.28 * (1 - t)), t)
			end
		end
	end)
end

-- Long discharges have fixed hit boundaries. Only the interior branches move.
local function orb(scope: Core.Scope, name: string, p: Vector3, diameter: number, color: Color3, alpha: number, glow: boolean?)
	local part = scope:part(name)
	if part then
		paint(part, Enum.PartType.Ball, color, if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			CFrame.new(p), Vector3.one * diameter, alpha)
	end
end

local ARC_BLUE = Color3.fromRGB(22, 108, 255)
local ARC_ICE = Color3.fromRGB(46, 189, 255)

local function groundBolts(scope: Core.Scope, floor: Vector3, radius: number, age: number, pulse: number,
	left: Vector3, right: Vector3, fade: number)
	local tick = math.floor(age*15)
	for i=1,8 do
		local a = i*math.pi/4 + .22*math.sin(age*4+i*5)
		local dir = Vector3.new(math.cos(a),0,math.sin(a))
		local side = Vector3.new(-dir.Z,0,dir.X)
		local start = if (left-right):Dot(dir)>0 then left else right
		local length = radius*(.7+.28*noise(i,tick)) * (.66+.34*pulse)
		local previous = start
		for j=1,5 do
			local s = j/5
			local bend = (noise(i*7+j,tick)-.5)*math.min(length*.26,4)
			local point = floor + dir*(length*s) + side*bend
				+ Vector3.yAxis*((1-s)*(1+noise(i+j,tick)*3) + .12)
			local thickness = (.34-.047*j)*(.68+.52*pulse)
			stroke(scope:part("Discharge"..i.."_"..j,i%2==0),previous,point,thickness,
				if j==1 then WHITE elseif j<4 then ARC_ICE else ARC_BLUE,fade)
			if j==3 then
				local tip = point + (dir + side*(if i%2==0 then .8 else -.8))*(length*.22)
				tip = Vector3.new(tip.X, floor.Y+.2, tip.Z)
				stroke(scope:part("Fork"..i,true),point,tip,.14,ARC_BLUE,fade)
			end
			previous = point
		end
	end
end

local function hand(caster: Model?, name: string, fallback: Vector3): Vector3
	local part = if caster then caster:FindFirstChild(name) else nil
	return if part and part:IsA("BasePart") then part.Position else fallback
end

function Lightning.nagashi(owner: Instance, caster: Model?, origin: Vector3, floor: Vector3, radius: number, at: number, duration: number)
	Core.play(owner,at,duration,function(age: number, scope: Core.Scope)
		local root = if caster then caster:FindFirstChild("HumanoidRootPart") else nil
		local centre = if root and root:IsA("BasePart") then root.Position else origin
		if not Core.visible(centre,radius) then return end
		local fade = math.clamp(1-(duration-age)/.19,0,1)
		local pulse = .5+.5*math.cos(age*math.pi*4)
		local left = hand(caster,"LeftHand",centre-Vector3.xAxis)
		local right = hand(caster,"RightHand",centre+Vector3.xAxis)
		groundBolts(scope,floor+(centre-origin),radius,age,pulse,left,right,fade)
		for i, grip in {left,right} do
			orb(scope,"Palm"..i,grip,.55+.34*pulse,WHITE,fade,true)
			local sign = if i==1 then -1 else 1
			local shoulder = hand(caster,if i==1 then "LeftUpperArm" else "RightUpperArm",centre + Vector3.new(sign*1.35,1.2,0))
			local tick = math.floor(age*21)+i*11
			thread(scope,"Sleeve"..i,shoulder,grip,tick,1.55,.16,ARC_BLUE,4,false,fade)
			local tip = grip + Vector3.new(sign*(1.4+noise(i,tick)),1.8+noise(i,tick+1)*2,.5)
			thread(scope,"Corona"..i,grip,tip,tick+4,2,.12,ARC_ICE,4,true,fade)
		end
	end)
end

local HEAD = Color3.fromRGB(38,137,215)
local JAW = Color3.fromRGB(33,88,167)
local function dragon(scope: Core.Scope, template: MeshPart?, frame: CFrame, scale: number, age: number, dive: number)
	local function pos(x: number, y: number, z: number): Vector3
		return (frame:PointToWorldSpace(Vector3.new(x,y,z)*scale))
	end
	local function edge(name: string, a: Vector3, b: Vector3, width: number, color: Color3)
		stroke(scope:part(name),a,b,width*scale,color,.04)
	end
	if template then
		local part = scope:part("KirinHead",false,template)
		if part then KirinMesh.pose(part,frame,scale) end
	else
		orb(scope,"KirinHead",frame.Position,5.2*scale,HEAD,.06)
		orb(scope,"KirinMuzzle",pos(0,-.38,-2.4),3.45*scale,HEAD,.05)
		orb(scope,"KirinNose",pos(0,-.51,-4),2.15*scale,JAW,.04)
	end
	local gape = .8+.34*math.sin(age*8)+dive*.85
	edge("KirinJaw",pos(0,-1,-1),pos(0,-1.5-gape,-4),1.2,JAW)
	for s=-1,1,2 do
		local eye = pos(s*1.71,.38,-2.38)
		edge("KirinEye"..s,eye,pos(s*2.58,.94,-1.88),.46,WHITE)
		edge("KirinBrow"..s,pos(s*.92,.72,-2.68),pos(s*3.5,1.74,-.65),.29,PALE)
		edge("KirinHorn"..s,pos(s*1.8,1.4,.1),pos(s*3.2,3.2,1),.48,PALE)
		edge("Antler"..s,pos(s*3.2,3.2,1),pos(s*4.5,6.1,2.9),.28,WHITE)
		edge("Prong"..s,pos(s*3.2,3.2,1),pos(s*5.3,4.8,2.4),.22,PALE)
		edge("Chin"..s,pos(s*.52,-1.6-gape,-4),pos(s*1.45,-1.4,-1),.31,PALE)
		thread(scope,"Whisker"..s,pos(s*1.1,-.6,-4.2),pos(s*6,math.sin(age*8+s),.5),math.floor(age*14)+s,1.2*scale,.16*scale,WHITE,5,true)
	end
end

function Lightning.prepareStorm()
	KirinMesh.get()
end

function Lightning.kirinWarning(owner: Instance, caster: Model?, floor: Vector3, radius: number, at: number, duration: number)
	local template = KirinMesh.get()
	local root = if caster then caster:FindFirstChild("HumanoidRootPart") else nil
	local offset = if root and root:IsA("BasePart") then (floor-root.Position)*Vector3.new(1,0,1) else Vector3.zero
	local forward = if offset.Magnitude>.1 then offset.Unit else Vector3.zAxis
	local right = forward:Cross(Vector3.yAxis)
	Core.play(owner,at,duration,function(age: number, scope: Core.Scope)
		local t = age/duration
		local dive = math.clamp((t-.76)/.24,0,1)^2
		local tick = math.floor(age*18)
		if root and root:IsA("BasePart") and Core.visible(root.Position,7) then
			local grip = hand(caster,"LeftHand",root.Position)
			local fade = math.clamp((t-.86)/.14,0,1)
			orb(scope,"Command",grip,.48+math.min(1,t*2),WHITE,fade,true)
			for i=1,3 do
				local tip = grip+Vector3.new((i-2)*1.7,2+noise(i,tick)*2,noise(i,tick)*2-1)
				thread(scope,"Charge"..i,grip,tip,tick+i,1.5,.18,PALE,4,true,fade)
			end
		end
		if not Core.visible(floor,radius) then return end
		local scale = (.34+.86*math.min(t*3,1))*(1-.39*dive)
		local function spine(u: number): Vector3
			local wave = 4*u-age*4
			return floor + Vector3.yAxis*(3.6+(1-dive)*(13+math.sin(age*4))+u*21)
				- forward*((1-dive)*7+u*6) + right*(math.sin(wave)*((1-dive)*2+u*5))
		end
		local head = spine(0)
		local frame = CFrame.lookAt(head,head+forward)*CFrame.Angles(-.34-.95*dive,.23*math.sin(age*5),.15*math.sin(age*6))
		dragon(scope,template,frame,scale,age,dive)
		local prev = head
		for i=1,8 do
			local p = spine(i/8)
			local width = (5-.45*i)*scale
			orb(scope,"Neck"..i,p,width,HEAD,.12+i*.065)
			stroke(scope:part("Spine"..i),prev,p,width*.89,ARC_BLUE,.28)
			for s=-1,1,2 do
				local side = right*(s*width*.55)
				stroke(scope:part("Mane"..s.."_"..i,true),prev+side,p+side*1.28,.23,PALE,.09)
			end
			prev = p
		end
		for i=1,5 do
			local angle = i*2*math.pi/5+t*.55
			local tip = prev+Vector3.new(math.cos(angle)*14,-4+noise(i,tick)*4,math.sin(angle)*14)
			thread(scope,"Storm"..i,prev,tip,tick+i,5,.24,PALE,5,true)
		end
	end)
end

function Lightning.kirinStrike(owner: Instance, floor: Vector3, radius: number, at: number, duration: number)
	Core.play(owner,at,duration,function(age: number, scope: Core.Scope)
		if not Core.visible(floor,radius) then return end
		local tick = math.floor(age*20)
		local fade = math.clamp(1-(duration-age)/.18,0,1)
		local pulse = (.5+.5*math.cos(age*math.pi*20)) * (1-age/duration*.6)
		local tip = floor+Vector3.yAxis*1.2
		orb(scope,"ImpactCore",tip,2.6+3.8*pulse,WHITE,.23+.77*fade,true)
		local sky = floor + Vector3.yAxis*36
		thread(scope,"Strike",sky,tip,tick,3,.63+1.2*pulse,ARC_ICE,9,false,fade)
		for s=-1,1,2 do
			local side = Vector3.xAxis*s*radius*.21
			thread(scope,"Split"..s,sky+side,tip+side*.4,tick+s,6,.51,ARC_BLUE,9,true,fade)
		end
		groundBolts(scope,floor,radius,age,pulse,tip,tip,fade)
	end)
end

return Lightning
