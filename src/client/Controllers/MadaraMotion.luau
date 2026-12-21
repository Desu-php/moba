--!strict
-- All fifteen body joints belong to HeroMotionController, including wood
-- clones. Only the separate Susanoo skeleton and weapon need extra work.
local Casts = require(game.ReplicatedStorage.Shared.Combat.MadaraCastPoses)
local Summons = require(script.Parent.MadaraSummonMotion)
local Avatar = require(script.Parent.MadaraAvatarMotion)
local Gunbai = require(script.Parent.MadaraGunbaiMotion)
local Motion = {}

function Motion.Start()
	Summons.Start()
	require(script.Parent.MadaraCostume).Start()
	require(script.Parent.MadaraPropVisuals).Start()
end

function Motion.gesture(model: Model, now: number, predictedAt: number): (string?, number, number)
	local at = model:GetAttribute("MadaraClipAt")
	if typeof(at) ~= "number" then return nil, 0, 0 end
	local last = (model:GetAttribute("CombatLastAttackAt") or 0) :: number
	local swinging = predictedAt > 0 or now < ((model:GetAttribute("CombatAttackEndsAt") or 0) :: number)
	return Casts.resolve(model:GetAttribute("MadaraClip") :: string?, now, at,
		(model:GetAttribute("MadaraBusyUntil") or 0) :: number,
		(model:GetAttribute("GunbaiGuardUntil") or 0) :: number,
		(model:GetAttribute("NagatoGestureUntil") or 0) :: number, math.max(last,predictedAt), swinging)
end

function Motion.update(model: Model, rig: Model, now: number, dt: number, key: string)
	Gunbai.update(model, rig, now, key)
	if ((model:GetAttribute("MadaraForm") or 0) :: number) >= 2 then Avatar.update(model, now, dt) end
end

return Motion
