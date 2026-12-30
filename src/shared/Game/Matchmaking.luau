--!strict
-- One atomic record per place. A party has one token, even while eligible
-- for nine formats. No network calls, clocks or mutations of previous state.
local Sizes = require("../Config/MatchSizes")
local Queue = require("./VillageQueue")
local Matchmaking = {}

export type Removal = "Cancel" | "Ack"
export type Side = "Blue" | "Red"
export type Request = {users: {number}, token: string, sides: {[number]: Side}?, mode: string, size: number}
export type Seat = {
	user: number, token: string, untilTime: number, confirmed: boolean?, side: Side?, filled: number?,
	mode: string, size: number,
}
export type Batch = {id: string, mode: string, seats: {Seat}, committed: number?}
export type State = {waiting: {Seat}, batches: {Batch}}
export type Fill = {count: number, blue: number, red: number}
export type Snapshot = {[string]: Fill}
type Party = {seats: {Seat}, blue: number, red: number, order: number}
type Format = {mode: string, size: number, key: string}
type Candidate = {
	format: Format, seats: {Seat}, blue: number, fixed: number, orders: {number},
}

local Timing = table.freeze({
	Lease = 15, Confirm = 7, Delivery = 35, Record = 60, Cancellation = 45,
	Active = 1.5, Jitter = 0.4, Idle = 5, Stale = 10, Timeout = 15, MaxBackoff = 16,
})
Matchmaking.Timing = Timing

-- Allow room for UUIDs, expirations and 64 two-player manifests under 32 KiB.
local MAX_SEATS = 128
local formats: {Format} = {}
for _, mode in {"SingleLane", "Arena"} do
	for _, size in Sizes.Options[mode] do
		table.insert(formats, {mode = mode, size = size, key = mode .. "/" .. size})
	end
end

function Matchmaking.valid(request: Request): boolean
	local mode, size = request.mode, request.size
	if not Queue.validSearch(mode, size, #request.users) then return false end
	if not request.sides or mode == "Arena" then return true end
	local blue, red = 0, 0
	for _, side in request.sides do
		if side == "Blue" then blue += 1
		elseif side == "Red" then red += 1
		else return false end
	end
	if size == 0 then
		-- An explicit side excludes Arena and requires enough allied seats.
		if blue + red == 0 then return true end
		return (blue == 0 or red == 0) and Queue.validSearch("SingleLane", 0, #request.users)
	end
	return blue <= size / 2 and red <= size / 2
end

local function group(waiting: {Seat}, now: number): {Party}
	local parties: {Party} = {}
	local byToken: {[string]: Party} = {}
	for i, seat in waiting do
		if seat.untilTime <= now then continue end
		local party = byToken[seat.token]
		if not party then
			local fresh: Party = {seats = {}, blue = 0, red = 0, order = i}
			byToken[seat.token] = fresh
			table.insert(parties, fresh)
			party = fresh
		end
		if seat.side == "Blue" then party.blue += 1 end
		if seat.side == "Red" then party.red += 1 end
		table.insert(party.seats, seat)
	end
	return parties
end

local function eligible(parties: {Party}, format: Format): {Party}
	local fixed, preferred, any = {} :: {Party}, {} :: {Party}, {} :: {Party}
	for _, party in parties do
		local first = party.seats[1]
		if first.mode ~= "Any" and first.mode ~= format.mode then continue end
		if first.size ~= 0 then
			if first.size == format.size then table.insert(fixed, party) end
			continue
		end
		if format.mode == "Arena" then
			if party.blue + party.red > 0 or #party.seats > format.size then continue end
		elseif #party.seats > format.size / 2 then continue end
		table.insert(if first.mode == "Any" then any else preferred, party)
	end
	-- Don't make a nearly full explicit queue wait behind players who can
	-- play other formats. Stable order within each preference group.
	table.move(preferred, 1, #preferred, #fixed + 1, fixed)
	table.move(any, 1, #any, #fixed + 1, fixed)
	return fixed
end

-- Bounded knapsack over two teams, not over combinations of players.
-- For each party also remember the largest legal lineup that includes it.
-- This keeps ten players on the same 1v1 side at 1/2, not 10/2.
local function pick(parties: {Party}, format: Format, progress: {[string]: number}?): Candidate?
	if #parties == 0 then return nil end
	local size, arena = format.size, format.mode == "Arena"
	local side = size / 2
	local best: {[number]: number} = {}
	local choice: {[number]: number} = {}
	local function index(i: number, blue: number, red: number): number
		return (i * (side + 1) + blue) * (side + 1) + red
	end
	local function fit(i: number, blue: number, red: number): number
		if blue + red == 0 then return size end
		if i > #parties then return size - blue - red end
		local key = index(i, blue, red)
		if best[key] then return best[key] end
		local party = parties[i]
		local n = #party.seats
		-- Only explicit circles may put friends on opposing teams.
		local allies = not arena and n <= side and (party.blue == 0 or party.red == 0)
		local first, second = math.max(blue, red), math.min(blue, red)
		local score = 0
		for count = math.min(n, first), math.max(0, n - second), -1 do
			if allies and count ~= n and count ~= 0 then continue end
			local b = if blue >= red then count else n - count
			if b < party.blue or n - b < party.red then continue end
			local total = fit(i + 1, blue - b, red - (n - b))
			if total > score then
				score, choice[key] = total, b
				if score == size then return size end
			end
		end
		if progress and score > 0 then
			local token = party.seats[1].token
			progress[token] = math.max(progress[token] or 0, score)
		end
		local skip = fit(i + 1, blue, red)
		if skip > score then score, choice[key] = skip, nil end
		best[key] = score
		return score
	end
	local total = fit(1, side, side)
	if total == 0 then return nil end
	local blue, red = {} :: {Seat}, {} :: {Seat}
	local fixed, orders = 0, {} :: {number}
	for i, party in parties do
		local count = choice[index(i, side - #blue, side - #red)]
		if count == nil then continue end
		table.insert(orders, party.order)
		if party.seats[1].size > 0 then fixed += #party.seats end
		local flexibleBlue = count - party.blue
		for _, seat in party.seats do
			if seat.side == "Blue" then table.insert(blue, seat)
			elseif not seat.side and flexibleBlue > 0 then
				flexibleBlue -= 1
				table.insert(blue, seat)
			else table.insert(red, seat) end
		end
		if #blue + #red == total then break end
	end
	local seats: {Seat} = {}
	for i = 1, math.max(#blue, #red) do
		-- MatchRoster.join assigns blue and red alternately in a full match.
		if blue[i] then table.insert(seats, blue[i]) end
		if red[i] then table.insert(seats, red[i]) end
	end
	table.sort(orders)
	return {format = format, seats = seats, blue = #blue, fixed = fixed, orders = orders}
end

local function ahead(a: Candidate, b: Candidate): boolean
	local n, m = a.format.size, b.format.size
	local left, right = n - #a.seats, m - #b.seats
	if left ~= right then return left < right end
	if left > 0 and n ~= m then return n > m end
	-- On a complete roster, prefer filling a single vacancy in a specific
	-- queue over diverting those flexible players to a new standalone game.
	if (n - a.fixed == 1) ~= (m - b.fixed == 1) then return n - a.fixed == 1 end
	if a.fixed * m ~= b.fixed * n then return a.fixed * m > b.fixed * n end
	-- A flexible player may be the oldest member of both lineups. Compare
	-- the first distinct queue position instead of breaking that tie by mode.
	for i = 1, math.min(#a.orders, #b.orders) do
		if a.orders[i] ~= b.orders[i] then return a.orders[i] < b.orders[i] end
	end
	if n ~= m then return n > m end
	-- For simultaneous unrestricted entries, a duel goes to Arena, and
	-- four or more friends get the largest feasible team game.
	return a.format.mode == (if n == 2 then "Arena" else "SingleLane")
end

local function choose(parties: {Party}, progress: {[string]: number}?, used: {[string]: boolean}?): Candidate?
	local best: Candidate? = nil
	for _, format in formats do
		if used and used[format.key] then continue end
		local candidate = pick(eligible(parties, format), format, progress)
		if candidate and (not best or ahead(candidate, best)) then best = candidate end
	end
	return best
end

-- Each flexible ticket appears on at most one sign. Project a possible
-- lineup, not the sum of overlapping eligibility sets. This never locks a
-- choice and never exposes tokens, server IDs or user IDs to spectators.
function Matchmaking.snapshot(state: State?, now: number): Snapshot
	local result: Snapshot = {}
	for _, format in formats do result[format.key] = {count = 0, blue = 0, red = 0} end
	if not state then return result end
	local parties = group(state.waiting, now)
	local used: {[string]: boolean} = {}
	while #parties > 0 do
		local candidate = choose(parties, nil, used)
		if not candidate then break end
		local key = candidate.format.key
		used[key] = true
		local row = result[key]
		local selected: {[string]: boolean} = {}
		for _, seat in candidate.seats do selected[seat.token] = true end
		row.count = #candidate.seats
		if candidate.format.mode == "SingleLane" then
			row.blue, row.red = candidate.blue, row.count - candidate.blue
		end
		local remaining: {Party} = {}
		for _, party in parties do
			if not selected[party.seats[1].token] then table.insert(remaining, party) end
		end
		parties = remaining
	end
	return result
end

-- Leave space for a complementary party even under a one-sided surge.
-- Evict surplus shapes first. Evicted requests remain active at their
-- source, receive "busy", and return on a later poll with the same token.
local function headroom(parties: {Party}, waiting: {Seat}): {Seat}
	local limit = MAX_SEATS - Sizes.Options.SingleLane[#Sizes.Options.SingleLane]
	if #waiting <= limit then return waiting end
	local function shape(p: Party): string
		local s = p.seats[1]
		return table.concat({s.mode, s.size, #p.seats, p.blue, p.red}, "/")
	end
	local counts: {[string]: number} = {}
	for _, p in parties do
		local key = shape(p)
		counts[key] = (counts[key] or 0) + 1
	end
	local count = #waiting
	for i = #parties, 1, -1 do
		if count <= limit then break end
		local p = parties[i]
		local key, n = shape(p), #p.seats
		local available = counts[key]
		local size = if p.seats[1].size == 0 then MAX_SEATS - limit else p.seats[1].size
		if available * n <= size and available * math.max(p.blue, p.red) <= size / 2 then continue end
		counts[key] -= 1
		count -= n
		table.remove(parties, i)
	end
	while count > limit do
		count -= #parties[#parties].seats
		table.remove(parties)
	end
	local kept: {Seat} = {}
	for _, p in parties do table.move(p.seats, 1, #p.seats, #kept + 1, kept) end
	return kept
end

function Matchmaking.reduce(previous: State?, now: number, active: {Request},
	removed: {[string]: Removal}, reservation: () -> string): State
	local result: State = {waiting = {}, batches = {}}
	local owners: {[string]: boolean} = {}
	local seen: {[number]: boolean} = {}
	local tokens: {[string]: boolean} = {}
	local total = 0
	for _, request in active do owners[request.token] = true end
	local function renew(seat: Seat): Seat?
		if removed[seat.token] or seat.untilTime <= now then return nil end
		local updated = table.clone(seat)
		updated.filled = nil
		if owners[seat.token] then
			updated.untilTime, updated.confirmed = now + Timing.Lease, true
		end
		return updated
	end
	local function keep(seat: Seat)
		seen[seat.user], tokens[seat.token] = true, true
		total += 1
	end
	local function reserve(batch: Batch)
		for _, seat in batch.seats do
			-- Each source must confirm its own live seats in this reservation.
			if not seat.confirmed or seat.untilTime <= now + Timing.Lease - Timing.Confirm then
				table.insert(result.batches, batch)
				return
			end
		end
		batch.committed = now + Timing.Delivery
		for _, seat in batch.seats do seat.confirmed = nil end
		table.insert(result.batches, batch)
	end
	if previous then
		for _, batch in previous.batches do
			if batch.committed then
				-- Keep the complete manifest until every server has seen it.
				if batch.committed <= now then continue end
				local pending, aborted = false, false
				local copy: {Seat} = {}
				for _, seat in batch.seats do
					-- A leave can cross the successful commit response. If it
					-- reaches this ledger before another village reads, that
					-- village must keep searching with its original ticket.
					-- Already started teleports cannot be recalled here.
					if removed[seat.token] == "Cancel" then aborted = true; break end
					local updated = table.clone(seat)
					if removed[seat.token] == "Ack" then updated.untilTime = 0 end
					if updated.untilTime ~= 0 then pending = true end
					table.insert(copy, updated)
				end
				if pending and not aborted then
					for _, seat in copy do keep(seat) end
					table.insert(result.batches, {id = batch.id, mode = batch.mode, seats = copy, committed = batch.committed})
				end
				continue
			end
			local live: {Seat} = {}
			for _, seat in batch.seats do
				local updated = renew(seat)
				if updated then keep(updated); table.insert(live, updated) end
			end
			if #live == #batch.seats then
				reserve({id = batch.id, mode = batch.mode, seats = live})
			else
				-- A cancellation or expired lease returns the surviving parties
				-- to the front with their original filters and side choices.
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
		if removed[request.token] or tokens[request.token] or total + #users > MAX_SEATS then continue end
		if not Matchmaking.valid(request) then continue end
		local unique: {[number]: boolean} = {}
		local conflict = false
		for _, user in users do
			if seen[user] or unique[user] then conflict = true; break end
			unique[user] = true
		end
		if conflict then continue end
		for _, user in users do
			local side: Side? = if request.mode ~= "Arena" and request.sides then request.sides[user] else nil
			local seat: Seat = {
				user = user, token = request.token, untilTime = now + Timing.Lease, side = side,
				mode = request.mode, size = request.size,
			}
			keep(seat)
			table.insert(result.waiting, seat)
		end
	end
	while #result.waiting > 0 do
		local parties = group(result.waiting, now)
		local progress: {[string]: number} = {}
		local candidate = choose(parties, progress, nil)
		if not candidate or #candidate.seats ~= candidate.format.size then
			result.waiting = headroom(parties, result.waiting)
			for _, seat in result.waiting do
				seat.filled, seat.confirmed = progress[seat.token], nil
			end
			break
		end
		local selected: {[string]: boolean} = {}
		for _, seat in candidate.seats do
			selected[seat.token] = true
			seat.confirmed = owners[seat.token] == true
		end
		local remaining: {Seat} = {}
		for _, seat in result.waiting do
			if not selected[seat.token] then table.insert(remaining, seat) end
		end
		result.waiting = remaining
		reserve({id = reservation(), mode = candidate.format.mode, seats = candidate.seats})
	end
	return result
end

return Matchmaking
