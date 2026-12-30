--!strict
local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local Memory = game:GetService("MemoryStoreService")
local studio = game:GetService("RunService"):IsStudio()
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Sizes = require(Shared.Config.MatchSizes)
local Matchmaking = require(Shared.Game.Matchmaking)

type Pool = {
	mode: string, size: number, key: string, nextPoll: number, busy: boolean, errors: number,
	generation: number, timeout: number,
	cancelled: {[string]: number}, state: Matchmaking.State?,
}
type Search = {members: {Player}, request: Matchmaking.Request, pool: Pool, order: number, count: number, status: string?}
type MatchCallback = (string, {Player}, {number}, string) -> ()
type UpdateCallback = (Player, number, string?) -> ()
type Validator = ({Player}) -> boolean
local Queue = {observe=function(_p:Player, _key:string, _value:any?) end}

local function guid(): string
	return Http:GenerateGUID(false)
end

local function unchanged(search: Search, member: Player): boolean
	if search.pool.mode == "Arena" then return true end
	local sides = search.request.sides
	return member:GetAttribute("QueueSide") == (if sides then sides[member.UserId] else nil)
end

-- One coordinator per lobby. Batch all its players into a single operation
-- per active mode/size. No calls for idle pools, no network work on Heartbeat.
function Queue.new(onMatch: MatchCallback, onUpdate: UpdateCallback, validGroup: Validator?)
	local pools: {[string]: Pool} = {}
	local searches: {[Player]: Search} = {}
	local order = 0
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

	function coordinator:leave(player: Player)
		local search = searches[player]
		if not search then return end
		for _, member in search.members do searches[member] = nil end
		search.pool.cancelled[search.request.token] = workspace:GetServerTimeNow() + 45
	end

	function coordinator:clear()
		for player in searches do self:leave(player) end
		if studio then
			for _, pool in pools do
				pool.state, pool.nextPoll = nil, math.huge
				table.clear(pool.cancelled)
			end
		end
	end

	function coordinator:joinGroup(members: {Player}, mode: string, size: number): boolean
		if #members == 0 or not Sizes.valid(mode, size) or #members > size then return false end
		local users: {number} = {}
		for _, member in members do
			if member.Parent ~= Players or table.find(users, member.UserId) then return false end
			table.insert(users, member.UserId)
		end
		if validGroup and not validGroup(members) then return false end
		local key = mode .. "/" .. size
		local previous = searches[members[1]]
		if previous and previous.pool.key == key and #previous.members == #members then
			local same = true
			for _, member in members do
				if searches[member] ~= previous or not unchanged(previous, member) then same = false; break end
			end
			if same then return true end
		end
		-- Capture by user ID: GetPlayers order can change between polls, and
		-- the selected sides must remain immutable for the lifetime of a token.
		local sides: {[number]: Matchmaking.Side} = {}
		if mode == "SingleLane" then
			for _, member in members do
				local side = member:GetAttribute("QueueSide")
				if side ~= nil then sides[member.UserId] = side :: Matchmaking.Side end
			end
			if not Matchmaking.validSides(sides, size) then return false end
		end
		for _, member in members do self:leave(member) end
		if not pools[key] then
			pools[key] = {key = key, mode = mode, size = size, cancelled = {}, busy = false, nextPoll = 0,
				errors = 0, generation = 0, timeout = 0}
		end
		local pool = pools[key]
		if pool.nextPoll == math.huge then pool.nextPoll = 0 end
		order += 1
		local search: Search = {members = table.clone(members), request = {users = users, token = guid(), sides = sides},
			pool = pool, order = order, count = 0}
		for _, member in members do searches[member] = search end
		notify(search, #members, nil)
		return true
	end

	function coordinator:join(player: Player, mode: string, size: number): boolean
		return self:joinGroup({player}, mode, size)
	end

	local function consume(pool: Pool, state: Matchmaking.State, owned: {[string]: Search})
		local counts: {[string]: number?} = {}
		for _, seat in state.waiting do counts[seat.token] = seat.filled end
		for _, batch in state.batches do
			local users: {number}, group: {Player} = {}, {}
			local cancelled = false
			local selected: {[string]: Search} = {}
			for _, seat in batch.seats do
				counts[seat.token] = #batch.seats
				table.insert(users, seat.user)
				local search = owned[seat.token]
				if not search then
					if pool.cancelled[seat.token] then cancelled = true end
					continue
				end
				local index = table.find(search.request.users, seat.user)
				if not index then cancelled = true; continue end
				selected[seat.token] = search
				table.insert(group, search.members[index])
			end
			if batch.committed and #group > 0 then
				for token, search in selected do
					if not current(search) then
						cancelled = true
						selected[token] = nil
					end
				end
				-- The response can cross a cancellation. Never send the remaining
				-- local players into a match we already know cannot fill.
				local retry = cancelled or (not studio and batch.committed <= workspace:GetServerTimeNow())
				for _, search in selected do
					if not retry then notify(search, pool.size, nil) end
					coordinator:leave(search.members[1])
					if retry then coordinator:joinGroup(search.members, pool.mode, pool.size) end
				end
				if not retry then onMatch(pool.mode, group, users, batch.id) end
			end
		end
		for token, search in owned do
			local count = counts[token]
			notify(search, math.min(pool.size, count or #search.members), if count then nil else "Очередь занята. Повторяем поиск")
		end
	end

	local function poll(pool: Pool, now: number)
		local removed: {[string]: boolean} = {}
		for token, expires in pool.cancelled do
			if expires > now then removed[token] = true else pool.cancelled[token] = nil end
		end
		local owned: {[string]: Search} = {}
		for _, search in searches do
			if search.pool == pool then
				owned[search.request.token] = search
			end
		end
		if not next(owned) and not next(removed) then
			pool.nextPoll = math.huge
			return
		end
		pool.busy = true
		pool.timeout = now + 15
		local generation = pool.generation
		local function update(previous: Matchmaking.State?): Matchmaking.State?
			if pool.generation ~= generation then return nil end
			-- UpdateAsync may retry after a leave. Never renew the old token.
			local active: {Matchmaking.Request} = {}
			for token, search in owned do
				if current(search) then
					table.insert(active, search.request)
				else
					removed[token] = true
				end
			end
			-- Dictionary iteration order must not pick the host or queue priority.
			table.sort(active, function(a, b) return owned[a.token].order < owned[b.token].order end)
			return Matchmaking.reduce(previous, pool.size, if studio then now else workspace:GetServerTimeNow(), active, removed, guid, pool.mode)
		end
		local ok, result = pcall(function()
			if studio then
				pool.state = update(pool.state)
				return pool.state
			end
			-- V2 ignores pad choices. Do not let it reshuffle these seats during rollout.
			local map = Memory:GetHashMap("VillageMatchV3/" .. game.PlaceId)
			return map:UpdateAsync(pool.key, update, 60)
		end)
		if pool.generation ~= generation then return end
		pool.busy = false
		if not ok or not result then
			pool.errors = math.min(pool.errors + 1, 4)
			pool.nextPoll = workspace:GetServerTimeNow() + 2 ^ pool.errors + math.random()
			if pool.errors == 1 then warn("[Matchmaking] " .. pool.key .. ": " .. tostring(result)) end
			for _, search in owned do
				if pool.errors==1 then
					for _,p in search.members do Queue.observe(p,"Memory","Queue") end
				end
				notify(search, search.count, "Нет связи с очередью. Повторяем поиск")
			end
			return
		end
		pool.errors = 0
		pool.nextPoll = if studio then now else workspace:GetServerTimeNow() + 1.5 + math.random() * .4
		consume(pool, result, owned)
		for token in removed do pool.cancelled[token] = nil end
	end

	function coordinator:step(now: number)
		for _, pool in pools do
			-- A suspended service call must not own the pool indefinitely.
			-- Renew the same tokens and ignore both late transforms and replies.
			if pool.busy and now >= pool.timeout then
				pool.generation += 1
				pool.busy = false
			end
			if not pool.busy and now >= pool.nextPoll then
				if studio then poll(pool, now) else task.spawn(poll, pool, now) end
			end
		end
	end
	return coordinator
end

return Queue
