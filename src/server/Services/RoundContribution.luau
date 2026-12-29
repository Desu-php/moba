--!strict
-- One ledger per combat epoch. Keys are roster user IDs, never Player instances.
-- Only the server's confirmed combat events can advance these counters.
local Contribution = {}
local interval = 12

type Pair = { damage: number, last: number, kills: number, unanswered: number }
type Activity = {
	first: number, last: number, window: number, actions: number,
	x: number, z: number, moved: boolean,
	damage: number, opponents: {[number]: Pair}, distinct: number,
	seen: {[string]: boolean}, objectives: number, defense: number, lastDefense: number,
}
export type Ledger = {[number]: Activity}
export type Seat = { teamId: string, connected: boolean }
export type Score = {
	eligible: boolean, blocked: string?, damage: number, objectives: number, defense: number, distinct: number,
}

function Contribution.new(): Ledger return {} end

local function activity(log: Ledger, id: number): Activity
	if not log[id] then
		log[id] = {
			first=math.huge, last=-math.huge, window=-math.huge, actions=0,
			x=0, z=0, moved=false, damage=0, opponents={}, distinct=0,
			seen={}, objectives=0, defense=0, lastDefense=-math.huge,
		}
	end
	return log[id]
end

local function pair(a: Activity, enemy: number): Pair
	if not a.opponents[enemy] then
		a.opponents[enemy] = {damage=0, last=-math.huge, kills=0, unanswered=0}
	end
	return a.opponents[enemy]
end

-- An autonomous summon or a reflected hit can contribute damage and objectives,
-- but cannot keep a disconnected or inactive owner's participation alive.
function Contribution.hit(log: Ledger, id: number, now: number, direct: boolean, x: number, z: number,
	enemy: number?, amount: number, objective: string?, defending: boolean)
	local a = activity(log,id)
	if direct then
		if a.actions == 0 then
			a.first, a.x, a.z = now, x, z
		elseif not a.moved and (x-a.x)^2 + (z-a.z)^2 >= 9 then
			a.moved = true
		end
		a.last = now
		if now-a.window >= interval then a.window = now; a.actions += 1 end
	end
	if enemy then
		local p = pair(a,enemy)
		if p.damage == 0 then a.distinct += 1 end
		p.damage += amount
		p.last = now
		a.damage += amount
	end
	if objective and not a.seen[objective] then
		a.seen[objective] = true
		a.objectives += 1
	end
	if defending and now-a.lastDefense >= interval then
		a.lastDefense = now
		a.defense += 1
	end
end

function Contribution.canDefend(log: Ledger, id: number, now: number): boolean
	local a = log[id]
	return not a or now-a.lastDefense >= interval
end

-- Called once per claimed life. An earlier life cannot supply retaliation.
function Contribution.death(log: Ledger, killer: number?, victim: number, now: number)
	local dead = log[victim]
	if killer and killer ~= victim then
		local p = pair(activity(log,killer),victim)
		local response = if dead then dead.opponents[killer] else nil
		p.kills += 1
		if not response or now-response.last > 15 then p.unanswered += 1 end
	end
	if dead then
		for _, p in dead.opponents do p.last = -math.huge end
	end
	for _, actor in log do
		local contact = actor.opponents[victim]
		if contact then contact.last = -math.huge end
	end
end

-- Concentration alone is normal in duels. Suppress a repeated one-sided feed
-- with almost no counterdamage, or repeated exchanges of uncontested kills.
local function suspicious(log: Ledger): {[number]: boolean}
	local result: {[number]: boolean} = {}
	for id, a in log do
		for enemy, p in a.opponents do
			local b = log[enemy]
			local q = if b then b.opponents[id] else nil
			local fed = p.kills >= 6 and p.unanswered >= .9*p.kills and (not q or q.damage < .05*p.damage)
			local traded = q and p.kills >= 3 and q.kills >= 3 and p.unanswered+q.unanswered >= .9*(p.kills+q.kills)
			if fed or traded then result[id], result[enemy] = true, true end
		end
	end
	return result
end

local function participated(a: Activity, elapsed: number): boolean
	return a.moved and a.actions >= math.max(2,math.ceil(elapsed/90))
		and a.last-a.first >= math.max(interval,elapsed*.35)
end

function Contribution.completed(mode: string, reason: string): boolean
	return (mode == "Arena" and reason == "Time") or (mode == "SingleLane" and reason == "Throne")
		or ((mode == "Arena" or mode == "SingleLane") and reason == "Forfeit")
end

function Contribution.evaluate(log: Ledger, members: {[number]: Seat}, mode: string, reason: string,
	start: number, finish: number, reconnect: number, training: boolean): {[number]: Score}
	local arena = mode == "Arena"
	local completed = Contribution.completed(mode,reason)
	local duration = finish-start
	local enoughTime = duration >= 45 + (if reason == "Forfeit" then reconnect else 0)
	local elapsed = math.max(0,duration-reconnect)
	local blocked = suspicious(log)
	local active: {[number]: boolean} = {}
	local firstSide: string? = nil
	local opposed, contested = false, false
	for id, seat in members do
		local a = log[id]
		if not a or blocked[id] or not participated(a,elapsed) then continue end
		active[id] = true
		local side = if arena then tostring(id) else seat.teamId
		if firstSide and firstSide ~= side then opposed = true end
		firstSide = side
		-- An isolated farm of neutral camps or lane creeps is not a match.
		if not arena and (a.defense > 0 or a.objectives > 0) then contested = true end
	end
	local scores: {[number]: Score} = {}
	local challenged: {[number]: boolean} = {}
	for id in active do
		for enemy, p in log[id].opponents do
			if active[enemy] and p.damage > 0 then
				challenged[id] = true
				contested = true
				break
			end
		end
	end
	for id, seat in members do
		local a = log[id]
		local failure = if training then "Training"
			elseif not completed or not enoughTime then "Incomplete"
			elseif not seat.connected then "Left"
			elseif blocked[id] then "Collusion"
			elseif not active[id] or not a or finish-a.last > 90+reconnect then "Inactive"
			elseif not opposed or not contested or (arena and not challenged[id]) then "Uncontested"
			else nil
		scores[id] = {
			eligible=failure == nil, blocked=failure,
			damage=if a then math.floor(a.damage) else 0,
			objectives=if a then a.objectives else 0,
			defense=if a then a.defense else 0,
			distinct=if a then a.distinct else 0,
		}
	end
	return scores
end

return table.freeze(Contribution)
