--!strict
-- Dependencies stay below TowerService so attacks and skills share one gate.
local Config = require(game.ReplicatedStorage.Shared.Config.TowerConfig)
local Teams = require(script.Parent.TeamService)
local Grid = require(script.Parent.UnitGrid)
local Defense = {}

function Defense.supports(tower: Model, actor: Model): boolean
	return actor:GetAttribute("EntityKind") == "Minion"
		and actor:GetAttribute("Lane") ~= nil and actor:GetAttribute("MinionType") ~= nil
		and not actor:GetAttribute("CombatDisabled") and not Teams.IsNeutral(actor)
		and actor:GetAttribute("RoundId") == tower:GetAttribute("RoundId")
		and Teams.IsEnemy(tower, actor)
end

-- Resolve support from live positions, not the last tower shot or a UI flag.
function Defense.supported(tower: Model): boolean
	local root = tower:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return false end
	local at, radius = root.Position, Config.Range
	local wave = false
	Grid.refresh(workspace:GetServerTimeNow())
	Grid.near(at, radius, function(m, body)
		if not wave and (body.Position-at).Magnitude <= radius and Defense.supports(tower,m) then wave=true end
	end)
	return wave
end

function Defense.multiplier(tower: Model): number
	if tower:GetAttribute("ManagedTower") ~= true or Defense.supported(tower) then return 1 end
	return Config.UnsupportedDamage
end

return table.freeze(Defense)
