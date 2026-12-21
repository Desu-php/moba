--!strict
-- Standalone visual stress in a fresh Studio Play match. Run after the client
-- probe. The actual KCM session and its combat bonuses remain untouched.
assert(game:GetService("RunService"):IsStudio())
local player = assert(game:GetService("Players"):GetPlayers()[1])
local model = assert(player.Character)
assert(model:GetAttribute("HeroId") == "OrangeNinja" and model:GetAttribute("HeroVisualForm") == "Normal")
local rank, active = model:GetAttribute("KcmRank"), model:GetAttribute("KcmActive")
local function check(key: string)
	local folder = assert(model:FindFirstChild("HeroAppearance"))
	assert(folder:GetAttribute("CostumeKey") == key and folder:HasTag("RosterR15Costume"))
	assert(#folder:GetChildren() == 0, "No server-side costume parts")
end

workspace:SetAttribute("AppearanceTransitionQADone", false)
local ok, message = pcall(function()
	check("OrangeNinja")
	task.wait(.5)
	model:SetAttribute("KcmRank", 1)
	model:SetAttribute("KcmActive", true)
	task.wait(1)
	check("KCM")
	model:SetAttribute("KcmRank", 3)
	task.wait(1)
	check("Rikudo")
	for i = 1,8 do
		model:SetAttribute("KcmActive", i%2 == 0)
		task.wait(.08)
		check(if i%2 == 0 then "Rikudo" else "OrangeNinja")
	end
end)
model:SetAttribute("KcmActive",active)
model:SetAttribute("KcmRank",rank)
task.wait(1)
workspace:SetAttribute("AppearanceTransitionQADone", true)
assert(ok, tostring(message))
check("OrangeNinja")
