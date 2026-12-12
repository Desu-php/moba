--!strict

-- Keep shots crossing the edge of the view, even if both ends are outside.
local function nearShot(eye: Vector3, origin: Vector3, destination: Vector3, radius: number): boolean
	local offset = eye - origin
	local flight = destination - origin
	local lengthSquared = flight:Dot(flight)
	local t = if lengthSquared > 0 then math.clamp(offset:Dot(flight) / lengthSquared, 0, 1) else 0
	local nearest = offset - flight * t
	return nearest:Dot(nearest) <= radius * radius
end

return table.freeze({
	nearShot = nearShot,
	ShotCameraMargin = 64, -- over-shoulder camera, large forms and movement between snapshots
	ShotBatchSize = 8,
	MaxEffects = 24,
	MinionViewDistance = 220,
	SwingLifetime = 0.10,
	HitLifetime = 0.16,
	HeavyLifetime = 0.24,
	HitSize = 0.35,
	HitExpansion = 1.4,
	HeavyExpansion = 2.1,
	SparkCount = 3,
	SparkLength = 0.65,
	SparkTravel = 1.1,
	CameraShakeEnabled = true,
	ShakeDuration = 0.12,
	HeavyShakeDuration = 0.20,
	ShakeAmplitude = 0.07,
	HeavyShakeAmplitude = 0.14,
	ShakeFrequency = 50,
	NormalColor = Color3.fromRGB(255, 236, 186),
	HeavyColor = Color3.fromRGB(255, 143, 83),
	ReactionColor = Color3.fromRGB(255, 115, 102),
})
