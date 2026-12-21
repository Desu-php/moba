--!strict
-- All four guards share one clean R15 skeleton. NpcViews pools a dressed
-- copy per post, so only the two guards in a visible courtyard need parts.
local anbu = require(script.Parent.AnbuCostume)
local gedo = require(script.Parent.GedoCostume)
local Shared = game:GetService("ReplicatedStorage").Shared
local Minions = require(Shared.Config.MinionConfig)
local CameraRules = require(Shared.Combat.CombatCameraRules)
local Visibility = require(script.Parent.KamuiVisibility)
local Ink = require(script.Parent.AimGuide)
local Guard = {}
Guard.throwAt = Minions.Windup.Ranged - Minions.ProjectileDuration
type MovingPart = {weld: Weld, rest: CFrame}
export type Weapon = {hand: BasePart, pieces: {MovingPart}, tether: Beam?, extended: boolean}
local function tether(rig: Model, costume: Folder)
	local base = Instance.new("Attachment")
	base.Parent = costume:FindFirstChild("Anchor")
	local tip = Instance.new("Attachment")
	tip.Parent = costume:FindFirstChild("ChainWeight")
	local chain = Instance.new("Beam")
	chain.Name = "ChakraChain"
	chain.Enabled = false
	chain.FaceCamera = true
	chain.Attachment0,chain.Attachment1 = base,tip
	chain.Width0,chain.Width1 = .145,.145
	chain.LightEmission = .55
	local bands = {}
	for i=0,16 do
		bands[i+1] = ColorSequenceKeypoint.new(i/16, if i%2==0 then Color3.fromRGB(255,183,52) else Color3.fromRGB(183,42,21))
	end
	chain.Color = ColorSequence.new(bands)
	chain.Segments = 16
	chain.Transparency = NumberSequence.new(.08)
	chain.Parent = rig
end
-- Extend the existing blade or weight. Nothing is spawned per attack, and
-- all local weapon parts stay outside collision, targeting and simulation.
function Guard.weapon(rig: Model): Weapon?
	if rig.Name ~= "GedoChain" and rig.Name ~= "AnbuFox" then return nil end
	local pieces: {MovingPart} = {}
	local costume = rig:FindFirstChild("HeroAppearance") :: Folder
	for _,p in costume:GetChildren() do
		if p:GetAttribute("CosmeticBody") ~= "RightHand" then continue end
		local name = p.Name
		if name == "ChainWeight" or name == "WeightCore" or name:match("^Kunai") or name=="PommelEye" then
			local weld = p:FindFirstChildOfClass("Weld") :: Weld
			table.insert(pieces,{weld=weld,rest=p:GetAttribute("CosmeticOffset") :: CFrame})
		end
	end
	return {hand=rig:FindFirstChild("RightHand") :: BasePart,pieces=pieces,
		tether=rig:FindFirstChild("ChakraChain") :: Beam?,extended=false}
end

function Guard.extend(weapon: Weapon, aim: Vector3?, elapsed: number)
	local tether = weapon.tether
	local travel = Minions.ProjectileDuration
	local fraction = if elapsed < 0 then 0 elseif elapsed <= travel then elapsed/travel
		elseif tether then math.max(0,1-(elapsed-travel)/.15) else 0
	if not aim or fraction == 0 then
		if not weapon.extended then return end
		for _,p in weapon.pieces do p.weld.C0 = p.rest end
		weapon.extended = false
		if tether then tether.Enabled=false end
		return
	end
	weapon.extended = true
	if tether then tether.Enabled=true end
	local target = weapon.hand.CFrame:PointToObjectSpace(aim)
	local offset = if tether then Vector3.new(.23,0,-1.77) else Vector3.new(.07,-.05,0)
	local shift = CFrame.new((target-offset)*fraction)
	for _,p in weapon.pieces do p.weld.C0 = shift*p.rest end
end

-- One pooled canvas for the whole frame. Strokes stay at the impact point
-- even if a guard immediately resumes pursuit. No target positions are sent.
local casts = Ink.new("GuardCasts", true)
local drawing = false
function Guard.drawCast(model: Model, now: number, view: CameraRules.View?)
	local at = model:GetAttribute("GuardCastAt")
	if typeof(at) ~= "number" then return end
	local t = (now-at)/.65
	if t < 0 or t >= 1 then return end
	local origin = model:GetAttribute("GuardCastOrigin")
	local ranged = model:GetAttribute("GuardRanged") == true
	local radius = if ranged then Minions.Guards.Ranged.radius else Minions.Guards.Melee.radius
	if typeof(origin) ~= "Vector3" or not CameraRules.intersects(view,origin,radius)
		or Visibility.hidden(model) or not Visibility.visibleAt(origin) then return end
	if not drawing then casts.begin(); drawing = true end
	local tint = if model:GetAttribute("TeamId") == "Blue" then Ink.chakra else Ink.blocked
	-- Both posts use a three-stud root offset. Lift the ink above the road.
	local center = origin - Vector3.yAxis * (if ranged then 2.68 else 2.74)
	casts.disc(center,radius,tint,.91+.09*t,t>.56)
	local reach = radius*(1-.8*(1-t)^2)
	local fade = .08+.92*t*t
	if ranged then
		-- Outgoing arrowheads describe the volley without marking hidden units.
		for i=0,7 do
			local a = math.pi*(i+.5)/4
			local dir = Vector3.new(math.cos(a),0,math.sin(a))
			local tip = center + dir*reach
			local tail = tip - dir*2.8 + Vector3.yAxis*.65
			local side = dir:Cross(Vector3.yAxis)*.82
			casts.line(tail+side,tip,.32,tint,fade)
			casts.line(tail-side,tip,.32,tint,fade)
		end
	else
		local a = math.pi*t
		local dir = Vector3.new(math.cos(a),0,math.sin(a))
		casts.arc(center,dir,reach,.55,.45,tint,fade)
		casts.arc(center,-dir,reach,.55,.45,tint,fade)
	end
end

function Guard.finishCasts()
	if drawing then
		casts.finish()
		drawing = false
	elseif casts.layer.Parent then
		casts.hide()
	end
end

local designs = {
	AnbuWolf = {dress = anbu, ranged = false},
	AnbuFox = {dress = anbu, ranged = true},
	GedoMace = {dress = gedo, ranged = false},
	GedoChain = {dress = gedo, ranged = true},
}

function Guard.isGuard(key: string): boolean
	return designs[key] ~= nil
end

function Guard.dress(rig: Model, key: string)
	local design = designs[key]
	rig.Name = key
	local costume = Instance.new("Folder")
	costume.Name = "HeroAppearance"
	local function add(body: string, name: string, size: Vector3, color: Color3, offset: CFrame,
		shape: Enum.PartType?, material: Enum.Material?): Part
		local limb = rig:FindFirstChild(body) :: BasePart
		local part = Instance.new("Part")
		part.Name, part.Size, part.Color = name, size, color
		part.Shape = shape or Enum.PartType.Block
		part.Material = material or Enum.Material.SmoothPlastic
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		part.Massless = true
		part.CastShadow = false
		part:SetAttribute("HeroCosmetic",true)
		part:SetAttribute("CosmeticBody",body)
		part:SetAttribute("CosmeticOffset",offset)
		part.CFrame = limb.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = limb, part, offset
		weld.Parent = part
		part.Parent = costume
		return part
	end
	design.dress(rig, design.ranged, add)
	if key == "GedoChain" then tether(rig,costume) end
	costume:SetAttribute("AppearanceParts", #costume:GetChildren())
	costume.Parent = rig
end

return table.freeze(Guard)
