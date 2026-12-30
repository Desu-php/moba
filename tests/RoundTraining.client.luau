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
		-- CoreUISafeInsets and UIScale resolve during rendering on mobile.
		-- Check the rendered controls against both the safe area and the viewport.
		local run=game:GetService("RunService")
		run.PreRender:Wait()
		run.PreRender:Wait()
		local inset=game:GetService("GuiService"):GetGuiInset()
		local viewport=workspace.CurrentCamera.ViewportSize
		for _,name in {"Replay","ChangeMode","Village"} do
			local button=assert(card:FindFirstChild(name))
			local point=button.AbsolutePosition
			local edge=point+button.AbsoluteSize
			local screen=edge+inset
			local safe=gui.AbsolutePosition+gui.AbsoluteSize
			assert(point.X>=gui.AbsolutePosition.X-1 and point.Y>=gui.AbsolutePosition.Y-1
				and edge.X<=safe.X+1 and edge.Y<=safe.Y+1 and screen.X<=viewport.X+1 and screen.Y<=viewport.Y+1,
				string.format("%s clipped at %s .. %s, safe end %s, viewport %s, inset %s",name,tostring(point),
					tostring(edge),tostring(safe),tostring(viewport),tostring(inset)))
		end
		reported=state:GetAttribute("RoundId")
		driver:FireServer(reported,"Results")
	end
end
