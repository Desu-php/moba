--!strict
-- One atomic record per place + mode + size. No Roblox calls in the reducer.
-- Only entries owned by the calling server have their lease renewed.
local Matchmaking = {}
export type Request = {user: number, token: string}
export type Seat = {user: number, token: string, untilTime: number, confirmed: boolean?}
export type Batch = {id: string, seats: {Seat}, committed: number?}
export type State = {waiting: {Seat}, batches: {Batch}}

-- Leave headroom under MemoryStore's 32 KiB value limit, even in 2-player pools.
local MAX_SEATS = 128
local LEASE, ACK_WINDOW, DELIVERY = 15, 7, 35

function Matchmaking.reduce(previous: State?, size: number, now: number, active: {Request},
	removed: {[string]: boolean}, reservation: () -> string): State
	local result: State = {waiting = {}, batches = {}}
	local owners: {[string]: boolean} = {}
	local seen: {[number]: boolean} = {}
	local total = 0
	for _, request in active do owners[request.token] = true end
	local function renew(seat: Seat): Seat?
		if removed[seat.token] or seat.untilTime <= now then return nil end
		local updated: Seat = {user = seat.user, token = seat.token, untilTime = seat.untilTime, confirmed = seat.confirmed}
		if owners[seat.token] then
			updated.untilTime, updated.confirmed = now + LEASE, true
		end
		return updated
	end
	local function keep(seat: Seat)
		seen[seat.user] = true
		total += 1
	end
	local function reserve(batch: Batch)
		for _, seat in batch.seats do
			-- Each source server confirms its own live seats in this batch.
			-- Older heartbeats alone cannot authorize a dispatch.
			if not seat.confirmed or seat.untilTime <= now + LEASE - ACK_WINDOW then
				table.insert(result.batches, batch)
				return
			end
		end
		batch.committed = now + DELIVERY
		table.insert(result.batches, batch)
	end
	if previous then
		for _, batch in previous.batches do
			if batch.committed then
				-- Keep the complete manifest until every server has seen it.
				if batch.committed <= now then continue end
				local pending = false
				local copy: {Seat} = {}
				for _, seat in batch.seats do
					local delivered = seat.untilTime == 0 or removed[seat.token]
					if not delivered then pending = true end
					table.insert(copy, {user = seat.user, token = seat.token, untilTime = if delivered then 0 else seat.untilTime})
				end
				if pending then
					for _, seat in copy do keep(seat) end
					table.insert(result.batches, {id = batch.id, seats = copy, committed = batch.committed})
				end
				continue
			end
			local live: {Seat} = {}
			for _, seat in batch.seats do
				local updated = renew(seat)
				if updated then keep(updated); table.insert(live, updated) end
			end
			if #live == size then
				reserve({id = batch.id, seats = live})
			else
				-- A cancellation or expired lease releases the surviving players
				-- to the front, ahead of newer arrivals.
				for _, seat in live do table.insert(result.waiting, seat) end
			end
		end
		for _, seat in previous.waiting do
			local updated = renew(seat)
			if updated then keep(updated); table.insert(result.waiting, updated) end
		end
	end
	for _, request in active do
		if total >= MAX_SEATS then break end
		if not seen[request.user] and not removed[request.token] then
			local seat: Seat = {user = request.user, token = request.token, untilTime = now + LEASE}
			keep(seat)
			table.insert(result.waiting, seat)
		end
	end
	local available = result.waiting
	result.waiting = {}
	local first = 1
	while first + size - 1 <= #available do
		local group: {Seat} = {}
		for i = first, first + size - 1 do
			local seat = available[i]
			seat.confirmed = owners[seat.token] == true
			table.insert(group, seat)
		end
		reserve({id = reservation(), seats = group})
		first += size
	end
	for i = first, #available do table.insert(result.waiting, available[i]) end
	return result
end

return Matchmaking
