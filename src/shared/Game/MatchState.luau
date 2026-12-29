--!strict
export type Phase = "WaitingForPlayers" | "SelectingHeroes" | "Preparing" | "InProgress" | "Finished"
export type TeamState = { active: boolean, count: number }
export type State = {
	phase: Phase, teams: { [string]: TeamState }, order: { string },
	preparationEnds: number, startedAt: number, finishedAt: number,
	nextWaveAt: number, wave: number, winner: string?, roundId: number,
}
local Rules = {}
function Rules.new(ids: { string }): State
	assert(#ids >= 2, "At least two teams required")
	local teams = {}
	for _, id in ids do
		assert(not teams[id], "Duplicate team")
		teams[id] = { active = true, count = 0 }
	end
	return { phase = "WaitingForPlayers", teams = teams, order = table.clone(ids),
		preparationEnds = 0, startedAt = 0, finishedAt = 0, nextWaveAt = 0, wave = 0, winner = nil,
		roundId = 1 }
end
function Rules.active(state: State): { string }
	local result = {}
	for _, id in state.order do if state.teams[id].active then table.insert(result, id) end end
	return result
end
function Rules.assign(state: State, preferred: string?): string?
	if state.phase == "Finished" then return nil end
	if preferred and state.teams[preferred] then
		-- Rejoining an eliminated team cannot escape elimination.
		if state.teams[preferred].active then return preferred end
		return nil
	end
	local selected: string? = nil
	for _, id in state.order do
		local team = state.teams[id]
		if team.active and (not selected or team.count < state.teams[selected].count) then selected = id end
	end
	return selected
end
function Rules.enemy(state: State, first: string?, second: string?): boolean
	return first ~= nil and second ~= nil and first ~= second
		and state.teams[first] ~= nil and state.teams[second] ~= nil
		and state.teams[first].active and state.teams[second].active
end
function Rules.advance(state: State, now: number, players: number, minimum: number, preparation: number, firstWave: number, heroesReady: boolean?): boolean
	if state.phase == "InProgress" or state.phase == "Finished" then return false end
	local previous = state.phase
	if players < minimum then
		state.phase = "WaitingForPlayers"; state.preparationEnds = 0
	elseif heroesReady == false then
		state.phase = "SelectingHeroes"; state.preparationEnds = 0
	elseif state.phase ~= "Preparing" then
		state.phase = "Preparing"; state.preparationEnds = now + preparation
	elseif now >= state.preparationEnds then
		state.phase = "InProgress"; state.startedAt = now; state.nextWaveAt = now + firstWave
	end
	return state.phase ~= previous
end
function Rules.waveDue(state: State, now: number, interval: number): boolean
	if state.phase ~= "InProgress" or now < state.nextWaveAt then return false end
	state.wave += 1
	-- No catch-up storm after a long frame.
	state.nextWaveAt = now + interval
	return true
end
function Rules.eliminate(state: State, id: string, now: number): boolean
	local team = state.teams[id]
	if state.phase ~= "InProgress" or not team or not team.active then return false end
	team.active = false
	local survivors = Rules.active(state)
	if #survivors <= 1 then
		state.phase = "Finished"; state.winner = survivors[1]; state.finishedAt = now
	end
	return true
end
-- A completed result is immutable until the server explicitly advances its epoch.
function Rules.finish(state: State, now: number, winner: string?): boolean
	if state.phase == "Finished" then return false end
	state.phase, state.finishedAt, state.winner = "Finished", now, winner
	state.preparationEnds = 0
	return true
end

function Rules.reset(state: State): boolean
	if state.phase ~= "Finished" then return false end
	local fresh = Rules.new(state.order)
	state.roundId += 1
	state.phase, state.teams = fresh.phase, fresh.teams
	state.winner = nil
	state.preparationEnds, state.startedAt, state.finishedAt, state.nextWaveAt, state.wave = 0, 0, 0, 0, 0
	return true
end

-- Each timer starts once. A confirmed choice can still be loading its character.
export type Draft = {loadingEnds: number, endsAt: number?, spawnEnds: number?}
function Rules.draftStep(draft: Draft, now: number, loaded: boolean, chosen: boolean, spawned: boolean,
	seconds: number, loading: number): string
	if chosen then
		if spawned then return "Ready" end
		draft.spawnEnds = draft.spawnEnds or now + loading
		return if now >= (draft.spawnEnds :: number) then "Cancel" else "Spawn"
	end
	if not draft.endsAt then
		if not loaded then return if now >= draft.loadingEnds then "Cancel" else "Loading" end
		draft.endsAt = now + seconds
	end
	return if now >= (draft.endsAt :: number) then "Confirm" else "Select"
end

function Rules.walkover(fought: boolean, lastSide: string?): (string, string?)
	if not fought or not lastSide then return "Empty", nil end
	return "Forfeit", lastSide
end
return Rules
