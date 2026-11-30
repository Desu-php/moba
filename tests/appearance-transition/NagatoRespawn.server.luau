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
	local dressed: {[BasePart]: boolean} = {}
	for _, piece in folder:GetChildren() do
		assert(piece:IsA("BasePart"))
		local body = character:FindFirstChild(piece:GetAttribute("CosmeticBody") :: string)
		local weld = piece:FindFirstChildOfClass("Weld")
		assert(body and body:IsA("BasePart") and body.Transparency == 1)
		assert(weld and weld.Part0 == body and weld.Part1 == piece and piece.Transparency == 0)
		dressed[body] = true
	end
	for _, body in character:GetChildren() do
		if body:IsA("BasePart") and body.Name ~= "HumanoidRootPart" then assert(dressed[body], body.Name) end
	end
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
