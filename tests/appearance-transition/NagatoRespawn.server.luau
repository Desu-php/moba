--!strict
-- Run as a server Script during a Studio solo match with Nagato selected.
assert(game:GetService("RunService"):IsStudio())
local player = assert(game:GetService("Players"):GetPlayers()[1])
local function waitFor(check: () -> boolean, timeout: number, message: string)
	local deadline = os.clock() + timeout
	while not check() do
		assert(os.clock() < deadline, message)
		task.wait(.1)
	end
end
local function checkCostume(character: Model)
	waitFor(function() return character:FindFirstChild("HeroAppearance") ~= nil end, 15, "Missing Nagato costume")
	local folder = assert(character:FindFirstChild("HeroAppearance"))
	assert(folder:GetAttribute("AppearanceForm") == "Nagato")
	assert(folder:GetAttribute("CostumeKey") == "Nagato" and folder:HasTag("RosterR15Costume"))
	assert(folder:GetAttribute("AppearanceVersion") == character:GetAttribute("HeroAppearanceVersion"))
	assert(#folder:GetChildren() == 0, "Geometry must stay local")
	local shared = game:GetService("ReplicatedStorage").Shared
	assert(#require(shared.Combat.RigJoints).Collect(character) == 15)
	local count = 0
	for name, hex in require(shared.Config.RosterTints).Nagato do
		local body = character:FindFirstChild(name)
		assert(body and body:IsA("BasePart") and body.Transparency == 0, name)
		assert(body.Color == Color3.fromHex(hex), name .. " tint")
		count += 1
	end
	assert(count == 15, "Expected all visible R15 segments")
end
local ok, message = pcall(function()
	assert(player:GetAttribute("HeroId") == "Nagato")
	local character = assert(player.Character)
	checkCostume(character)
	for life = 1, 2 do
		local old = character
		local humanoid = old:FindFirstChildOfClass("Humanoid")
		assert(humanoid)
		humanoid.Health = 0
		waitFor(function() return player.Character ~= nil and player.Character ~= old end, 45, "No respawn")
		character = assert(player.Character)
		assert(character:GetAttribute("HeroId") == "Nagato")
		checkCostume(character)
		script:SetAttribute("RespawnsChecked", life)
		task.wait(1)
	end
end)
script:SetAttribute("Result", if ok then "PASS" else tostring(message))
assert(ok, tostring(message))
