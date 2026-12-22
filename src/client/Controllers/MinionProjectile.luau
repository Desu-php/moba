--!strict
-- A cosmetic throw lasts for the last part of a server windup. It never
-- resolves a hit. MinionMotionController drives and releases all flights.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.VFXConfig)
local Visibility = require(script.Parent.KamuiVisibility)
local Rounds = require(script.Parent.RoundController)
local Projectile = {}
type Shot = { model: Model, zetsu: boolean, origin: Vector3, contact: number }
local kunaiReach, thornReach = 1.62, 1.65
local active: {[Model]: Shot} = {}
local kunai: {Shot} = {}
local thorns: {Shot} = {}
local count = 0
local layer = Instance.new("Folder")
layer.Name = "LocalMinionProjectiles"
layer.Parent = workspace

-- Same grip, tip and split light/shade as the weapons in the right hand.
-- Both are built pointing down local -Z, with the pivot at the grip.
local function build(zetsu: boolean): Shot
	local model = Instance.new("Model")
	model.Name = if zetsu then "RootThorn" else "Kunai"
	local v, cf, rot, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
	local function add(name: string, shape: Enum.PartType, frame: CFrame, size: Vector3, color: Color3)
		local part = Instance.new("Part")
		part.Name, part.Shape, part.Color = name, shape, color
		part.Size, part.CFrame = size, frame
		part.Anchored, part.CastShadow = true, false
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = model
	end
	local forward = rot(0,math.pi/2,0)
	local cylinder, wedge = Enum.PartType.Cylinder, Enum.PartType.Wedge
	local reach = if zetsu then thornReach else kunaiReach
	local width = if zetsu then .21 else .24
	local shoulder = if zetsu then .54 else .75
	if zetsu then
		add("Stem", cylinder, cf(0,0,.035)*forward, v(1.15,.41,.41), rgb(87,117,89))
	else
		add("Grip", cylinder, cf(0,0,.06)*forward, v(1.14,.16,.16), rgb(51,53,66))
		add("Pommel", cylinder, cf(0,0,.65)*rot(0,0,math.pi/2), v(.1,.34,.34), rgb(82,96,119))
		add("Eye", cylinder, cf(0,0,.65)*rot(0,0,math.pi/2), v(.11,.18,.18), rgb(32,35,46))
	end
	for _,side in {-1,1} do
		local face = if zetsu then (if side == 1 then rgb(218,233,186) else rgb(135,163,107))
			else (if side == 1 then rgb(168,180,195) else rgb(82,96,119))
		local plane = rot(0,0,side*math.pi/2)
		local depth = if zetsu then .30 else .16
		add("Point", wedge, plane*cf(0,width/2,-(reach+shoulder)/2), v(depth,width,reach-shoulder), face)
		if zetsu then
			add("Barb", wedge, plane*cf(0,.26,-.16)*rot(-.35,math.pi,0), v(.13,.18,.7), face)
		else
			add("Heel", wedge, plane*cf(0,width/2,-.61)*rot(0,math.pi,0), v(depth,width,.28), face)
		end
	end
	model.WorldPivot = CFrame.identity
	return {model=model, zetsu=zetsu, origin=Vector3.zero, contact=0}
end

function Projectile.reset(rig: Model)
	local shot = active[rig]
	if not shot then return end
	active[rig] = nil
	count -= 1
	local pool = if shot.zetsu then thorns else kunai
	shot.model.Parent = nil
	if #pool < 8 then table.insert(pool,shot) else shot.model:Destroy() end
end

Rounds.Watch(function()
	for rig in active do Projectile.reset(rig) end
end)

function Projectile.fly(rig: Model, origin: Vector3, target: Vector3, contact: number, now: number,
	flight: number, zetsu: boolean)
	local left = contact - now
	if left <= 0 or left > flight then Projectile.reset(rig); return end
	local current: Shot? = active[rig]
	if current and (current.contact ~= contact or current.zetsu ~= zetsu) then
		Projectile.reset(rig)
		current = nil
	end
	-- Freeze the release point. The wrist is already following through.
	local start = if current then current.origin else origin
	local delta = target - start
	local distance = delta.Magnitude
	local reach = if zetsu then thornReach else kunaiReach
	if distance <= reach or not Visibility.visibleAt(start) or not Visibility.visibleAt(target) then
		Projectile.reset(rig)
		return
	end
	local shot: Shot
	if current then
		shot = current
	else
		if count >= Config.MaxEffects then return end
		local pool = if zetsu then thorns else kunai
		shot = table.remove(pool) or build(zetsu)
		shot.origin, shot.contact = start, contact
		active[rig] = shot
		count += 1
	end
	-- The tip reaches the target on contact. Limit the arc at close range.
	local t = 1 - left/flight
	local rise = Vector3.yAxis * math.min(.5*workspace.Gravity*flight*flight, (distance-reach)*.25)
	local direction = (delta + rise*(1-2*t)).Unit
	local grip = start + (delta - direction*reach)*t + rise*(t*(1-t))
	shot.model:PivotTo(CFrame.lookAlong(grip, direction))
	if not shot.model.Parent then shot.model.Parent = layer end
end

return table.freeze(Projectile)
