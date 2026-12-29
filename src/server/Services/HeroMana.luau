--!strict
-- Effects target the current body. TrainingBots reconciles the model's Mana
-- before regeneration or casting. Players use the live, unrounded session pool.
local Players = game:GetService("Players")
local Mana = {}

local function balance(model: Model, drain: number?, snapshot: number?): (number?, number?)
	local bot = model:GetAttribute("TrainingBotId")
	local player = if bot then nil else Players:GetPlayerFromCharacter(model)
	-- Lazy to avoid requiring the ability dispatcher while loading summon code.
	local session = player and require(script.Parent.NarutoAbilityService).Get(player)
	local current, maximum
	if session and session.character == model then
		current, maximum = session.pool.mana, session.pool.maximum
	elseif bot then
		current, maximum = model:GetAttribute("Mana"), model:GetAttribute("MaxMana")
	else
		return nil, nil
	end
	if typeof(current) ~= "number" or typeof(maximum) ~= "number" then return nil, nil end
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
