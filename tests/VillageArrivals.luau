-- Luau CLI fixture, called with the live lobby config by run-village-seats.ps1.
return function(cfg)
	local positions = {}
	for i = 1, 300 do
		local point = cfg.arrival(i) - cfg.Origin
		assert(point.Y == 0 and point.X >= cfg.MinX + 2 and point.X <= cfg.MaxX - 2)
		assert(point.Z >= cfg.MinZ + 2 and point.Z <= cfg.MaxZ - 2, "arrival outside walls: "..i)
		if i <= 60 then
			assert(math.abs(point.X) <= 18 and point.Z >= 87, "arrival too far from entrance: "..i)
		end
		for _, other in positions do
			assert(vector.magnitude(point-other) >= 3.5, "crowded arrival: "..i)
		end
		for key, pad in cfg.Pads do
			assert(vector.magnitude(point-pad.Offset) >= pad.Radius + 2, "arrival near "..key)
		end
		for _, garden in cfg.Gardens do
			assert(vector.magnitude(point-garden) >= cfg.GardenRadius + 2, "arrival near garden: "..i)
		end
		for _, stall in cfg.Stalls do
			local delta = point-stall
			assert(math.abs(delta.X) >= 7 or math.abs(delta.Z) >= 9.5, "arrival near stall: "..i)
		end
		positions[i] = point
	end
	assert(positions[1] == cfg.Spawn)
	print("PASS 60 arrivals in the plaza, 300 distinct arrivals clear of walls, queues and scenery")
end
