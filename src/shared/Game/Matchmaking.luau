--!strict
-- One atomic record per place + mode + size. No Roblox calls in the reducer.
-- Only entries owned by the calling server have their lease renewed.
local Matchmaking = {}
-- The source creates one unique search token per immutable list, including
-- solos. The same lease, acknowledgement and cancellation cover every seat.
export type Side = "Blue" | "Red"
export type Request = {users: {number}, token: string, sides: {[number]: Side}?}
export type Seat = {user: number, token: string, untilTime: number, confirmed: boolean?, side: Side?, filled: number?}
export type Batch = {id: string, seats: {Seat}, committed: number?}
export type State = {waiting: {Seat}, batches: {Batch}}
type Party = {seats: {Seat}, blue: number, red: number}

-- Leave headroom under MemoryStore's 32 KiB value limit, even in 2-player pools.
local MAX_SEATS = 128
local LEASE, ACK_WINDOW, DELIVERY = 15, 7, 35

function Matchmaking.validSides(sides: {[number]: Side}?, size: number): boolean
	if not sides then return true end
	local blue, red = 0, 0
	for _, side in sides do
		if side == "Blue" then blue += 1
		elseif side == "Red" then red += 1
		else return false end
	end
	return blue <= size / 2 and red <= size / 2
end

-- Try whole parties in queue order. When no match fits, the same search also
-- finds the largest compatible roster containing each waiting party. A queue
-- of ten Blue players searching for 1v1 still shows 1/2 for each of them.
local function pick(waiting: {Seat}, size: number, arena: boolean): ({Seat}?, {Seat})
	local parties: {Party} = {}
	local byToken: {[string]: Party} = {}
	for _, seat in waiting do
		local party = byToken[seat.token]
		if not party then
			local fresh: Party = {seats = {}, blue = 0, red = 0}
			byToken[seat.token] = fresh
			table.insert(parties, fresh)
			party = fresh
		end
		if seat.side == "Blue" then party.blue += 1 end
		if seat.side == "Red" then party.red += 1 end
		table.insert(party.seats, seat)
	end
	local side = size / 2
	-- At most #parties * (side + 1)^2 states, even for a one-sided surge.
	local best: {[number]: number} = {}
	local filled: {[number]: number} = {}
	local blueCount: {[number]: number} = {}
	local function fit(i: number, blue: number, red: number): number
		if blue + red == 0 then return size end
		if i > #parties then return size - blue - red end
		local key = (i * (side + 1) + blue) * (side + 1) + red
		if best[key] then return best[key] end
		local party = parties[i]
		local n = #party.seats
		-- Friends are allies by default. They can deliberately choose opposing
		-- pads, including for a duel, without splitting their reservation.
		local allies = not arena and n <= side and (party.blue == 0 or party.red == 0)
		local first, second = math.max(blue, red), math.min(blue, red)
		local score = 0
		for count = math.min(n, first), math.max(0, n - second), -1 do
			if allies and count ~= n and count ~= 0 then continue end
			local b = if blue >= red then count else n - count
			if b < party.blue or n - b < party.red then continue end
			score = math.max(score, fit(i + 1, blue - b, red - (n - b)))
			if score == size then
				blueCount[i] = b
				return size
			end
		end
		filled[i] = math.max(filled[i] or 0, score)
		best[key] = math.max(score, fit(i + 1, blue, red))
		return best[key]
	end
	if fit(1, side, side) < size then
		for i, party in parties do
			for _, seat in party.seats do seat.filled = filled[i] end
		end
		-- A full record of incompatible parties (e.g. duos for 3v3)
		-- would otherwise prevent the missing solos from ever entering.
		-- Keep the oldest useful groups of every size AND side composition.
		local count = #waiting
		if count <= MAX_SEATS - size then return nil, waiting end
		local function shape(party: Party): number
			return (#party.seats * (side + 1) + party.blue) * (side + 1) + party.red
		end
		local sizes: {[number]: number} = {}
		for _, party in parties do
			local key = shape(party)
			sizes[key] = (sizes[key] or 0) + 1
		end
		for i = #parties, 1, -1 do
			if count <= MAX_SEATS - size then break end
			local party = parties[i]
			local key, n = shape(party), #party.seats
			local copies = sizes[key]
			if copies*n <= size and copies*party.blue <= side and copies*party.red <= side then continue end
			sizes[key] -= 1
			count -= n
			table.remove(parties, i)
		end
		-- Even distinct enough parties can fill a record without forming
		-- a match. Leave room for any missing group on the next poll.
		while count > MAX_SEATS - size do
			count -= #parties[#parties].seats
			table.remove(parties)
		end
		local kept: {Seat} = {}
		for _, party in parties do table.move(party.seats, 1, #party.seats, #kept + 1, kept) end
		return nil, kept
	end
	local blue, red, remaining = {} :: {Seat}, {} :: {Seat}, {} :: {Seat}
	for i, party in parties do
		local count = blueCount[i]
		local flexibleBlue = (count or 0) - party.blue
		for _, seat in party.seats do
			if count == nil then table.insert(remaining, seat)
			elseif seat.side == "Blue" then table.insert(blue, seat)
			elseif not seat.side and flexibleBlue > 0 then
				flexibleBlue -= 1
				table.insert(blue, seat)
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
		local updated: Seat = {user = seat.user, token = seat.token, untilTime = seat.untilTime, confirmed = seat.confirmed, side = seat.side}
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
					table.insert(copy, {user = seat.user, token = seat.token, side = seat.side, untilTime = if delivered then 0 else seat.untilTime})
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
		if mode ~= "Arena" and not Matchmaking.validSides(request.sides, size) then continue end
		local unique: {[number]: boolean} = {}
		local conflict = false
		for _, user in users do
			if seen[user] or unique[user] then conflict = true; break end
			unique[user] = true
		end
		if conflict then continue end
		for _, user in users do
			local side: Side? = if mode ~= "Arena" and request.sides then request.sides[user] else nil
			local seat: Seat = {user = user, token = request.token, untilTime = now + LEASE, side = side}
			keep(seat)
			table.insert(result.waiting, seat)
		end
	end
	while #result.waiting > 0 do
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
