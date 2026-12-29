--!strict
-- Effects target the current body. TrainingBots reconciles the model's Mana
-- before regeneration or casting. Players use the live, unrounded session pool.
local Players = game:GetService("Players")
local Mana = {}
type Session = {read character: Model?, read pool: {mana: number, read maximum: number}, nextPublish: number}
local lookup: (Player) -> Session? = function(_) return nil end

-- The resource owner supplies its current session without loading ability
-- services from an effect or keeping a second table of player balances.
function Mana.bindSession(get: (Player) -> Session?)
	lookup = get
end

local function balance(model: Model, drain: number?, snapshot: number?): (number?, number?)
	local bot = model:GetAttribute("TrainingBotId")
	local player = if bot then nil else Players:GetPlayerFromCharacter(model)
	local session = player and lookup(player)
	local current: number, maximum: number
	if session and session.character == model then
		current, maximum = session.pool.mana, session.pool.maximum
	elseif bot then
		local mana = model:GetAttribute("Mana")
		local maxMana = model:GetAttribute("MaxMana")
		if typeof(mana) ~= "number" or typeof(maxMana) ~= "number" then return nil, nil end
		current, maximum = mana, maxMana
	else
		return nil, nil
	end
	if not drain and not snapshot then return current, maximum end
	local value = math.clamp(snapshot or (current - (drain or 0)), 0, maximum)
	if session then
		session.pool.mana = value
		session.nextPublish = 0
	else
		model:SetAttribute("Mana", value)
	end
	return value, maximum
end

function Mana.read(model: Model): (number?, number?)
	return balance(model, nil, nil)
end

function Mana.drain(model: Model, amount: number)
	balance(model, amount, nil)
end

function Mana.restore(model: Model, snapshot: number)
	balance(model, nil, snapshot)
end

return Mana
