-- Start in PlayerScripts before the companion server probe. Use the default camera.
assert(game.RunService:IsStudio() and game.RunService:IsClient())
local viewer = game.Players.LocalPlayer
local remote = game.ReplicatedStorage.HeroAbility
local radius = require(game.ReplicatedStorage.Shared.Abilities.MadaraDefinitions).BurnRadius
local function now() return workspace:GetServerTimeNow() end

local function sample()
	local trees, flowers, parts, burning, pollen = 0, 0, 0, 0, 0
	for _,site in workspace:GetChildren() do
		if site.Name ~= "MadaraTree" and site.Name ~= "MadaraFlower" then continue end
		if site.Name == "MadaraFlower" then flowers += 1 else trees += 1 end
		assert(site:FindFirstChild("Leaves") and not site:FindFirstChild("MokutonTree"))
		local fire = site:FindFirstChild("KatonRoots")
		if fire then
			burning += 1
			assert(fire.FlameTongues.Enabled and fire.KatonCrown.Fire.Enabled)
			assert(fire.KatonCrown.Position.Y > fire.Position.Y)
		end
		for _,obj in site:GetDescendants() do
			if obj:IsA("BasePart") then
				parts += 1
				assert(not obj.CanCollide and not obj.CanQuery and not obj.CanTouch)
				assert(obj.Position.Y < viewer.Character:GetPivot().Position.Y + 11, "Tall canopy")
			elseif obj.Name == "Pollen" and obj.Enabled then
				assert(not fire, "Pollen during burn")
				pollen += 1
			end
		end
	end
	local zones = 0
	local heat = workspace:FindFirstChild("MokutonHeat")
	if heat then
		for _,seal in heat:GetChildren() do
			if seal.SurfaceGui.Enabled then
				zones += 1
				assert(math.abs(seal.Size.X * 488/512 - radius*2) < .01)
			end
		end
	end
	assert(zones == burning, "Stale or missing danger markers")
	return trees + flowers, burning, pollen, parts
end

for pass = 1, 2 do
	local started
	local ignitions = 0
	local connection = remote.OnClientEvent:Connect(function(event)
		if event.kind ~= "Madara" or event.character ~= viewer.Character then return end
		if event.id == "Tree" and not started then started = event.at end
		if event.id == "BurningTree" then ignitions += 1 end
	end)
	local timeout = now() + 60
	repeat task.wait(.1) until started or now() > timeout
	assert(started, "No FlowerForest")
	local function at(seconds)
		task.wait(math.max(0, started + seconds - now()))
		return sample()
	end
	local count, fires, pollen, parts = at(9)
	script:SetAttribute("Parts" .. pass, parts)
	assert(count == 24 and fires == 0 and pollen == 20)
	count, fires, pollen = at(16)
	connection:Disconnect()
	assert(ignitions > 0 and fires == ignitions and pollen < 20)
	count, fires, pollen = at(29)
	assert(count == 24 and fires == 0 and pollen == 20)
	assert(at(38) == 0, "Stale grove")
	script:SetAttribute("Completed", pass)
end
