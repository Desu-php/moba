--!strict
-- Both teams see their lane running from lower left to upper right.
return table.freeze({
	Yaw = -45,
	Depression = 51,
	FieldOfView = 41,
	Distance = 79,
	MinimumDistance = 58,
	MaximumDistance = 118,
	ZoomStep = 7,
	LargeFormScale = 1.28,
	KuramaScale = 1.75,
	Smoothing = 22,
	ZoomSpeed = 10,
	TeleportDistance = 32,
	HeroScreenY = 0.43,
	-- Touch keeps the whole desktop view available on the third step.
	Touch = table.freeze({
		Depression = 46,
		HeroScreenY = 0.45,
		Distance = 50,
		MinimumDistance = 38,
		MaximumDistance = 79,
	}),
	AimDeadzone = 0.85,
	ScoutRange = 145,
	ScoutSpeed = 10,
	TravelSpeed = 220, -- studs/s at normal zoom
	TravelEdge = 24, -- pixels from the viewport border
})
