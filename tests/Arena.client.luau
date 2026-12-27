--!strict
if not game:GetService("RunService"):IsStudio() then return end
local state=game.ReplicatedStorage:WaitForChild("SurvivalState")
repeat task.wait(.1) until state:GetAttribute("ArenaQA")==true and state:GetAttribute("Phase")=="Finished"
task.wait(1)
local gui=game.Players.LocalPlayer.PlayerGui.ArenaHUD
assert(gui.Enabled and gui.Results.Visible and gui.Results.Podium:FindFirstChild("Rank3"))
state.ArenaReturn:FireServer(true,state:GetAttribute("RoundId"))
repeat task.wait(.1) until state:GetAttribute("RoundId")==2 and state:GetAttribute("Phase")=="Finished"
task.wait(.5)
state.ArenaReturn:FireServer(false,2)
