--!strict
-- Run on the Studio server after starting either Classic or SingleLane.
assert(game:GetService("RunService"):IsStudio())
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.MapConfig)
local Zone = require(Shared.Game.FountainZone)
local ShopZone = require(Shared.Game.ShopZone)
local Fountain = require(Shared.Config.FountainConfig)
local map = workspace:WaitForChild("Map")
assert(map:GetAttribute("BattlefieldReady"), "Start a match first")
assert(not map:FindFirstChild("Shops") and not map:FindFirstChild("SupplyShop", true))
assert(not map:FindFirstChild("ShopPrompt", true))

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.RespectCanCollide = true
local samples = 0
local teams = Config.teamsFor(map:GetAttribute("BattlefieldMode")) :: {[string]: typeof(Config.Teams.Blue)}
for id, layout in teams do
	local fortress = map.Decorations:FindFirstChild(layout.Template)
	local spawn = map.SpawnPoints[id].Hero
	assert(fortress and spawn:IsA("SpawnLocation"))
	assert(Zone.Contains(Zone.Center(spawn), spawn.Position, Fountain.SanctuaryRadius))
	assert(ShopZone.contains(id, spawn.Position) and ShopZone.contains(id, Zone.Center(spawn)))
	assert(not ShopZone.contains(if id == "Blue" then "Red" else "Blue", spawn.Position))
	assert((spawn.Position - (Config.Origin + layout.Hero)).Magnitude < .01)
	assert((Zone.Center(spawn) - (Config.Origin + layout.Spring)).Magnitude < .01)
	local court = CFrame.new(Config.Origin) * layout.Frame
	assert((fortress:GetPivot().Position-court.Position).Magnitude < .01)
	local base = map.Bases[id.."Base"]
	assert((base:GetPivot().Position-(Config.Origin+layout.Base)).Magnitude < .01)
	if map:GetAttribute("BattlefieldMode")=="SingleLane" then
		assert(not ShopZone.contains(id,Config.Origin+(Config.Teams :: {[string]: typeof(Config.Teams.Blue)})[id].Hero))
	end
	params.FilterDescendantsInstances = {fortress, map.Ground}
	-- Cover the whole plaza, including spawn, fountain, former counter and both paths.
	local function checkFloor(x: number, z: number)
		local point = court:PointToWorldSpace(Vector3.new(x, 0, z) * layout.Scale)
		assert(ShopZone.contains(id, point))
		local hit = workspace:Raycast(point + Vector3.yAxis * 10, -Vector3.yAxis * 12, params)
		assert(hit and hit.Instance:IsDescendantOf(fortress) and math.abs(hit.Position.Y - point.Y) < .35,
			("Uneven or missing ground %s (%d, %d)"):format(id, x, z))
		samples += 1
	end
	for x = -37, 37, 2 do
		for z = -62, -26, 2 do checkFloor(x, z) end
	end
	for _, sign in {-1, 1} do
		for z = -24, 0, 2 do checkFloor(sign * 30, z) end
	end
	params.FilterDescendantsInstances = {map.Ground}
	local outside = -court.ZVector
	for _, height in {4, 18, 40} do
		for _, offset in {-30, 0, 30} do
			local hit = workspace:Raycast(court.Position + Vector3.yAxis * height + court.XVector * offset, outside * 60, params)
			assert(hit and math.abs(math.abs(hit.Position.X - Config.Origin.X) - map.Ground.Arena.Size.X / 2) < .05,
				"Missing outer guard at " .. id)
		end
	end
end
print(("[FountainCourts] PASS, %d floor samples and 18 boundary checks"):format(samples))
