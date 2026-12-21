--!strict
-- Studio solo on desktop. Start this LocalScript in PlayerScripts once the
-- Naruto portrait is visible, then run Runner.server.luau on the server.
local Run = game:GetService("RunService")
assert(Run:IsStudio())
local player = game:GetService("Players").LocalPlayer
local model = assert(player.Character)
local gui = player:WaitForChild("PlayerGui")
local head = model:FindFirstChild("Head")
assert(head and head:IsA("BasePart") and model:GetAttribute("HeroId") == "OrangeNinja")
local frames, missing, duplicate, blankPortrait = 0, 0, 0, 0
local seen: {[string]: boolean} = {}
local started = os.clock()
repeat
	Run.PreRender:Wait()
	frames += 1
	local outfits = 0
	local hasHeadCostume = false
	for _, folder in model:GetChildren() do
		if folder.Name ~= "HeroAppearance" then continue end
		outfits += 1
		local key = folder:GetAttribute("CostumeKey")
		if typeof(key) ~= "string" or not folder:HasTag("RosterR15Costume") then continue end
		for _, part in folder:GetChildren() do
			if part:IsA("BasePart") and part:GetAttribute("CosmeticBody") == "Head"
				and part.Transparency < 1 and part.LocalTransparencyModifier < 1 then
				hasHeadCostume = true
				seen[key] = true
				break
			end
		end
	end
	if not hasHeadCostume or head.Transparency > 0 or head.LocalTransparencyModifier > 0 then missing += 1 end
	if outfits > 1 then duplicate += 1 end
	if not gui:FindFirstChild("HeroPortrait",true) then blankPortrait += 1 end
until workspace:GetAttribute("AppearanceTransitionQADone") == true or os.clock() - started > 25
local ok = missing == 0 and duplicate == 0 and blankPortrait == 0 and seen.OrangeNinja == true
	and seen.KCM == true and seen.Rikudo == true and model:GetAttribute("HeroVisualForm") == "Normal"
	and workspace:GetAttribute("AppearanceTransitionQADone") == true
player:SetAttribute("AppearanceTransitionQA", game:GetService("HttpService"):JSONEncode({
	ok=ok,frames=frames,missingHeadFrames=missing,blankPortraitFrames=blankPortrait,
	duplicateFrames=duplicate,seen=seen,
}))
assert(ok, "Inspect LocalPlayer.AppearanceTransitionQA")
