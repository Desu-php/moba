-- Run in Studio Edit mode. Check the whole shared breath without starting a match.
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local FX = require(C.SasukeFireCastFX)
local folder = Instance.new("Folder")
local caster = Instance.new("Model", folder)
local head = Instance.new("Part", caster)
head.Name = "Head"
Instance.new("Humanoid", caster)
local appearance = Instance.new("Folder", caster)
appearance.Name = "HeroAppearance"
local lip = Instance.new("Part", appearance)
lip.Name = "Lip"
local origin = Vector3.new(-360, 42, 67)
local frames, checks = 0, 0
for serial, direction in {Vector3.xAxis, Vector3.new(-3, 0, 4).Unit, -Vector3.zAxis} do
	if serial == 3 then lip:Destroy() end
	local start = serial * 5
	FX.Message({id = "FireBreath", character = caster, position = origin, at = start, duration = 4,
		extra = {origin = origin, direction = direction, fireSerial = serial}}, folder)
	local anchor = folder.FireBreath.StormKaton
	local layers = anchor:GetChildren()
	for frame = 0, 479 do
		local age = frame / 120
		head.Position = origin + Vector3.yAxis * (2 + .15 * math.sin(age * 9))
		if lip.Parent then
			lip.Position = head.Position - Vector3.yAxis * .28 + direction * (.64 + .12 * math.sin(age * 4))
		end
		FX.Update(start + age)
		local face = if lip.Parent then lip else head
		assert(math.abs(anchor.Position.Y - face.Position.Y) < .001, "Mouth height")
		assert((anchor.Position - head.Position):Dot(direction) >= .649, "Inside head")
		assert((anchor.Position - face.Position):Dot(direction) >= .014, "Behind lips")
		local visible = 0
		for _, layer in layers do
			if not layer:IsA("BillboardGui") then continue end
			local size = layer.Size
			local radius = .5 * math.sqrt(size.X.Scale ^ 2 + size.Y.Scale ^ 2)
			local depth = layer.StudsOffsetWorldSpace:Dot(direction)
			assert(depth + .0001 >= radius, layer.Name .. " crosses mouth at " .. age)
			if radius > 0 then visible += 1 end
			checks += 1
		end
		assert(frame == 0 or visible > 0, "Missing breath")
		frames += 1
	end
	FX.Update(start + 4)
	assert(not folder:FindFirstChild("FireBreath"), "Leaked breath")
end
folder:Destroy()
return {frames = frames, checks = checks}
