-- Fresh solo Studio Play, Classic, Madara, InProgress. Stay still for both casts.
assert(game.RunService:IsStudio() and game.RunService:IsServer() and game.RunService:IsRunning())
local services = game.ServerScriptService.Server.Services
local teams = require(services.TeamService)
local match = teams.GetState()
assert(match and match.phase == "InProgress" and teams.MatchMode() == "Classic")
local players = game.Players:GetPlayers()
assert(#players == 1, "Solo only")
local player = players[1]
local model = player.Character
assert(model and model:GetAttribute("HeroId") == "Madara")

local developer = require(services.DeveloperCommandService)
local ability = require(services.AbilityService)
local madara = require(services.MadaraAbilityService)
local request = 248000
local function cast(id, ...)
	assert(developer.Execute(player, "refresh"))
	request += 1
	assert(ability.TryCast(player, request, model, id, ...))
end

assert(developer.Execute(player, "level 30"))
model:PivotTo(CFrame.lookAlong(Vector3.new(-100, 37.5, 0), Vector3.xAxis))
task.wait(.9)
for pass = 1, 2 do
	local events = {}
	local connection = madara.Visual.Event:Connect(function(message)
		if message.kind == "Madara" and message.character == model then
			table.insert(events, message)
		end
	end)
	local started = workspace:GetServerTimeNow()
	local ok, reason = pcall(function()
		cast("FlowerForest")
		task.wait(9.8)
		cast("GreatFireFront", model:GetPivot().Position + Vector3.xAxis * 36)
		task.wait(4.5)
	end)
	connection:Disconnect()
	assert(ok, reason)

	local sites, burned = {}, {}
	local trees, flowers, burningTrees, burningFlowers = 0, 0, 0, 0
	local groveSeconds, burnSeconds = 0, 0
	for _, event in events do
		local point = event.position
		if event.id == "Tree" or event.id == "Flower" then
			assert(not sites[point], "Duplicate plant")
			local expiry = event.at + event.duration - started
			assert(math.abs(expiry - 37) < .5, "Wrong grove expiry")
			groveSeconds = math.max(groveSeconds, expiry)
			sites[point] = event
			if event.id == "Flower" then flowers += 1 else trees += 1 end
		elseif event.id == "BurningTree" then
			local site = assert(sites[point], "Fire outside grove")
			assert(not burned[point], "Duplicate ignition")
			assert(math.abs(event.duration - 15) < .01, "Wrong burn duration")
			assert(event.at + event.duration <= site.at + site.duration, "Fire outlives plant")
			burnSeconds = math.max(burnSeconds, event.duration)
			burned[point] = true
			if site.id == "Flower" then burningFlowers += 1 else burningTrees += 1 end
		end
	end
	script:SetAttribute("Trees" .. pass, trees)
	script:SetAttribute("Flowers" .. pass, flowers)
	script:SetAttribute("BurningTrees" .. pass, burningTrees)
	script:SetAttribute("BurningFlowers" .. pass, burningFlowers)
	script:SetAttribute("GroveSeconds" .. pass, groveSeconds)
	script:SetAttribute("BurnSeconds" .. pass, burnSeconds)
	assert(trees == 14 and flowers == 10, "Incomplete grove")
	assert(burningTrees > 0 and burningFlowers > 0, "Expected both plant types to ignite")
	script:SetAttribute("Completed", pass)
	if pass == 1 then task.wait(math.max(0, started + 39 - workspace:GetServerTimeNow())) end
end
