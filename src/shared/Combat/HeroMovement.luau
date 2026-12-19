--!strict
local HeroMovement = { JumpHeight = 1.25 }

function HeroMovement.canJump(humanoid: Humanoid): boolean
	return humanoid.JumpHeight > 0 and not humanoid:GetAttribute("JumpLocks")
end

-- SetStateEnabled is local to each simulation. Mirror the server's height
-- (zero during a stun, sleep or cast) and independent jump-only restrictions.
function HeroMovement.bind(humanoid: Humanoid)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid.AutoJumpEnabled = false
	local function refresh()
		local enabled = HeroMovement.canJump(humanoid)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, enabled)
		if not enabled then humanoid.Jump = false end
	end
	humanoid:GetPropertyChangedSignal("JumpHeight"):Connect(refresh)
	humanoid:GetAttributeChangedSignal("JumpLocks"):Connect(refresh)
	refresh()
end

-- A trap can outlive the stun or overlap another trap. Never overwrite the
-- movement snapshot that FighterStateService restores after crowd control.
function HeroMovement.lockJump(humanoid: Humanoid): () -> ()
	local count = (humanoid:GetAttribute("JumpLocks") or 0) :: number
	humanoid:SetAttribute("JumpLocks", count + 1)
	local released = false
	return function()
		if released then return end
		released = true
		local remaining = ((humanoid:GetAttribute("JumpLocks") or 0) :: number) - 1
		humanoid:SetAttribute("JumpLocks", if remaining > 0 then remaining else nil)
	end
end

return table.freeze(HeroMovement)
