--!strict
local Movement = require("../src/shared/Combat/HeroMovement")
-- Standalone Luau has no Roblox Enum. Stub only the movement state names.
local states = { Climbing = "Climbing", Jumping = "Jumping", Freefall = "Freefall" }
setfenv(Movement.bind, { Enum = { HumanoidStateType = states } })
for _, usePower in {true, false} do
	local enabled: {[string]: boolean} = { Climbing = true, Jumping = true, Freefall = true }
	local h: any = {
		UseJumpPower = usePower, JumpHeight = 7.2, JumpPower = 50,
		Jump = true, AutoJumpEnabled = true, WalkSpeed = 20,
		SetStateEnabled = function(_, key: string, value: boolean) enabled[key] = value end,
	}
	Movement.bind(h)
	assert(not h.Jump and not h.AutoJumpEnabled and not enabled.Jumping)
	assert(h.JumpHeight == 0 and h.JumpPower == 0 and not enabled.Climbing)
	assert(enabled.Freefall and h.WalkSpeed == 20, "walking and falling must remain available")
end
print("PASS hero jump disabled for both Humanoid jump modes")
