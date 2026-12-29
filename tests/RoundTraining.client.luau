--!nonstrict
assert(game:GetService("RunService"):IsStudio())
local R=game.ReplicatedStorage
local driver=R:WaitForChild("TrainingRoundDriver")
local me=game.Players.LocalPlayer
local state=R:WaitForChild("SurvivalState")
driver.OnClientEvent:Connect(function(epoch,action)
	if action=="Highlight" or action=="Confirm" then
		R.HeroSelection:FireServer("Neji",epoch,action)
	else
		state.ArenaReturn:FireServer(action,epoch)
		state.ArenaReturn:FireServer(action,epoch)
	end
end)
local reported=0
while task.wait(.2) do
	local gui=me.PlayerGui:FindFirstChild("MatchResults")
	if gui and gui.Enabled and reported~=state:GetAttribute("RoundId") then
		local card=gui:FindFirstChild("Results",true)
		if not card then continue end
		for _,name in {"Replay","ChangeMode","Village"} do
			local button=assert(card:FindFirstChild(name))
			local point=button.AbsolutePosition
			local edge=point+button.AbsoluteSize
			assert(point.X>=0 and point.Y>=0 and edge.X<=workspace.CurrentCamera.ViewportSize.X+1 and edge.Y<=workspace.CurrentCamera.ViewportSize.Y+1,name.." clipped")
		end
		reported=state:GetAttribute("RoundId")
		driver:FireServer(reported,"Results")
	end
end
