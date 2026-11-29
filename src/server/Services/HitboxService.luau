--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.CombatConfig)
local Query = require(Shared.Combat.MeleeQuery)
local Damage = require(script.Parent.DamageService)
local Hitboxes = { IsFiniteCFrame = Query.IsFiniteCFrame }

function Hitboxes.GetTargets(attacker: Model, root: BasePart, profile: Config.AttackProfile, admitWake: ((Model) -> boolean)?)
	return Query.GetTargets(attacker, root, profile, function(model)
		return Damage.CanDamage(attacker, model) or (admitWake ~= nil and admitWake(model))
	end, Damage.IsGuardedBy)
end

return Hitboxes
