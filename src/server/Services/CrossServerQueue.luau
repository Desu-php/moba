--!strict
local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local Memory = game:GetService("MemoryStoreService")
local studio = game:GetService("RunService"):IsStudio()
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Matchmaking = require(Shared.Game.Matchmaking)
local Timing = Matchmaking.Timing

type Search = {members: {Player}, request: Matchmaking.Request, order: number, count: number, status: string?}
type MatchCallback = (string, {Player}, {number}, string, number) -> ()
type UpdateCallback = (Player, number, string?) -> ()
type Validator = ({Player}) -> boolean
type SnapshotCallback = (Matchmaking.Snapshot?) -> ()
local Queue = {observe=function(_p:Player, _key:string, _value:any?) end}

local function guid(): string
	return Http:GenerateGUID(false)
end

local function unchanged(search: Search, member: Player): boolean
	if search.request.mode == "Arena" then return true end
	local sides = search.request.sides
	return member:GetAttribute("QueueSide") == (if sides then sides[member.UserId] else nil)
end

-- One coordinator per lobby. All active filters share one UpdateAsync and
-- one delivery ledger. Idle villages only read an occasional public summary.
function Queue.new(onMatch: MatchCallback, onUpdate: UpdateCallback, validGroup: Validator?, onSnapshot: SnapshotCallback?)
	local searches: {[Player]: Search} = {}
	local retired: {[string]: {expires: number, reason: Matchmaking.Removal}} = {}
	local localState: Matchmaking.State? = nil
	local last: Matchmaking.Snapshot? = nil
	local expires, nextRead, nextWrite = 0, 0, 0
	local generation, timeout, errors, order = 0, 0, 0, 0
	local busy, reading = false, false
	local coordinator = {}

	local function current(search: Search): boolean
		for _, member in search.members do
			if searches[member] ~= search or member.Parent ~= Players or not unchanged(search, member) then return false end
		end
		return not validGroup or validGroup(search.members)
	end

	local function notify(search: Search, count: number, status: string?)
		if searches[search.members[1]] ~= search or (search.count == count and search.status == status) then return end
		search.count, search.status = count, status
		for _, member in search.members do onUpdate(member, count, status) end
	end

	local function publish(snapshot: Matchmaking.Snapshot?)
		if not onSnapshot then return end
		if last and snapshot then
			local changed = false
			for key, row in snapshot do
				local before = last[key]
				if row.count ~= before.count or row.red ~= before.red or row.blue ~= before.blue then
					changed = true
					break
				end
			end
			if not changed then return end
		elseif last == nil and snapshot == nil and expires < 0 then return end
		last = snapshot
		if not snapshot then expires = -1 end
		onSnapshot(snapshot)
	end

	local function retire(search: Search, reason: Matchmaking.Removal)
		for _, member in search.members do searches[member] = nil end
		retired[search.request.token] = {expires = workspace:GetServerTimeNow() + Timing.Cancellation, reason = reason}
	end

	function coordinator:leave(player: Player)
		local search = searches[player]
		if search then retire(search, "Cancel") end
	end

	function coordinator:clear()
		for player in searches do self:leave(player) end
		generation += 1
		busy, nextRead, nextWrite, errors = false, 0, 0, 0
		if studio then
			localState = nil
			table.clear(retired)
		end
		publish(nil)
	end

	function coordinator:joinGroup(members: {Player}, mode: string, size: number): boolean
		if #members == 0 then return false end
		local users: {number} = {}
		for _, member in members do
			if member.Parent ~= Players or table.find(users, member.UserId) then return false end
			table.insert(users, member.UserId)
		end
		if validGroup and not validGroup(members) then return false end
		local previous = searches[members[1]]
		if previous and previous.request.mode == mode and previous.request.size == size and #previous.members == #members then
			local same = true
			for _, member in members do
				if searches[member] ~= previous or not unchanged(previous, member) then same = false; break end
			end
			if same then return true end
		end
		-- Capture by user ID. The side choices and filter are immutable for
		-- the lifetime of a token, even if GetPlayers changes its order.
		local sides: {[number]: Matchmaking.Side} = {}
		if mode ~= "Arena" then
			for _, member in members do
				local side = member:GetAttribute("QueueSide")
				if side ~= nil then sides[member.UserId] = side :: Matchmaking.Side end
			end
		end
		local request: Matchmaking.Request = {users = users, token = guid(), sides = sides, mode = mode, size = size}
		if not Matchmaking.valid(request) then return false end
		-- The first real search must not wait for a stalled read of the
		-- public signs. Invalidate that read only, never an in-flight write.
		if busy and reading then
			generation += 1
			busy = false
		end
		for _, member in members do self:leave(member) end
		order += 1
		local search: Search = {members = table.clone(members), request = request, order = order, count = 0}
		for _, member in members do searches[member] = search end
		notify(search, #members, nil)
		return true
	end

	function coordinator:join(player: Player, mode: string, size: number): boolean
		return self:joinGroup({player}, mode, size)
	end

	local function consume(state: Matchmaking.State, owned: {[string]: Search})
		local counts: {[string]: number?} = {}
		for _, seat in state.waiting do counts[seat.token] = seat.filled end
		for _, batch in state.batches do
			local users: {number}, group: {Player} = {}, {}
			local invalid = false
			local selected: {[string]: Search} = {}
			for _, seat in batch.seats do
				counts[seat.token] = #batch.seats
				table.insert(users, seat.user)
				local search = owned[seat.token]
				if not search then
					local closed = retired[seat.token]
					if closed and closed.reason == "Cancel" then invalid = true end
					continue
				end
				local index = table.find(search.request.users, seat.user)
				if not index then invalid = true; continue end
				selected[seat.token] = search
				table.insert(group, search.members[index])
			end
			if batch.committed and #group > 0 then
				for token, search in selected do
					if not current(search) then
						invalid = true
						selected[token] = nil
					end
				end
				-- Never send a partial local group after a leave or a late
				-- response. Retry with the original filter, not the proposed mode.
				local retry = invalid or (not studio and batch.committed <= workspace:GetServerTimeNow())
				for _, search in selected do
					if not retry then notify(search, #users, nil) end
					retire(search, if retry then "Cancel" else "Ack")
					if retry then coordinator:joinGroup(search.members, search.request.mode, search.request.size) end
				end
				-- All villages share the original delivery deadline. A slow
				-- response must never grant another full teleport window.
				if not retry then onMatch(batch.mode, group, users, batch.id, batch.committed) end
			end
		end
		for token, search in owned do
			local count = counts[token]
			notify(search, count or #search.members, if count then nil else "Очередь занята. Повторяем поиск")
		end
	end

	local function poll(now: number, idle: boolean, version: number)
		local removed: {[string]: Matchmaking.Removal} = {}
		for token, closed in retired do
			if closed.expires > now then removed[token] = closed.reason else retired[token] = nil end
		end
		local owned: {[string]: Search} = {}
		for _, search in searches do owned[search.request.token] = search end
		local function update(previous: Matchmaking.State?): Matchmaking.State?
			if generation ~= version then return nil end
			-- UpdateAsync may retry after a leave. Never renew the old token.
			local active: {Matchmaking.Request} = {}
			for token, search in owned do
				if current(search) then
					table.insert(active, search.request)
				else
					removed[token] = "Cancel"
				end
			end
			table.sort(active, function(a, b) return owned[a.token].order < owned[b.token].order end)
			return Matchmaking.reduce(previous, if studio then now else workspace:GetServerTimeNow(), active, removed, guid)
		end
		local ok, result = pcall(function(): Matchmaking.State?
			if studio then
				if not idle then localState = update(localState) end
				return localState
			end
			-- Do not mix manifests with the old per-format record schema.
			local map = Memory:GetHashMap("VillageMatchV4/" .. game.PlaceId)
			if idle then return map:GetAsync("All") end
			return map:UpdateAsync("All", update, Timing.Record)
		end)
		if generation ~= version then return end
		busy = false
		local at = if studio then now else workspace:GetServerTimeNow()
		if not ok or (not idle and not result) then
			errors = math.min(errors + 1, Timing.MaxBackoff)
			nextRead = at + math.min(2 ^ errors, Timing.MaxBackoff) + math.random()
			if not idle then nextWrite = nextRead end
			if errors == 1 then warn("[Matchmaking] " .. tostring(result)) end
			publish(nil)
			for _, search in owned do
				if errors == 1 then
					for _, p in search.members do Queue.observe(p, "Memory", "Queue") end
				end
				notify(search, #search.members, "Нет связи с очередью. Повторяем поиск")
			end
			return
		end
		errors, expires = 0, at + Timing.Stale
		nextRead = at + Timing.Idle + math.random() * Timing.Jitter
		if onSnapshot then publish(Matchmaking.snapshot(result, at)) end
		if not idle and result then
			nextWrite = if studio then now else at + Timing.Active + math.random() * Timing.Jitter
			consume(result, owned)
			for token in removed do retired[token] = nil end
		end
	end

	function coordinator:step(now: number)
		if last and now >= expires then publish(nil) end
		if busy and now >= timeout then
			-- A suspended service call must not own the ledger indefinitely.
			-- Reuse tokens and ignore both late transforms and replies.
			generation += 1
			busy = false
		end
		if busy then return end
		local idle = next(searches) == nil and next(retired) == nil
		if idle then
			if not onSnapshot or now < nextRead then return end
			if #Players:GetPlayers() == 0 then
				nextRead = now + Timing.Idle
				return
			end
		elseif now < nextWrite then return end
		busy, reading, timeout = true, idle, now + Timing.Timeout
		if studio then poll(now, idle, generation) else task.spawn(poll, now, idle, generation) end
	end
	return coordinator
end

return Queue
