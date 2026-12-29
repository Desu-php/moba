--!strict
if not game:GetService("RunService"):IsStudio() then return end
local player = game.Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local runner = gui:WaitForChild("QueueRunner",90)
assert(runner and runner:WaitForChild("Backdrop",5))
task.wait(5)
assert(runner:FindFirstChild("Jump",true) and runner:FindFirstChild("Leave",true))
print("[VillageTraining] PASS QueueRunner")
local leave=game.ReplicatedStorage.SurvivalState.HostLobby.Leave :: RemoteEvent
leave:FireServer()
