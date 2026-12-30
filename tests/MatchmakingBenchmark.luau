--!nocheck
-- Executed by tests/run-matchmaking.ps1 -CompareWithBaseline. The baseline
-- reducer comes from the audited pre-change Git commit, outside production.
local baseline = (function()
-- MODULE Baseline
end)()
local live = require("../src/shared/Game/Matchmaking")
local sizes = require("../src/shared/Config/MatchSizes")
local formats = {}
for _, mode in {"SingleLane", "Arena"} do
	for _, size in sizes.Options[mode] do
		table.insert(formats, {key = mode.."/"..size, mode = mode, size = size})
	end
end
local all = {{key = "All"}}
local serial = 0
local function uuid()
	serial += 1
	return "match-"..serial
end

-- One entrant per simulated second. Village i polls at t=0,2,4,... in
-- fixed order. Entries rotate through the nine pads on the old client.
-- In Mixed only every second entrant accepts Quick. The arrival trace,
-- server, ticket and initial preference of every other player are identical.
local function simulate(n, policy, interval)
	interval = interval or 1
	local horizon = (n-1)*interval + 1
	local records, actors, delivered, uses = {}, {}, {}, {}
	local legacy = policy == "Legacy"
	for i = 1, 3 do actors[i] = {requests = {}, ack = {}} end
	for i = 1, n do
		local preset = formats[(i-1) % #formats + 1]
		local actor = actors[(i-1 + math.floor((i-1) / #formats)) % #actors + 1]
		local quick = policy == "Quick" or (policy == "Mixed" and i % 2 == 0)
		local r = {
			users = {i}, token = "ticket-"..i,
			mode = if quick then "Any" else preset.mode,
			size = if quick then 0 else preset.size,
		}
		if policy == "Duel" or policy == "Four" then
			r.mode, r.size = "Arena", if policy == "Duel" then 2 else 4
		elseif policy == "Split" then
			r.mode, r.size = if i % 2 == 1 then "Arena" else "SingleLane", 2
			if r.mode == "SingleLane" then r.sides = {[i] = if i%4==2 then "Blue" else "Red"} end
		elseif not quick and preset.mode == "SingleLane" then
			-- Alternate Blue/Red in pairs. The unchanged entrants in the
			-- mixed trace still have a balanced distribution of side choices.
			local rotation = math.floor((i - 1) / #formats) % 4
			r.sides = {[i] = if rotation == 0 or rotation == 3 then "Blue" else "Red"}
		end
		table.insert(actor.requests, {arrival = (i-1)*interval, preset = preset.key, ticket = r})
	end
	for t = 0, horizon+36, 2 do
		for _, actor in actors do
			for _, format in (if legacy then formats else all) do
				local key, active, owners = format.key, {}, {}
				local ack = actor.ack[key] or {}
				for _, entry in actor.requests do
					if legacy and entry.preset ~= key then continue end
					local r = entry.ticket
					local id = r.users[1]
					if entry.arrival <= t and not delivered[id] then
						table.insert(active, r)
						owners[r.token] = true
					end
				end
				-- Finish the last incomplete ticket(s) via explicit cancellation.
				if t >= horizon+31 then
					for _, r in active do ack[r.token] = "Cancel" end
					table.clear(active)
					table.clear(owners)
				end
				if #active == 0 and not next(ack) then continue end
				local state = if legacy
					then baseline.reduce(records[key], format.size, t, active, ack, uuid, format.mode)
					else live.reduce(records[key], t, active, ack, uuid)
				records[key], actor.ack[key] = state, {}
				for _, batch in state.batches do
					if not batch.committed then continue end
					for _, seat in batch.seats do
						local id = seat.user
						assert(not uses[id] or uses[id] == batch.id, "user committed twice")
						uses[id] = batch.id
						if owners[seat.token] then
							assert(not delivered[id])
							delivered[id] = t - (id-1)*interval
							actor.ack[key][seat.token] = "Ack"
						end
					end
				end
			end
		end
	end
	for _, state in records do
		assert(#state.waiting == 0 and #state.batches == 0, "orphaned seat or batch")
	end
	local within, total = 0, 0
	for id = 1, n do
		local elapsed = delivered[id]
		if elapsed and elapsed <= 30 then within += 1 end
		total += math.min(30, elapsed or 30)
	end
	return within, total / n
end
print("n | assembled within 30 s / mean wait capped at 30 s | old explicit | new explicit | mixed | all quick")
for _, n in {1,2,3,4,5,6,8,10,20,30,60} do
	local oldN, oldMean = simulate(n, "Legacy")
	local count, mean = simulate(n, "Exact")
	local mixedN, mixedMean = simulate(n, "Mixed")
	local quickN, quickMean = simulate(n, "Quick")
	assert(oldN == count and oldMean == mean, "regression for explicit formats")
	assert(quickN == n - n % 2)
	print(string.format("%d | %d / %.2f | %d / %.2f | %d / %.2f | %d / %.2f",
		n, oldN, oldMean, count, mean, mixedN, mixedMean, quickN, quickMean))
end

-- Quiet launch counterfactual. Eight independent entrants across three
-- villages. No one abandons at 30 s, so a later partner may still join.
-- "Split" alternates Arena duels and Valley 1v1 with balanced sides.
print("seconds between arrivals | same duel | split duels | four only | all quick")
for _, delay in {5,10,20,30,45} do
	local line,duels = {tostring(delay)},0
	for _, policy in {"Duel","Split","Four","Quick"} do
		local count,mean = simulate(8,policy,delay)
		if policy == "Duel" then duels=count end
		if policy == "Quick" then assert(count==duels,"flexible solo entry held for a larger match") end
		table.insert(line,string.format("%d / %.2f",count,mean))
	end
	print(table.concat(line," | "))
end
