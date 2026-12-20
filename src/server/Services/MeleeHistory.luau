--!strict
-- Rewind only the locked hero on a missed ordinary swing. Never move a rig
-- or take a timestamp, aim vector or contact position from the attacking client.
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.CombatConfig)
local Rules = require(Shared.Combat.BasicAttackRules)
local History = {}

local maxAge = .20
local interval = 1/60
local capacity = math.ceil(maxAge / interval) + 3
type Sample = {at: number, position: Vector3}
type Track = {life: any, round: any, realm: any, samples: {Sample}, cursor: number}
local tracks: {[Model]: Track} = setmetatable({}, {__mode = "k"}) :: any

function History.record(model: Model, root: BasePart, now: number)
	local track = tracks[model]
	local last = if track then track.samples[track.cursor] else nil
	if last and now - last.at < interval then return end
	local point = root.Position
	local life, round, realm = model:GetAttribute("LifeId"), model:GetAttribute("RoundId"), model:GetAttribute("ObitoRealm")
	if model:GetAttribute("CombatDisabled") or model:GetAttribute("BrushHidden") or model:GetAttribute("ObitoPhase")
		or model:GetAttribute("KakashiDimension") or model:GetAttribute("NagatoHidden") then
		tracks[model] = nil
		return
	end
	if not track or track.life ~= life or track.round ~= round or track.realm ~= realm
		or (last and (now - last.at > .10 or (point - last.position).Magnitude > 4)) then
		track = {life=life, round=round, realm=realm, cursor=0, samples={}}
		tracks[model] = track
	end
	track.cursor = track.cursor % capacity + 1
	local sample = track.samples[track.cursor]
	if sample then sample.at, sample.position = now, point
	else track.samples[track.cursor] = {at=now, position=point} end
end

local function pastPosition(track: Track, at: number): Vector3?
	local newer = track.samples[track.cursor]
	if not newer or newer.at < at then return nil end
	for i = 1, #track.samples - 1 do
		local older = track.samples[(track.cursor - i - 1) % capacity + 1]
		if older.at <= at then
			return older.position:Lerp(newer.position, (at - older.at) / (newer.at - older.at))
		end
		newer = older
	end
	return nil
end

-- Lead a running opponent only by the ground they covered in the last
-- three samples. This influences a collision-tested step, never hit range.
function History.stride(target: Model, position: Vector3, facing: Vector3, now: number, speed: number): number
	local track = tracks[target]
	if not track or track.life ~= target:GetAttribute("LifeId") or track.round ~= target:GetAttribute("RoundId")
		or track.realm ~= target:GetAttribute("ObitoRealm") then return 0 end
	local duration = 3 * interval
	local past = pastPosition(track, now - duration)
	if not past then return 0 end
	local travel = position - past
	if travel.Magnitude > speed * duration + .5 then return 0 end
	return math.clamp(travel:Dot(facing), 0, speed * duration)
end

local function clearPath(attacker: Model, target: Model, from: Vector3, to: Vector3, past: Vector3): boolean
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = {attacker, target}
	params.RespectCanCollide = true
	return not Workspace:Raycast(from, to-from, params) and not Workspace:Raycast(from, past-from, params)
end

-- Only a real, already validated hero contact can finish as the victim walks
-- out of reach during windup. Never grant a second approach, chase a blink,
-- or let the attacker walk away and deal damage from across the gap.
function History.finish(attacker: Model, target: Model, origin: CFrame, at: Vector3, from: Vector3,
	body: BasePart, hp: Humanoid, windup: number): boolean
	local present = body.Position
	local advance = present - at
	local allowed = math.min(4, hp.WalkSpeed * windup + .5)
	local gap = present - from
	if advance.Magnitude > allowed or advance:Dot(origin.LookVector) <= 0
		or (from-origin.Position):Dot(origin.LookVector) < -.5 or (from-origin.Position).Magnitude > 4
		or math.abs(gap.Y) > 2.5 or gap:Dot(origin.LookVector) <= 0 then return false end
	return clearPath(attacker, target, from, present, at)
end

function History.contact(attacker: Model, target: Model, origin: CFrame, profile: Config.AttackProfile,
	start: Vector3, now: number, ping: number): Humanoid?
	local track = tracks[target]
	if not track or ping < interval or ping ~= ping or track.life ~= target:GetAttribute("LifeId")
		or track.round ~= target:GetAttribute("RoundId") or track.realm ~= target:GetAttribute("ObitoRealm")
		or target:FindFirstChildOfClass("ForceField") then return nil end
	local hp = target:FindFirstChildOfClass("Humanoid")
	local root = target:FindFirstChild("HumanoidRootPart")
	if not hp or hp.Health <= 0 or not root or not root:IsA("BasePart") then return nil end
	local age = math.min(ping, maxAge)
	local point = pastPosition(track, now - age)
	if not point then return nil end
	local present = root.Position
	local delta = point - origin.Position
	-- Reject dashes, teleports, targets that have crossed behind us and stale samples.
	if (present-point).Magnitude > math.min(4, hp.WalkSpeed * age + .75)
		or (present-origin.Position):Dot(start) <= 0 or delta:Dot(start) <= 0
		or delta:Dot(origin.LookVector) < profile.MinimumForwardDot * delta.Magnitude then return nil end
	local p = origin:PointToObjectSpace(point)
	if not Rules.inStrikeCone(p.X, -p.Z, p.Y, profile.MaxTargetDistance) then return nil end
	if not clearPath(attacker, target, origin.Position, present, point) then return nil end
	return hp
end

return History
