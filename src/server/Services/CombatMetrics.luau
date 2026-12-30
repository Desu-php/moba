--!strict
-- One live combat epoch. No engine objects, background jobs or network calls.
-- User IDs address rows internally and are never serialized as metric labels.
type Emit = (number, string, number, string?) -> ()
type Codes = {[string]: boolean}
type Counts = {[string]: number}
type Buckets = {[string]: Counts}
type Row = {
	first: Codes, totals: Counts, batches: Buckets, forms: Codes, opponents: {[number]: boolean},
	tier: string?, tierDamage: Counts, tierSeconds: Counts, build: string?,
}
local rows: {[number]: Row} = {}
local scene: Counts = {}
local epoch: number? = nil
local mode = ""
local start = 0
local send: Emit? = nil

local function codes(list: {string}): Codes
	local result: Codes = {}
	for _, code in list do result[code] = true end
	return result
end
local spells, items, builds = {} :: Codes, {} :: Codes, {} :: Codes
local scrolls = {"Fire", "Wind", "Heal", "Lightning", "Defense", "Refresh"}
local tiers = codes({"Tier1", "Tier2", "Tier3", "Tier4", "Tier5"})
local forms = codes({
	"SagePhase", "KcmActive", "KuramaActive", "ChakraCloakActive", "SasukeMode", "SusanooForm", "ItachiForm",
	"ItachiEye", "NejiEye", "GuyGate", "ZabuzaDemon", "ObitoPhase", "ObitoEye", "KakashiEyeActive",
	"KakashiMangekyoActive", "MadaraEye", "MadaraForm",
})
local levels = codes({"L5", "L10", "L15", "L20", "L25", "L30"})
local reasons = codes({
	"Blocked", "Busy", "Cooldown", "Form", "Ground", "Mana", "NoSpace", "OutOfSight", "Range", "Target",
	"Unavailable", "Unlearned", "Window", "Stunned", "Silenced", "Other",
})
-- A few service boundaries still return the Russian source message. Never
-- send it as a field, even when a new reason hasn't been categorized yet.
local aliases: {[string]: string} = {
	["Безмолвие"]="Silenced", ["Контроль"]="Stunned", ["Подготовка"]="Busy", Level="Unlearned",
	["Глаз восстанавливается"]="Cooldown", ["Способность восстанавливается"]="Cooldown",
	["Недостаточно чакры"]="Mana", ["Нужна цель"]="Target", ["Недоступная цель"]="Target",
	["Выберите вражеского героя"]="Target", ["Нет свободной поверхности"]="Ground",
	["Нет места для призыва"]="NoSpace", ["Недоступно в этой форме"]="Form",
	["Цель защищена"]="Blocked", ["Цель за препятствием"]="Blocked",
	["Цель защищена силовым полем"]="Blocked", ["Препятствие закрывает цель"]="Blocked",
	["Слишком далеко"]="Range", ["Цель вышла из радиуса переноса"]="Range",
}
local dimensions: {[string]: Codes} = {
	Casts=spells, CastFailed=spells, CastRejected=reasons, Transform=forms, Scroll=codes(scrolls),
	Loot=items, LootSwap=items, LootDrop=items, TierDamage=tiers, TierSeconds=tiers,
	FirstBuy=items, ItemBuy=items, BuildMatch=builds, LevelTime=levels,
	LaneRecovery=codes({"Attempt", "Moved", "Despawn"}),
}
local names = codes({
	"FirstAction", "FirstAttack", "FirstCast", "FirstTakedown", "FirstDeath",
	"DamageTaken", "Protected", "Healing", "CloneDamage", "SummonDamage",
	"RepeatKills", "ZoneDamage", "ZoneDeaths", "FinalKills", "FinalDeaths",
	"GoldEarned", "GoldSpent", "LastHits", "CampKills", "BossKills",
	"GuardsDown", "TowersDown", "FirstTower", "ThroneTime",
})
for key in dimensions do names[key] = true end
local Metrics = {names=table.freeze(names), forms=table.freeze(forms)}

-- Only use the server's shared catalogs. Remote strings never expand these sets.
function Metrics.configure(abilities: {[string]: any}, catalog: any)
	for key in abilities do spells[key] = true end
	for key in catalog.Items do items[key] = true end
	for hero, list in catalog.Builds do
		for _, build in list do builds[hero.."_"..build.Id] = true end
	end
end

function Metrics.valid(name: string, dimension: string?): boolean
	local set = dimensions[name]
	if not set then return names[name] == true and dimension == nil end
	return dimension ~= nil and #dimension <= 48 and set[dimension] == true
end

function Metrics.clear()
	table.clear(rows)
	table.clear(scene)
	epoch, send, mode = nil, nil, ""
end

function Metrics.begin(roundId: number, matchMode: string, startedAt: number, emit: Emit)
	if epoch == roundId and mode == matchMode and start == startedAt then return end
	Metrics.clear()
	if matchMode ~= "SingleLane" and matchMode ~= "Arena" then return end
	epoch, mode, start, send = roundId, matchMode, startedAt, emit
end

local function row(id: number): Row
	if rows[id] then return rows[id] end
	local fresh: Row = {first={}, totals={}, batches={}, forms={}, opponents={}, tierDamage={}, tierSeconds={}}
	rows[id] = fresh
	return fresh
end

local function output(id: number, name: string, value: number, code: string?)
	local sink = send
	if sink and value >= 0 and value < math.huge and Metrics.valid(name, code) then
		pcall(sink, id, name, value, code)
	end
end

local function first(id: number, data: Row, name: string, now: number, code: string?)
	if data.first[name] then return end
	data.first[name] = true
	output(id, name, math.max(0, now-start), code)
end

local function add(map: Counts, key: string, value: number)
	if value > 0 and value < math.huge then map[key] = (map[key] or 0) + value end
end

local function count(data: Row, name: string, code: string)
	local values = data.batches[name]
	if not values then values = {}; data.batches[name] = values end
	add(values, code, 1)
end

function Metrics.died(id: number): boolean
	return rows[id] ~= nil and rows[id].first.FirstDeath == true
end

function Metrics.cast(id: number, roundId: number, now: number, ability: string, ok: boolean, reason: string)
	if roundId ~= epoch or not spells[ability] or reason == "Cancelled" or reason == "Malformed"
		or reason == "Replay" or reason == "RateLimited" or reason == "Unsupported" then return end
	local data = row(id)
	if ok then
		first(id, data, "FirstAction", now, nil)
		first(id, data, "FirstCast", now, nil)
		count(data, "Casts", ability)
	else
		local code = aliases[reason] or (if reasons[reason] then reason else "Other")
		count(data, "CastFailed", ability)
		count(data, "CastRejected", code)
	end
end

-- Count exposure to an actual form once, including implicit activations. A
-- restored character or a second rank of the same form cannot count twice.
function Metrics.form(id: number, roundId: number?, name: string, value: unknown)
	if not epoch or roundId ~= epoch or not forms[name] then return end
	if not (value == true or value == "Active" or (type(value) == "number" and value > 0)) then return end
	local data = row(id)
	if data.forms[name] then return end
	data.forms[name] = true
	count(data, "Transform", name)
end

function Metrics.attack(id: number, now: number)
	if not epoch then return end
	local data = row(id)
	if data.first.FirstAttack then return end
	first(id, data, "FirstAction", now, nil)
	first(id, data, "FirstAttack", now, nil)
end

function Metrics.received(id: number, damage: number, protected: number)
	if not epoch then return end
	local values = row(id).totals
	add(values, "DamageTaken", damage)
	add(values, "Protected", protected)
end

function Metrics.heal(id: number, amount: number)
	if epoch then add(row(id).totals, "Healing", amount) end
end

function Metrics.summon(id: number, clone: boolean, damage: number)
	if epoch then add(row(id).totals, if clone then "CloneDamage" else "SummonDamage", damage) end
end

function Metrics.death(id: number, now: number, final: boolean)
	if not epoch then return end
	local data = row(id)
	first(id, data, "FirstDeath", now, nil)
	if final then add(data.totals, "FinalDeaths", 1) end
end

function Metrics.takedown(id: number, victim: number, now: number, kill: boolean, final: boolean)
	if not epoch or id == victim then return end
	local data = row(id)
	first(id, data, "FirstTakedown", now, nil)
	if not kill or mode ~= "Arena" then return end
	if data.opponents[victim] then add(data.totals, "RepeatKills", 1) end
	data.opponents[victim] = true
	if final then add(data.totals, "FinalKills", 1) end
end

function Metrics.zone(id: number, amount: number, lethal: boolean)
	if mode ~= "Arena" then return end
	local values = row(id).totals
	add(values, "ZoneDamage", amount)
	if lethal then add(values, "ZoneDeaths", 1) end
end

function Metrics.scroll(id: number, index: number)
	if mode == "Arena" and scrolls[index] then count(row(id), "Scroll", scrolls[index]) end
end

function Metrics.pickup(id: number, item: string, tier: number, swap: boolean)
	if mode ~= "Arena" or not items[item] then return end
	local data = row(id)
	data.tier = "Tier"..tier
	count(data, "Loot", item)
	if swap then count(data, "LootSwap", item) end
end

function Metrics.release(id: number, item: string, seconds: number, drop: boolean)
	if mode ~= "Arena" then return end
	local data = rows[id]
	if not data or not data.tier then return end
	add(data.tierSeconds, data.tier, seconds)
	data.tier = nil
	if drop then count(data, "LootDrop", item) end
end

function Metrics.tierDamage(id: number, amount: number)
	local data = rows[id]
	if data and data.tier then add(data.tierDamage, data.tier, amount) end
end

function Metrics.gold(id: number, delta: number)
	if mode ~= "SingleLane" or delta == 0 then return end
	add(row(id).totals, if delta > 0 then "GoldEarned" else "GoldSpent", math.abs(delta))
end

function Metrics.level(id: number, current: number, gained: number, now: number)
	if mode ~= "SingleLane" or gained <= 0 then return end
	for level=5,30,5 do
		if current >= level and current-gained < level then
			output(id, "LevelTime", math.max(0, now-start), "L"..level)
		end
	end
end

function Metrics.purchase(id: number, item: string, at: number)
	if mode ~= "SingleLane" or not items[item] then return end
	local data = row(id)
	first(id, data, "FirstBuy", at, item)
	count(data, "ItemBuy", item)
end

-- Client-side tab choice is not authoritative. Identify a build only from
-- a unique match of at least two recommended items in the latest inventory.
function Metrics.inventory(id: number, hero: string, owned: {[string]: boolean}, plans: {any}?)
	if mode ~= "SingleLane" then return end
	local best: string? = nil
	local score = 1
	if plans then
		for _, plan in plans do
			local matches = 0
			for _, item in plan.Items do
				if owned[item] then matches += 1 end
			end
			if matches > score then
				score, best = matches, hero.."_"..plan.Id
			elseif matches == score then
				best = nil
			end
		end
	end
	row(id).build = best
end

function Metrics.lastHit(id: number, tier: number?)
	if mode ~= "SingleLane" then return end
	local values = row(id).totals
	add(values, if tier then "CampKills" else "LastHits", 1)
	if tier and tier >= 4 then add(values, "BossKills", 1) end
end

function Metrics.objective(roundId: number, kind: string, now: number)
	if mode ~= "SingleLane" or epoch ~= roundId then return end
	if kind == "Tower" then
		add(scene, "TowersDown", 1)
		if not scene.FirstTower then scene.FirstTower = math.max(0, now-start) end
	elseif kind == "Guard" then add(scene, "GuardsDown", 1)
	elseif kind == "Base" and not scene.ThroneTime then scene.ThroneTime = math.max(0, now-start) end
end

function Metrics.recovery(result: string)
	if mode == "SingleLane" and dimensions.LaneRecovery[result] then add(scene, result, 1) end
end

-- Only interval counts are drained. Rates in Explore use Sum, never event count.
function Metrics.flush()
	for id, data in rows do
		for name, values in data.batches do
			for key, value in values do output(id, name, value, key) end
		end
		table.clear(data.batches)
	end
end

function Metrics.finish(roundId: number, participant: number?)
	if epoch ~= roundId then return end
	Metrics.flush()
	for id, data in rows do
		for name, value in data.totals do output(id, name, value, nil) end
		for key, seconds in data.tierSeconds do
			output(id, "TierSeconds", seconds, key)
			output(id, "TierDamage", data.tierDamage[key] or 0, key)
		end
		if data.build then output(id, "BuildMatch", 1, data.build) end
	end
	-- World counters occur once per round, regardless of the roster size.
	if participant then
		for key, value in scene do
			if dimensions.LaneRecovery[key] then output(participant, "LaneRecovery", value, key)
			else output(participant, key, value, nil) end
		end
	end
	Metrics.clear()
end

return table.freeze(Metrics)
