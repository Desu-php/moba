--!strict
-- Client in solo Studio Play. Run once per mass cast while normal Naruto stays at base.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsClient())
local hero = assert(game.Players.LocalPlayer.Character)
local shirt = assert(hero:FindFirstChildOfClass("Shirt")).ShirtTemplate
local pants = assert(hero:FindFirstChildOfClass("Pants")).PantsTemplate
assert(shirt ~= "" and pants ~= "")
local expected = require(game.ReplicatedStorage.Shared.Abilities.NarutoDefinitions).Clones.MassCount
local checked = 0
for _, rig in workspace.LocalNpcViews:GetChildren() do
    if rig.Name ~= "OrangeNinja_Normal" then continue end
    -- R6 silently ignores these clothing templates on an R15 body.
    assert(assert(rig:FindFirstChildOfClass("Humanoid")).RigType == Enum.HumanoidRigType.R15)
    assert(assert(rig:FindFirstChildOfClass("Shirt")).ShirtTemplate == shirt)
    assert(assert(rig:FindFirstChildOfClass("Pants")).PantsTemplate == pants)
    checked += 1
end
assert(checked == expected, "Wait for every clone to enter the camera radius")
print("PASS Naruto clothing", checked)
