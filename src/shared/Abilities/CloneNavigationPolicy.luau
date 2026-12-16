--!strict
-- Engine-free policy; coordinates are horizontal studs. World queries stay server-side.
local Policy = {}
Policy.RepathInterval = 0.8
Policy.FailureDelay = 2
Policy.GoalDrift = 2
Policy.StuckTime = 1.2
Policy.RequestInterval = 0.25
Policy.MaxConcurrent = 2
Policy.SlotInterval = 0.5
Policy.SlotsPerRing = 10
-- Leave two angular gaps for incoming/outgoing fighters instead of sealing the ring.
Policy.FrontlineLimit = 8
Policy.RingSpacing = 5
-- Lateral offset and depth in the owner's last moving facing direction.
function Policy.escort(index: number, large: boolean): (number, number)
	local columns = if large then 2 else 6
	local row = math.floor((index - 1) / columns)
	local pair = math.floor(((index - 1) % columns) / 2)
	local side = if index % 2 == 1 then -1 else 1
	if large then return side * 8, 14 + row * 14 end
	-- Keep a clear corridor between the owner and the third-person camera.
	return side * (4.4 + 3.2 * pair), 6 + row * 3.2
end

-- If the rear is obstructed, expand along the sides. Leave the aiming
-- corridor open even when the only clear ground is diagonally ahead.
function Policy.sideSlot(index: number, large: boolean, rear: boolean): (number, number)
	local side = if index % 2 == 1 then -1 else 1
	local cell = math.floor((index-1)/2)
	local columns=if large then (if rear then 3 else 5) else (if rear then 8 else 15)
	local row = math.floor(cell/columns)
	local column = cell%columns
	local spacing = if large then 14 else 3.2
	local depth = if rear then column*spacing else math.ceil(column/2) * spacing * (if column%2==1 then 1 else -1)
	return side*((if large then 15 else 7)+row*spacing),depth
end

function Policy.role(rank: number, total: number): string
	if rank <= Policy.FrontlineLimit then
		if total <= Policy.FrontlineLimit and rank >= 3 and rank > total - 2 then return "Flank" end
		return "Assault"
	end
	if rank <= 14 then return "Flank" end
	if rank <= 20 then return "Support" end
	if rank <= 24 then return "Guard" end
	return "Reserve"
end

function Policy.regroupRadius(index: number, large: boolean): number
	-- Incoming fighters can reach the back of an occupied formation
	-- before they can get to their own row. Allow a full body's clearance.
	local x,z = Policy.escort(math.max(index,if large then 4 else 30),large)
	return math.min(39, math.sqrt(x*x+z*z)+(if large then 9 else 7))
end

export type Clock = { generation: number, key: string, nextPath: number, pending: boolean, alive: boolean }
function Policy.new(): Clock
	return { generation = 0, key = "", nextPath = 0, pending = false, alive = true }
end
function Policy.change(state: Clock, key: string): boolean
	if state.key == key then return false end
	state.key = key; state.generation += 1
	return true
end
function Policy.cancel(state: Clock)
	state.generation += 1; state.alive = false
end
function Policy.canRequest(state: Clock, now: number): boolean
	return state.alive and not state.pending and now >= state.nextPath
end
function Policy.begin(state: Clock, now: number): number
	state.pending = true; state.nextPath = now + Policy.RepathInterval
	return state.generation
end
function Policy.finish(state: Clock, generation: number, now: number, success: boolean): boolean
	state.pending = false
	if not state.alive or generation ~= state.generation then return false end
	if not success then state.nextPath = now + Policy.FailureDelay end
	return true
end
function Policy.slot(index: number, radius: number, spacing: number): (number, number)
	local ring = math.floor((index - 1) / Policy.SlotsPerRing)
	-- Stagger waiting rings so settled overflow does not seal the radial lanes.
	local angle = ((index - 1) % Policy.SlotsPerRing) * 2 * math.pi / Policy.SlotsPerRing + ring * math.pi / Policy.SlotsPerRing
	local distance = radius + ring * spacing
	return math.cos(angle) * distance, math.sin(angle) * distance
end
function Policy.segmentDistance(ax: number, az: number, bx: number, bz: number, px: number, pz: number): number
	local dx, dz = bx - ax, bz - az
	local length = dx * dx + dz * dz
	local t = if length > 0 then math.clamp(((px - ax) * dx + (pz - az) * dz) / length, 0, 1) else 0
	return math.sqrt((ax + t * dx - px)^2 + (az + t * dz - pz)^2)
end
function Policy.clearPeer(ax: number, az: number, bx: number, bz: number, px: number, pz: number, spacing: number): boolean
	-- Reject distant peers without testing their distance to the whole segment.
	if math.abs(ax-px) > spacing + math.abs(ax-bx) or math.abs(az-pz) > spacing + math.abs(az-bz) then return true end
	local before = math.sqrt((ax-px)^2 + (az-pz)^2)
	local after = math.sqrt((bx-px)^2 + (bz-pz)^2)
	-- Spawn overlap can escape, but cannot deepen or pass through another unit.
	if before < spacing then return after > before + 0.001 end
	return Policy.segmentDistance(ax, az, bx, bz, px, pz) >= spacing
end
return table.freeze(Policy)
