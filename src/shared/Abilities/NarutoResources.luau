--!strict
-- Prototype native-default inference from the supplement, not exact Warcraft runtime parity.
export type Hero = { read Strength: number, read StrengthGrowth: number, read Agility: number, read AgilityGrowth: number, read Intelligence: number,
	read IntelligenceGrowth: number, read BaseMana: number }
export type Native = { read ManaPerIntelligence: number, read RegenPerIntelligence: number, read BaseManaRegen: number }
export type Values = { rawStrength: number, strength: number, rawAgility: number, agility: number, intelligence: number, maxMana: number, regen: number }
export type Pool = { mana: number, maximum: number, regen: number, at: number }
local Module = {}
local function finite(value: number): boolean return value == value and math.abs(value) < math.huge end
function Module.configure(hero: Hero, native: Native)
	local Rules = {}
	function Rules.values(level: number, strengthBonus: number): Values
		assert(finite(level) and level >= 1 and level % 1 == 0 and finite(strengthBonus))
		local raw = hero.Strength + (level - 1) * hero.StrengthGrowth + strengthBonus
		-- Explicit provisional floor policy; preserve raw growth for later engine comparison.
		local strength = math.max(0, math.floor(raw + 1e-9))
		local intelligence = math.floor(hero.Intelligence + (level - 1) * hero.IntelligenceGrowth + 1e-9)
		local agility = hero.Agility + (level - 1) * hero.AgilityGrowth
		return { rawStrength = raw, strength = strength, rawAgility = agility, agility = math.floor(agility + 1e-9), intelligence = intelligence,
			maxMana = hero.BaseMana + native.ManaPerIntelligence * intelligence,
			regen = native.BaseManaRegen + native.RegenPerIntelligence * intelligence }
	end
	return Rules
end
function Module.new(values: Values, now: number): Pool
	return { mana = values.maxMana, maximum = values.maxMana, regen = values.regen, at = now }
end
function Module.update(pool: Pool, now: number)
	if not finite(now) or now < pool.at then return end
	pool.mana = math.min(pool.maximum, pool.mana + (now - pool.at) * pool.regen); pool.at = now
end
-- HP and ordinary chakra keep their fill fraction on both gain and loss.
-- Round only for display. Reapplying an unchanged maximum is a no-op.
function Module.rescale(current: number, previous: number, maximum: number): number
	if current <= 0 or previous <= 0 or maximum <= 0 then return 0 end
	if current >= previous then return maximum end
	if previous == maximum then return current end
	return current / previous * maximum
end
function Module.resizeMana(pool: Pool, maximum: number, now: number)
	-- Settle elapsed regeneration against the old cap and rate first.
	Module.update(pool, now)
	if pool.maximum == maximum then return end
	pool.mana = Module.rescale(pool.mana, pool.maximum, maximum)
	pool.maximum = maximum
end
function Module.recalculate(pool: Pool, values: Values, now: number)
	Module.resizeMana(pool, values.maxMana, now)
	pool.regen = values.regen
end
function Module.spend(pool: Pool, amount: number): boolean
	if not finite(amount) or amount < 0 or amount > pool.mana then return false end
	pool.mana -= amount; return true
end
return Module
