--!strict
-- Studio Play, after spawning on either team. Stand still in base form with Alt released.
assert(game:GetService("RunService"):IsStudio())
local player = game:GetService("Players").LocalPlayer
local input = game:GetService("UserInputService")
local starter = game:GetService("StarterPlayer")
local camera = assert(workspace.CurrentCamera)
local shared = game:GetService("ReplicatedStorage").Shared
local settings = require(shared.Config.CameraConfig)
local character = assert(player.Character)
local root = character:WaitForChild("HumanoidRootPart") :: BasePart
local team = player:GetAttribute("TeamId")
assert(team == "Blue" or team == "Red")
assert(starter.DevComputerMovementMode == Enum.DevComputerMovementMode.Scriptable)
assert(not starter.EnableMouseLockOption)
assert(shared.Parent:FindFirstChild("CombatMovement"), "no movement bindings")
assert(camera.CameraType == Enum.CameraType.Scriptable)
assert(input.MouseBehavior == Enum.MouseBehavior.Default and input.MouseIconEnabled)
assert(math.abs(camera.FieldOfView - settings.FieldOfView) < .01)
local forward = camera.CFrame.LookVector
assert(math.abs(math.deg(math.asin(-forward.Y)) - settings.Depression) < .01)
assert((camera.Focus.Position - root.Position).Magnitude < .1, "focus detached from hero")
local point, visible = camera:WorldToViewportPoint(root.Position)
local size = camera.ViewportSize
assert(visible and math.abs(point.X/size.X - .5) < .01 and math.abs(point.Y/size.Y - settings.HeroScreenY) < .01)
local direction = if team == "Blue" then Vector3.xAxis else -Vector3.xAxis
local lane = camera:WorldToViewportPoint(root.Position + direction * 10)
assert(lane.X > point.X and lane.Y < point.Y, "opponent base should be upper right")
local screen = camera:WorldToScreenPoint(root.Position + direction * 10)
local ray = camera:ScreenPointToRay(screen.X, screen.Y)
local raw = camera:ViewportPointToRay(lane.X, lane.Y)
assert(ray.Direction:Dot(raw.Direction) > .99999, "wrong top inset")
local own = root:FindFirstChild("SelfVitals")
assert(own and own:IsA("BillboardGui") and own.Adornee == root and own.Enabled and own.AlwaysOnTop)
assert(own:FindFirstChild("HP") and own:FindFirstChild("MP") and own:FindFirstChild("Level"))
local mode, listener = game:GetService("SoundService"):GetListener()
assert(mode == Enum.ListenerType.ObjectPosition and listener == root, "listener detached from hero")
print("PASS TacticalView", team)
