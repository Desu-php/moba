--!strict
-- Recent positions of heroes, sampled by the server. A target-locked swing
-- may use them to see the target where the attacker's delayed screen showed
-- it. Never take a timestamp, aim vector or position from the attacking client.
local History = {}

History.MaxAge = .35
local interval = 1/60
local capacity = math.ceil(History.MaxAge / interval) + 3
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
	-- A respawn, realm change or teleport starts a new track: a rewind
	-- must never reach a position the target did not walk from.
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

-- The newest recorded position within `age` seconds that satisfies `fits`.
-- Only the current life, round and realm of the target qualify.
function History.recent(model: Model, now: number, age: number, fits: (Vector3) -> boolean): Vector3?
	local track = tracks[model]
	if not track or age <= 0 or age ~= age or track.life ~= model:GetAttribute("LifeId")
		or track.round ~= model:GetAttribute("RoundId") or track.realm ~= model:GetAttribute("ObitoRealm") then return nil end
	local oldest = now - math.min(age, History.MaxAge)
	for i = 0, #track.samples - 1 do
		local sample = track.samples[(track.cursor - i - 1) % capacity + 1]
		if not sample or sample.at < oldest then break end
		if sample.at <= now and fits(sample.position) then return sample.position end
	end
	return nil
end

return History
