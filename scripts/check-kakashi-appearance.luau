-- Run from the Studio server command bar during Play with one spawned character.
-- Only temporary copies of the R15 body are dressed and posed.
local RunService = game:GetService("RunService")
assert(RunService:IsStudio() and RunService:IsRunning() and RunService:IsServer(), "Use the Studio Play server")
local player = assert(game:GetService("Players"):GetPlayers()[1], "Spawn a player first")
local source = assert(player.Character, "Wait for the character to spawn")
local Combat = game.ReplicatedStorage.Shared.Combat
local Rig = require(Combat.RigJoints)
local Poses = require(Combat.HeroPoses)
local Appearance = require(game.ServerScriptService.Server.Services.KakashiAppearanceService)

local function check(rig, folder, active, advanced)
	assert(#Rig.Collect(rig) == 15 and rig.Head.Transparency == 0)
	assert(#folder:GetChildren() == folder:GetAttribute("AppearanceParts"))
	assert(#folder:GetDescendants() == folder:GetAttribute("AppearanceDescendants"))
	assert(folder.LeafCrest and folder.LeafPlate and folder.RightIris and folder.SilverHairLock)
	assert((folder.LeftSharingan.Color.R > .5) == active)
	assert((folder.Tomoe.Size.X > .05) == advanced)
	assert((rig.Head.CFrame:ToObjectSpace(folder.ForeheadProtector.CFrame).Y > .38) == active)
	for _, part in folder:GetChildren() do
		assert(not part.Anchored and part.Massless and not part.CanTouch and not part.CanCollide and not part.CanQuery, part.Name)
		local body = assert(rig:FindFirstChild(part:GetAttribute("CosmeticBody")), part.Name)
		local target = body.CFrame * part:GetAttribute("CosmeticOffset")
		local delta = target:ToObjectSpace(part.CFrame)
		local _, angle = delta:ToAxisAngle()
		assert(delta.Position.Magnitude < .002 and math.abs(angle) < .002, part.Name.." detached")
	end
end

local function exercise(rig, active)
	Rig.copyBody(source, rig)
	Rig.cosmetic(rig)
	rig:PivotTo(CFrame.new(0, 128, 0))
	local head = rig.Head
	rig:SetAttribute("HeroId", "Kakashi")
	rig:SetAttribute("KakashiEyeActive", active)
	Appearance.Apply(rig)
	local folder = rig.HeroAppearance
	Appearance.Apply(rig)
	assert(rig.HeroAppearance == folder and rig.Head == head)
	rig.Parent = workspace
	task.wait(.15)
	check(rig, folder, active, false)

	local function pose(angles)
		for _, entry in Rig.Collect(rig) do
			local a = angles[entry.key]
			entry.joint.Transform = if a then CFrame.Angles(a[1], a[2], a[3]) else CFrame.identity
		end
	end
	pose(Poses.sample("Run", .12, 0))
	rig:SetAttribute("KakashiEyeActive", true)
	rig:SetAttribute("KakashiMangekyoActive", true)
	task.wait(.4)
	check(rig, folder, true, true)
	pose(assert(Poses.melee("Kakashi", 1, .4, .4)))
	rig:SetAttribute("KakashiMangekyoActive", false)
	for i = 1, 5 do
		rig:SetAttribute("KakashiEyeActive", i % 2 == 0)
		task.wait(.04)
	end
	task.wait(.4)
	check(rig, folder, false, false)
end

for _, active in {false, true} do
	local rig = Instance.new("Model")
	local ok, message = pcall(exercise, rig, active)
	rig:Destroy()
	assert(ok, message)
end
print("PASS Kakashi R15, portrait offsets, headband on spawn, running, strike and rapid eye toggles")
