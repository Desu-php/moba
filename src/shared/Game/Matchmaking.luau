--!strict
-- One atomic record per place + mode + size. No Roblox calls in the reducer.
-- Only entries owned by the calling server have their lease renewed.
local Matchmaking = {}
-- The source creates one unique search token per immutable list, including
-- solos. The same lease, acknowledgement and cancellation cover every seat.
export type Request = {users: {number}, token: string}
export type Seat = {user: number, token: string, untilTime: number, confirmed: boolean?}
export type Batch = {id: string, seats: {Seat}, committed: number?}
export type State = {waiting: {Seat}, batches: {Batch}}

-- Leave headroom under MemoryStore's 32 KiB value limit, even in 2-player pools.
local MAX_SEATS = 128
local LEASE, ACK_WINDOW, DELIVERY = 15, 7, 35

-- Try whole parties in queue order, skipping incompatible entries. Memoizing
-- failed layouts bounds the search at #parties * (side + 1)^2 states.
local function pick(waiting: {Seat}, size: number, arena: boolean): ({Seat}?, {Seat})
	local parties: {{Seat}} = {}
	local byToken: {[string]: {Seat}} = {}
	for _, seat in waiting do
		local party = byToken[seat.token]
		if not party then
			party = {}
			byToken[seat.token] = party
			table.insert(parties, party)
		end
		table.insert(party, seat)
	end
	local side = size / 2
	local blocked: {[number]: boolean} = {}
	local blueCount: {[number]: number} = {}
	local function fit(i: number, blue: number, red: number): boolean
		if blue + red == 0 then return true end
		if i > #parties then return false end
		local key = (i * (side + 1) + blue) * (side + 1) + red
		if blocked[key] then return false end
		local n = #parties[i]
		-- Preserve alternating solo arrivals. An explicit 1v1 between
		-- friends, or any party larger than a side, still shares one lobby.
		local first, second = math.max(blue, red), math.min(blue, red)
		for count = math.min(n, first), math.max(0, n - second), -1 do
			if not arena and n <= side and count ~= n and count ~= 0 then continue end
			local b = if blue >= red then count else n - count
			if fit(i + 1, blue - b, red - (n - b)) then
				blueCount[i] = b
				return true
			end
		end
		if fit(i + 1, blue, red) then return true end
		blocked[key] = true
		return false
	end
	if not fit(1, side, side) then
		-- A full record of incompatible parties (e.g. duos for 3v3)
		-- would otherwise prevent the missing solos from ever entering.
		-- Let the newest surplus groups retry, preserving every useful size.
		local count = #waiting
		if count <= MAX_SEATS - size then return nil, waiting end
		local sizes: {[number]: number} = {}
		for _, party in parties do sizes[#party] = (sizes[#party] or 0) + 1 end
		for i = #parties, 1, -1 do
			if count <= MAX_SEATS - size then break end
			local n = #parties[i]
			if sizes[n] <= math.floor(size/n) then continue end
			sizes[n] -= 1
			count -= n
			table.remove(parties, i)
		end
		local kept: {Seat} = {}
		for _, party in parties do table.move(party, 1, #party, #kept + 1, kept) end
		return nil, kept
	end
	local blue, red, remaining = {} :: {Seat}, {} :: {Seat}, {} :: {Seat}
	for i, party in parties do
		local count = blueCount[i]
		for j, seat in party do
			if count == nil then table.insert(remaining, seat)
			elseif j <= count then table.insert(blue, seat)
			else table.insert(red, seat) end
		end
	end
	local seats: {Seat} = {}
	for i = 1, side do
		-- MatchRoster.join assigns blue and red alternately.
		seats[2*i - 1], seats[2*i] = blue[i], red[i]
	end
	return seats, remaining
end

function Matchmaking.reduce(previous: State?, size: number, now: number, active: {Request},
	removed: {[string]: boolean}, reservation: () -> string, mode: string?): State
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
		local users = request.users
		if removed[request.token] or #users > size or total + #users > MAX_SEATS then continue end
		local unique: {[number]: boolean} = {}
		local conflict = false
		for _, user in users do
			if seen[user] or unique[user] then conflict = true; break end
			unique[user] = true
		end
		if conflict then continue end
		for _, user in users do
			local seat: Seat = {user = user, token = request.token, untilTime = now + LEASE}
			keep(seat)
			table.insert(result.waiting, seat)
		end
	end
	while #result.waiting >= size do
		local group, remaining = pick(result.waiting, size, mode == "Arena")
		result.waiting = remaining
		if not group then break end
		for _, seat in group do
			seat.confirmed = owners[seat.token] == true
		end
		reserve({id = reservation(), seats = group})
	end
	return result
end

return Matchmaking
