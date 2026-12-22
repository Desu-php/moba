--!strict
-- Cosmetic only. The caller owns the folder and shares one clock with the foliage.
local Shared = game:GetService("ReplicatedStorage").Shared
local CameraRules = require(Shared.Combat.CombatCameraRules)
local Plan = require(Shared.Game.ValleyPlan)
local viewer = game:GetService("Players").LocalPlayer
local Water = {}

local V = Vector3.new
local rgb = Color3.fromRGB
local smoke = "rbxasset://textures/particles/smoke_main.dds"
local fleck = "rbxasset://textures/particles/SquareParticle.png"
local white = rgb(221,248,239)
local jade = rgb(128,209,201)
local surface = .16
local feather = NumberSequence.new({
	NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(.25,.23),
	NumberSequenceKeypoint.new(.69,.32), NumberSequenceKeypoint.new(1,1),
})

local function anchor(parent: Instance, name: string, position: Vector3, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position = name, size, position
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Transparency, p.CastShadow = 1, false
	p.Parent = parent
	return p
end

local function knot(part: Part, frame: CFrame): Attachment
	local a = Instance.new("Attachment")
	a.CFrame = frame
	a.Parent = part
	return a
end

local function strip(part: Part, a: Attachment, b: Attachment, width: number,
	color: Color3, segments: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Segments = segments
	beam.FaceCamera = false
	beam.Width0, beam.Width1 = width, width
	beam.LightInfluence, beam.LightEmission = .23, 0
	beam.Color, beam.Transparency = ColorSequence.new(color), feather
	beam.Parent = part
	return beam
end

local function particles(root: Part, texture: string, rate: number, lifetime: number): ParticleEmitter
	local p = Instance.new("ParticleEmitter")
	p.Enabled = false
	p.Texture = texture
	p.Lifetime = NumberRange.new(.69*lifetime,lifetime)
	p.Rate = rate
	p.LightInfluence, p.LightEmission = .25, 0
	p.Rotation, p.RotSpeed = NumberRange.new(0,360), NumberRange.new(-78,78)
	p.Transparency = feather
	p.Parent = root
	return p
end

local function toggle(p: ParticleEmitter, enabled: boolean)
	if p.Enabled == enabled then return end
	p.Enabled = enabled
	if not enabled then p:Clear() end
end

local function cascade(parent: Instance, floor: Vector3)
	local lip = anchor(parent,"Falls",floor+V(0,0,-Plan.RiverReach-2),V(31,1,2))
	local function sheet(x: number, offset: number, width: number, color: Color3): Beam
		-- The X axes are tangents to the falling sheet. The Y axes keep its
		-- width across the gorge, including when viewed from the other team.
		local a = knot(lip, CFrame.fromMatrix(V(x,48+offset,-12), Vector3.zAxis, Vector3.xAxis))
		local b = knot(lip, CFrame.fromMatrix(V(x*1.06,0,offset), -Vector3.yAxis, Vector3.xAxis))
		local water = strip(lip,a,b,width,color,12)
		water.CurveSize0, water.CurveSize1 = 8.8+offset*.7, 24
		water.Width1 = width*1.12
		return water
	end
	local wall = sheet(0,0,31,jade)
	wall.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0,rgb(84,165,169)),
		ColorSequenceKeypoint.new(.16,white),
		ColorSequenceKeypoint.new(.42,rgb(109,191,195)),
		ColorSequenceKeypoint.new(.79,rgb(66,155,172)),
		ColorSequenceKeypoint.new(1,jade),
	})
	wall.Transparency = NumberSequence.new(0)
	-- Unequal channels with independent texture speeds. All scrolling runs
	-- in the renderer, without rebuilding sequences or moving attachments.
	local threads: {Beam} = {}
	local rng = Random.new(871)
	for i, x in {-14,-9.8,-4.3,.1,5.6,10.3,14.1} do
		local offset = rng:NextNumber(.26,.65)
		local width = rng:NextNumber(2.3,4.4)
		local channel = sheet(x,offset,width,if i%3 == 0 then rgb(81,169,183) else jade)
		channel.Color = ColorSequence.new(white, if i%3 == 0 then rgb(80,170,185) else jade)
		channel.Transparency = NumberSequence.new(.19,.42)
		for j = 1, 2 do
			local glint = sheet(x+width*(j-1.5)*.49,offset+.41,
				if j == 1 then width*.67 else .55,white)
			glint.Texture, glint.TextureMode = smoke, Enum.TextureMode.Wrap
			glint.TextureLength = rng:NextNumber(13,28)
			glint.TextureSpeed = rng:NextNumber(35,53)/glint.TextureLength
			glint.Transparency = NumberSequence.new(.05,.24)
			glint.Enabled = false
			table.insert(threads,glint)
		end
	end
	for i = -5, 5 do
		local height = rng:NextNumber(1.2,3.7)
		local p = anchor(parent,"Whitewater",lip.Position + V(i*3,.23,rng:NextNumber(.1,1.5)),
			V(rng:NextNumber(4.5,7.1),height,rng:NextNumber(3.2,5.4)))
		p.Material, p.Color = Enum.Material.SmoothPlastic, if i%3 == 0 then jade else white
		p.Shape, p.Transparency = Enum.PartType.Ball, .17
	end
	local mist = particles(lip,smoke,8,2.1)
	mist.Color, mist.Size = ColorSequence.new(white), NumberSequence.new(4,12)
	mist.Transparency = NumberSequence.new(.53,1)
	mist.Speed, mist.Acceleration = NumberRange.new(3,6), V(.7,0,2)
	mist.SpreadAngle = Vector2.new(32,28)
	local spray = particles(lip,fleck,28,.74)
	spray.Color, spray.Size = ColorSequence.new(white), NumberSequence.new(.24,.07)
	spray.Speed, spray.Acceleration = NumberRange.new(8,17), V(0,-36,10)
	spray.SpreadAngle, spray.Squash = Vector2.new(48,36), NumberSequence.new(.49)
	spray.Orientation = Enum.ParticleOrientation.VelocityParallel
	local center = lip.Position + V(0,24,-5)
	return function(eye: Vector3, view: CameraRules.View?)
		local visible = (eye-center).Magnitude < 225 and CameraRules.intersects(view,center,33)
		if threads[1].Enabled ~= visible then
			for _, beam in threads do beam.Enabled = visible end
		end
		local close = visible and (eye-lip.Position).Magnitude < 158
			and CameraRules.intersects(view,lip.Position,22)
		toggle(mist,close)
		toggle(spray,close)
	end
end

local function ripple(root: Part)
	local a, b = knot(root,CFrame.identity), knot(root,CFrame.identity)
	local front = strip(root,a,b,.08,white,8)
	local back = strip(root,a,b,.06,jade,8)
	front.Enabled, back.Enabled = false, false
	local birth, origin = -1, Vector3.zero
	return function(now: number, point: Vector3?, visible: boolean)
		if point then birth, origin = now, point end
		local t = (now-birth)/.51
		if t >= 1 or not visible then
			if front.Enabled then front.Enabled, back.Enabled = false, false end
			return
		end
		-- Two broken arcs drift slightly downstream and thin as they spread.
		local r = .28+1.54*t
		local center = origin + V(0,0,.65*t)
		a.CFrame = CFrame.fromMatrix(center-V(r,0,0), Vector3.zAxis, -Vector3.xAxis)
		b.CFrame = CFrame.fromMatrix(center+V(r,0,0), -Vector3.zAxis, Vector3.xAxis)
		front.CurveSize0, front.CurveSize1 = 1.39*r, 1.39*r
		back.CurveSize0, back.CurveSize1 = -1.11*r, -1.11*r
		front.Width0, front.Width1 = .13*(1-t), .085*(1-t)
		back.Width0, back.Width1 = .08*(1-t), .1*(1-t)
		front.Enabled, back.Enabled = true, true
	end
end

local function wake(root: Part)
	local rings: {(number, Vector3?, boolean) -> ()} = {ripple(root), ripple(root)}
	local last, nextRing = -1, 1
	return function(now: number, visible: boolean, view: CameraRules.View?)
		local point: Vector3? = nil
		if visible and now-last > .27 then
			local hero = viewer.Character
			local body = hero and hero:FindFirstChild("HumanoidRootPart")
			if body and body:IsA("BasePart") and body.AssemblyLinearVelocity.Magnitude > 3 then
				local p = body.Position - root.Position
				if p.Y > 1 and p.Y < 4.8 and math.abs(p.Z) < Plan.RiverReach-2 and p.X*p.X + p.Z*p.Z > 13^2
					and math.abs(p.X - Plan.riverCenter(p.Z)) < Plan.riverHalfWidth(p.Z)-2
					and CameraRules.intersects(view,body.Position,2) then
					point = V(p.X,surface+.04,p.Z)
				end
			end
		end
		for i, ring in rings do
			ring(now,if i == nextRing then point else nil,visible)
		end
		if point then last, nextRing = now, 3-nextRing end
	end
end

local function currents(parent: Instance, floor: Vector3)
	local root = anchor(parent,"Currents",floor,Vector3.one)
	local steps = wake(root)
	local waves = {}
	local rng = Random.new(594)
	for i = 1, 21 do
		local a, b = knot(root,CFrame.identity), knot(root,CFrame.identity)
		local long = i%3 == 0
		local beam = strip(root,a,b,if long then .12 else .19,if i%2 == 0 then jade else white,5)
		beam.Width1 = .055
		beam.CurveSize0, beam.CurveSize1 = .9, .95
		beam.Enabled = false
		local side = if i%2 == 0 then -1 else 1
		table.insert(waves,{
			a=a, b=b, beam=beam, long=long, start=i*Plan.Depth/21,
			speed=rng:NextNumber(3,6), half=rng:NextNumber(.65,1.93),
			bank=side*rng:NextNumber(.09,.82),
		})
	end
	local active = false
	return function(now: number, eye: Vector3, view: CameraRules.View?)
		local visible = (eye-floor).Magnitude < 184 and CameraRules.intersects(view,floor,Plan.RiverReach+8)
		if not active and not visible then return end
		active = visible
		steps(now,visible,view)
		for _, wave in waves do
			local z = (wave.start+wave.speed*now)%Plan.Depth - Plan.RiverReach
			local x = Plan.riverCenter(z) + Plan.riverHalfWidth(z)*wave.bank
			local p = V(x,surface,z)
			local show = visible and x*x+z*z > 14^2 and CameraRules.intersects(view,floor+p,3)
			if show ~= wave.beam.Enabled then wave.beam.Enabled = show end
			if show then
				local h = wave.half
				if wave.long then
					wave.a.CFrame = CFrame.fromMatrix(p-V(.2,0,h),Vector3.zAxis,Vector3.xAxis)
					wave.b.CFrame = CFrame.fromMatrix(p+V(.2,0,h),Vector3.zAxis,Vector3.xAxis)
				else
					wave.a.CFrame = CFrame.fromMatrix(p-V(h,0,0),V(.8,0,.6),V(-.6,0,.8))
					wave.b.CFrame = CFrame.fromMatrix(p+V(h,0,0),V(.8,0,-.6),V(.6,0,.8))
				end
			end
		end
	end
end

local function breeze(parent: Instance, floor: Vector3)
	-- A single emitter volume at the inspected patch of terrain, independent
	-- of units and team sight. Particles stay in world space as the view moves.
	local source = anchor(parent,"ValleyWind",floor,V(52,3,45))
	local leaves = particles(source,fleck,2.6,3.4)
	leaves.EmissionDirection = Enum.NormalId.Bottom
	leaves.Speed, leaves.Acceleration = NumberRange.new(1,2.5), V(2,-.95,.86)
	leaves.Squash, leaves.Size = NumberSequence.new(.56,-.29), NumberSequence.new(.29,.18)
	leaves.SpreadAngle = Vector2.new(30,38)
	local petals = ColorSequence.new(rgb(255,179,187),rgb(251,210,201))
	local ash = ColorSequence.new(rgb(179,123,85),rgb(193,158,122))
	local dust = particles(source,smoke,.78,2.9)
	dust.Color = ColorSequence.new(rgb(231,208,165))
	dust.Size, dust.Transparency = NumberSequence.new(1.6,4.7), NumberSequence.new(.88,1)
	dust.EmissionDirection, dust.Speed = Enum.NormalId.Right, NumberRange.new(3,5)
	dust.Squash, dust.Acceleration = NumberSequence.new(-1.1), V(1.2,-1,0)
	local lastSide = 0
	return function(camera: Camera, view: CameraRules.View?)
		local focus = camera.Focus.Position-floor
		local pos = floor+V(focus.X,9,focus.Z)
		local enabled = (camera.CFrame.Position-pos).Magnitude < 129 and Plan.contains(focus.X,focus.Z)
			and CameraRules.intersects(view,pos,26)
		if enabled and (source.Position-pos).Magnitude > 6 then
			if (source.Position-pos).Magnitude > 48 then leaves:Clear(); dust:Clear() end
			source.Position = pos
		end
		local side = if focus.X < -41 then -1 elseif focus.X > 41 then 1 else 0
		if side ~= 0 and side ~= lastSide then
			leaves.Color = if side < 0 then petals else ash
			lastSide = side
		end
		toggle(leaves,enabled and side ~= 0)
		toggle(dust,enabled and side ~= 0)
	end
end

function Water.new(artFolder: Instance, floorTop: Vector3)
	local falls = cascade(artFolder,floorTop)
	local river = currents(artFolder,floorTop)
	local air = breeze(artFolder,floorTop)
	local elapsed = 0
	return function(dt: number, camera: Camera, view: CameraRules.View?)
		elapsed += dt
		local eye = camera.CFrame.Position
		falls(eye,view)
		river(elapsed,eye,view)
		air(camera,view)
	end
end

return table.freeze(Water)
