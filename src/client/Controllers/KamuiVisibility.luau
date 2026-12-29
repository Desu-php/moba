--!strict
local Identity = require(game:GetService("ReplicatedStorage").Shared.Game.CloneIdentity)
-- One visibility decision for battlefield models, targeting, markers and
-- persistent effects. Kamui changes which realm is drawn, never who sees it.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Shared = Storage.Shared
local Visibility = require(Shared.Combat.EnemyVisibility)
local Sight = require(Shared.Combat.TeamSight)
local Fountain = require(Shared.Game.FountainZone)
local viewer = Players.LocalPlayer
local Preview = {}

local function inMatch(own: Model): boolean
	local state = Storage:FindFirstChild("SurvivalState")
	return state ~= nil and state:GetAttribute("Phase") == "InProgress"
		and own:GetAttribute("TeamId") ~= nil and not viewer:GetAttribute("Spectating")
end

local function aiming(own: Model): boolean
	return viewer:GetAttribute("KamuiAiming") == true and own:GetAttribute("ObitoDimension") == true
end

function Preview.visibleAt(position: Vector3): boolean
	local own = viewer.Character
	if not own or not inMatch(own) then return true end
	if own:GetAttribute("ObitoRealm") and not aiming(own) then return false end
	return Sight.visibleAt(own, position)
end

function Preview.presentation(target: Model, fresh: boolean?): number
	local own = viewer.Character
	local team = viewer:GetAttribute("TeamId") :: string?
	if not own or not inMatch(own) then return Visibility.presentation(own,team,target) end
	local preview = aiming(own)
	local alpha = Visibility.presentation(if preview then nil else own, team, target)
	if alpha == 1 then return 1 end
	if preview then
		if target:GetAttribute("ObitoRealm") or target:GetAttribute("ObitoPhase") then return 1 end
	elseif own:GetAttribute("ObitoRealm") then
		return alpha
	end
	local kind = target:GetAttribute("EntityKind")
	if kind ~= "Hero" and kind ~= "Minion" and kind ~= "Summon" and kind ~= "WatchBell" then return alpha end
	if own:GetAttribute("RoundId") ~= target:GetAttribute("RoundId") then return 1 end
	if own == target or (team and team == target:GetAttribute("TeamId")) then
		if preview and kind=="Hero" then
			local hp=target:FindFirstChildOfClass("Humanoid")
			if not hp or hp.Health<=0 then return 1 end
		end
		return alpha
	end
	-- Leave the death animation and last damage number visible to observers
	-- who can see the location. A corpse is never a valid travel target.
	local hp = target:FindFirstChildOfClass("Humanoid")
	if not preview and hp and hp.Health <= 0 then
		return if Sight.visibleAt(own,target:GetPivot().Position) then alpha else 1
	end
	if kind == "Summon" and target:GetAttribute("DragonStart") then
		return if Sight.visibleAt(own,target:GetPivot().Position) then alpha else 1
	end
	return if Sight.canSpot(own, target, fresh) then alpha else 1
end

function Preview.hidden(target: Model): boolean
	return Preview.presentation(target) == 1
end

function Preview.selectable(target: Model, fresh: boolean?): boolean
	local own = viewer.Character
	if not own or not aiming(own) or Identity.targetKind(target) ~= "Hero"
		or (not Identity.cloneOwnerId(target) and not Players:GetPlayerFromCharacter(target) and not target:GetAttribute("TrainingBotId")) or not target:GetAttribute("TeamId")
		or own:GetAttribute("TeamId") == target:GetAttribute("TeamId")
		or target:GetAttribute("CombatDisabled") or target:GetAttribute("MadaraGuardActive")
		or ((target:GetAttribute("NejiGuardUntil") or 0) :: number) > workspace:GetServerTimeNow()
		or target:FindFirstChildOfClass("ForceField") or Fountain.Protects(target) then return false end
	return Preview.presentation(target, fresh) == 0
end

return table.freeze(Preview)
