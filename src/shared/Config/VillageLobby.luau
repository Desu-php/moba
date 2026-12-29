--!strict
-- Off the battle maps. Positions of the walkable surface and both seals are
-- shared by the view, the server's position checks and the multiplayer fixture.
local origin = Vector3.new(1800, 120, 0)
local pads = {
	SingleLane = table.freeze({ Offset = Vector3.new(-13,0,-4), Radius = 7.5, Color = Color3.fromRGB(85,235,214) }),
	Arena = table.freeze({ Offset = Vector3.new(13,0,-4), Radius = 7.5, Color = Color3.fromRGB(255,164,72) }),
}

return table.freeze({
	Origin = origin,
	Pads = table.freeze(pads),
	WalkSpeed = 15,
	Countdown = 8,
	PollInterval = .1,
	MinPlayers = 2,
})
