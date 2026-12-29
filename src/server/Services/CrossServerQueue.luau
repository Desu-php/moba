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
	cancelled: {[string]: number}, state: Matchmaking.State?,
}
type Search = {player: Player, token: string, pool: Pool, count: number, status: string?}
type MatchCallback = (string, {Player}, {number}, string) -> ()
type UpdateCallback = (Player, number, string?) -> ()
local Queue = {}

local function guid(): string
	return Http:GenerateGUID(false)
end

-- One coordinator per lobby. Batch all its players into a single operation
-- per active mode/size. No calls for idle pools, no network work on Heartbeat.
function Queue.new(onMatch: MatchCallback, onUpdate: UpdateCallback)
	local pools: {[string]: Pool} = {}
	local searches: {[Player]: Search} = {}
	local coordinator = {}

	local function notify(search: Search, count: number, status: string?)
		if searches[search.player] ~= search or (search.count == count and search.status == status) then return end
		search.count, search.status = count, status
		onUpdate(search.player, count, status)
	end

	function coordinator:leave(player: Player)
		local search = searches[player]
		if not search then return end
		searches[player] = nil
		search.pool.cancelled[search.token] = workspace:GetServerTimeNow() + 45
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

	function coordinator:join(player: Player, mode: string, size: number): boolean
		if player.Parent ~= Players or not Sizes.valid(mode, size) then return false end
		local key = mode .. "/" .. size
		local current = searches[player]
		if current and current.pool.key == key then return true end
		self:leave(player)
		if not pools[key] then
			pools[key] = {key = key, mode = mode, size = size, cancelled = {}, busy = false, nextPoll = 0, errors = 0}
		end
		local pool = pools[key]
		if pool.nextPoll == math.huge then pool.nextPoll = 0 end
		local search: Search = {player = player, token = guid(), pool = pool, count = 0}
		searches[player] = search
		notify(search, 1, nil)
		return true
	end

	local function consume(pool: Pool, state: Matchmaking.State, owned: {[string]: Search})
		local counts: {[string]: number} = {}
		for _, seat in state.waiting do counts[seat.token] = #state.waiting end
		for _, batch in state.batches do
			local users: {number}, group: {Player} = {}, {}
			local cancelled = false
			for _, seat in batch.seats do
				counts[seat.token] = #batch.seats
				table.insert(users, seat.user)
				local search = owned[seat.token]
				if not search then continue end
				if searches[search.player] ~= search or search.player.Parent ~= Players then
					cancelled = true
					continue
				end
				table.insert(group, search.player)
			end
			if batch.committed and #group > 0 then
				-- The response can cross a cancellation. Never send the remaining
				-- local players into a match we already know cannot fill.
				local retry = cancelled or (not studio and batch.committed <= workspace:GetServerTimeNow())
				for _, player in group do
					if not retry then notify(searches[player], pool.size, nil) end
					coordinator:leave(player)
					if retry then coordinator:join(player, pool.mode, pool.size) end
				end
				if not retry then onMatch(pool.mode, group, users, batch.id) end
			end
		end
		for token, search in owned do
			local count = counts[token]
			notify(search, count or 1, if count then nil else "Очередь занята. Повторяем поиск")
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
				owned[search.token] = search
			end
		end
		if not next(owned) and not next(removed) then
			pool.nextPoll = math.huge
			return
		end
		pool.busy = true
		local function update(previous: Matchmaking.State?): Matchmaking.State
			-- UpdateAsync may retry after a leave. Never renew the old token.
			local active: {Matchmaking.Request} = {}
			for token, search in owned do
				if searches[search.player] == search and search.player.Parent == Players then
					table.insert(active, {user = search.player.UserId, token = token})
				else
					removed[token] = true
				end
			end
			return Matchmaking.reduce(previous, pool.size, if studio then now else workspace:GetServerTimeNow(), active, removed, guid)
		end
		local ok, result = pcall(function()
			if studio then
				pool.state = update(pool.state)
				return pool.state
			end
			local map = Memory:GetHashMap("VillageMatchV1/" .. game.PlaceId)
			return map:UpdateAsync(pool.key, update, 60)
		end)
		pool.busy = false
		if not ok or not result then
			pool.errors = math.min(pool.errors + 1, 4)
			pool.nextPoll = workspace:GetServerTimeNow() + 2 ^ pool.errors + math.random()
			if pool.errors == 1 then warn("[Matchmaking] " .. pool.key .. ": " .. tostring(result)) end
			for _, search in owned do notify(search, search.count, "Нет связи с очередью. Повторяем поиск") end
			return
		end
		pool.errors = 0
		pool.nextPoll = if studio then now else workspace:GetServerTimeNow() + 1.5 + math.random() * .4
		for token in removed do pool.cancelled[token] = nil end
		consume(pool, result, owned)
	end

	function coordinator:step(now: number)
		for _, pool in pools do
			if not pool.busy and now >= pool.nextPoll then
				if studio then poll(pool, now) else task.spawn(poll, pool, now) end
			end
		end
	end
	Players.PlayerRemoving:Connect(function(player) coordinator:leave(player) end)
	return coordinator
end

return Queue
