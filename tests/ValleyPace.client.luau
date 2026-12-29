--!strict
-- Local StudioTestService fixture, paired with ValleyPace.server.luau.
if not game:GetService("RunService"):IsStudio() then return end
local state=game.ReplicatedStorage:WaitForChild("SurvivalState")
repeat task.wait(.1) until state:GetAttribute("ValleyPaceReplay")==1
state.ArenaReturn:FireServer("Replay",1)
