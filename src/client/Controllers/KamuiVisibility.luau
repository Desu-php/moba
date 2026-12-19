--!strict
-- Arena preview affects only the local rig, vitals and travel cursor. The
-- hero remains in Kamui for combat and NPC replication until the server exits.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Visibility = require(Shared.Combat.EnemyVisibility)
local Sight = require(Shared.Combat.ObitoKamuiSight)
local Fountain = require(Shared.Game.FountainZone)
local viewer = Players.LocalPlayer
local Preview = {}

-- Cache only team LOS. Check concealment, realm and life on every read,
-- including between sight updates. Never use a cached result for a click.
type Sample = {expires: number, visible: boolean}
local samples: {[Model]: Sample} = {}
viewer:GetAttributeChangedSignal("KamuiAiming"):Connect(function()
	table.clear(samples)
end)

local function arenaAlpha(own: Model, target: Model, fresh: boolean?): number
	local team = own:GetAttribute("TeamId")
	local other = target:GetAttribute("TeamId")
	local round = own:GetAttribute("RoundId")
	if typeof(team) ~= "string" or not other or not round or target:GetAttribute("RoundId") ~= round
		or target:GetAttribute("EntityKind") ~= "Hero" or target:GetAttribute("ObitoRealm")
		or target:GetAttribute("ObitoPhase") or target:GetAttribute("IsDestroyed")
		or not target:IsDescendantOf(workspace) or not Players:GetPlayerFromCharacter(target) then return 1 end
	local hp = target:FindFirstChildOfClass("Humanoid")
	local root = target:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if not hp or hp.Health <= 0 or not root or not root:IsA("BasePart") or not camera then return 1 end
	-- Use the battlefield camera, not the physical position of the observer.
	if (camera.Focus.Position - root.Position).Magnitude > 125 then
		local _, onScreen = camera:WorldToViewportPoint(root.Position)
		if not onScreen then return 1 end
	end
	-- A nil observer applies the normal arena masks without crossing realms
	-- or granting the observer another hero's true sight.
	local alpha = Visibility.presentation(nil, team, target)
	if team == other or alpha == 1 then return alpha end
	local now = os.clock()
	local sample = samples[target]
	if fresh or not sample or sample.expires <= now then
		sample = {visible = Sight.canSpot(own, target), expires = now + .1}
		samples[target] = sample
	end
	return if sample.visible then alpha else 1
end

function Preview.presentation(target: Model): number
	local own = viewer.Character
	if viewer:GetAttribute("KamuiAiming") and own and own:GetAttribute("ObitoDimension") then
		return arenaAlpha(own, target, false)
	end
	return Visibility.presentation(own, viewer:GetAttribute("TeamId") :: string?, target)
end

function Preview.selectable(target: Model, fresh: boolean?): boolean
	local own = viewer.Character
	if not viewer:GetAttribute("KamuiAiming") or not own or not own:GetAttribute("ObitoDimension")
		or own:GetAttribute("TeamId") == target:GetAttribute("TeamId")
		or target:GetAttribute("CombatDisabled") or target:GetAttribute("MadaraGuardActive")
		or ((target:GetAttribute("NejiGuardUntil") or 0) :: number) > workspace:GetServerTimeNow()
		or target:FindFirstChildOfClass("ForceField") or Fountain.Protects(target) then return false end
	return arenaAlpha(own, target, fresh) == 0
end

return table.freeze(Preview)
