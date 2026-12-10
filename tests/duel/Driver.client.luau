--!strict
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local driver = RS:WaitForChild("DuelDriver") :: RemoteEvent
local selection = RS:WaitForChild("HeroSelection") :: RemoteEvent
local lobby = RS:WaitForChild("SurvivalState"):WaitForChild("HostLobby") :: RemoteEvent
driver.OnClientEvent:Connect(function(command: string, slot: number?)
	if command == "Start" or command == "Close" or command == "Open" then
		lobby:FireServer(command, slot)
	else
		selection:FireServer(command)
	end
end)
selection.OnClientEvent:Connect(function(ok: boolean, message: string)
	driver:FireServer("SelectionResult", ok, message)
end)
local gui = player:WaitForChild("PlayerGui"):WaitForChild("MatchLobby",30)
assert(gui, "Host lobby screen missing")
driver:FireServer("Ready")
