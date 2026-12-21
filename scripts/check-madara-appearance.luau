-- Run on the Studio Play client as Madara. The nine extra actors are local
-- mannequin copies. Run during a Wood Armor wave to sample a crowded fight.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsClient() and run:IsRunning())
local player = game.Players.LocalPlayer
local hero = assert(player.Character)
assert(hero:GetAttribute("HeroId") == "Madara", "Select Madara first")
local rig = require(game.ReplicatedStorage.Shared.Combat.RigJoints)
local costume = require(player.PlayerScripts.Client.Controllers.MadaraCostume)
local crowd = Instance.new("Folder")
crowd.Name = "MadaraAppearanceProbe"
crowd.Parent = workspace

local function exercise()
	local copies = {}
	for i = 1, 9 do
		local actor = Instance.new("Model")
		rig.copyBody(hero, actor)
		rig.cosmetic(actor)
		actor:PivotTo(hero:GetPivot() * CFrame.new(((i-1)%3-1)*6, 0, -math.ceil(i/3)*5))
		actor.Parent = crowd
		local skin = Instance.new("Folder")
		skin.Name = "HeroAppearance"
		skin:AddTag("MadaraR15Costume")
		skin.Parent = actor
		table.insert(copies, actor)
	end
	task.wait(.4)
	local detailed = hero.HeroAppearance:GetAttribute("MadaraDetailed")
	assert(detailed ~= nil, "Hero has no costume")
	local count = if detailed then 15 else 75
	for _, actor in copies do
		local skin = actor.HeroAppearance
		assert(skin:GetAttribute("MadaraDetailed") == detailed)
		costume.dress(actor, skin)
		assert(#skin:GetChildren() == count, "Duplicate or incomplete costume")
		assert(actor.Head.Transparency == 0 and actor.UpperTorso.Transparency == 0)
		assert(skin.Gunbai.FormVisualWeld.Part0 == actor.UpperTorso)
		for _, part in skin:GetChildren() do
			assert(part:IsA("BasePart") and part.Massless and not part.Anchored, part.Name)
			assert(not part.CanQuery and not part.CanTouch and not part.CanCollide, part.Name)
			assert(part:GetAttribute("HeroCosmetic") and part:GetAttribute("CosmeticOffset"))
			if detailed then
				assert(part:IsA("MeshPart"))
				assert(part.FormVisualWeld.Part0 == actor:FindFirstChild(part:GetAttribute("CosmeticBody")), part.Name)
			end
		end
	end
	local probe = copies[1]
	local skin = probe.HeroAppearance
	local fan = skin.Gunbai
	local patterns = {}
	for _, rank in {0,1,2,3,4,5,0,4,1,0} do
		probe:SetAttribute("MadaraEyeRank", rank)
		probe:SetAttribute("MadaraEye", rank > 0)
		run.PreRender:Wait()
		local expected = if rank == 2 then 1 else rank
		if detailed then
			assert(skin.Face:GetAttribute("Stage") == expected)
			assert(skin.Face.FormVisualWeld.Part0 == probe.Head)
		else
			local key = skin.Iris.Color:ToHex() .. tostring(skin.Tomoe.Size) .. tostring(skin.Tomoe.Transparency)
			assert(not patterns[key] or patterns[key] == expected, "Fallback eye patterns overlap")
			patterns[key] = expected
		end
		assert(skin.Gunbai == fan and #skin:GetChildren() == count, "Eye swap changed costume")
	end
	local times = {}
	for i = 1, 120 do times[i] = run.PreRender:Wait() * 1000 end
	table.sort(times)
	return {copies=#copies, partsEach=count, detailed=detailed, medianMs=times[60], p95Ms=times[114]}
end
local ok, result = pcall(exercise)
crowd:Destroy()
assert(ok, result)
return game.HttpService:JSONEncode(result)
