--!strict
local HeroMovement = {}

-- SetStateEnabled does not replicate. Apply on both the server and the owner.
-- Keep freefall and vertical impulses available to abilities and knockbacks.
function HeroMovement.bind(humanoid: Humanoid)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	humanoid.AutoJumpEnabled = false
	humanoid.Jump = false
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
end

return table.freeze(HeroMovement)
