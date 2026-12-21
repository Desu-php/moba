--!strict
-- Client in solo Studio Play. Run once per mass cast while normal Naruto stays at base.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsClient())
local hero = assert(game.Players.LocalPlayer.Character)
local body = require(game.ReplicatedStorage.Shared.Combat.RigJoints)
local palette = require(game.ReplicatedStorage.Shared.Config.RosterTints).OrangeNinja
local outfit = assert(hero:FindFirstChild("HeroAppearance"))
assert(outfit:GetAttribute("CostumeKey") == "OrangeNinja")
local detailed = outfit:GetAttribute("RosterDetailed")
assert(typeof(detailed) == "boolean", "Wait for a local costume")
local expected = require(game.ReplicatedStorage.Shared.Abilities.NarutoDefinitions).Clones.MassCount
local checked, parts, welds = 0, 0, 0
for _, rig in workspace.LocalNpcViews:GetChildren() do
	if not rig:IsA("Model") or rig.Name ~= "OrangeNinja_Normal" then continue end
	assert(assert(rig:FindFirstChildOfClass("Humanoid")).RigType == Enum.HumanoidRigType.R15)
	assert(#body.Collect(rig) == 15)
	for name, hex in palette do
		local segment = rig:FindFirstChild(name)
		assert(segment and segment:IsA("BasePart") and segment.Transparency == 0, name)
		assert(segment.Color == Color3.fromHex(hex), name .. " tint")
	end
	local copy = assert(rig:FindFirstChild("HeroAppearance"))
	assert(copy:HasTag("RosterR15Costume") and copy:GetAttribute("CostumeKey") == "OrangeNinja")
	assert(copy:GetAttribute("RosterDetailed") == detailed and copy:GetAttribute("RosterVariant") == outfit:GetAttribute("RosterVariant"))
	local mounts: {[string]: boolean} = {}
	for _, piece in copy:GetChildren() do
		if not piece:IsA("BasePart") or not piece:GetAttribute("HeroCosmetic") then continue end
		local segment = piece:GetAttribute("CosmeticBody") :: string
		local weld = piece:FindFirstChild("FormVisualWeld")
		assert(weld and weld:IsA("Weld") and weld.Part1 == piece and weld.Part0 == rig:FindFirstChild(segment))
		local offset = piece:GetAttribute("CosmeticOffset")
		assert(typeof(offset) == "CFrame" and (weld.C0.Position-offset.Position).Magnitude < .001)
		assert(weld.C0.LookVector:Dot(offset.LookVector) > .9999 and weld.C0.UpVector:Dot(offset.UpVector) > .9999)
		assert(piece.Massless and not piece.CanCollide and not piece.CanQuery and not piece.CanTouch)
		if piece.Transparency < 1 and piece.LocalTransparencyModifier < 1 then mounts[segment] = true end
		parts += 1
		for _, child in piece:GetChildren() do if child:IsA("Weld") then welds += 1 end end
	end
	assert(mounts.Head and mounts.UpperTorso, "Missing head or jacket")
	checked += 1
end
assert(parts == welds, "Each costume piece needs a single mount")
assert(checked == expected, "Wait for every clone to enter the camera radius")
print("PASS Naruto R15", checked, "clones", parts, "costume parts", welds, "welds", if detailed then "mesh" else "fallback")
