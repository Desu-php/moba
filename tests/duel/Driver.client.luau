--!strict
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local driver = RS:WaitForChild("DuelDriver") :: RemoteEvent
local selection = RS:WaitForChild("HeroSelection") :: RemoteEvent
driver.OnClientEvent:Connect(function(heroId: string)
	selection:FireServer(heroId)
end)
selection.OnClientEvent:Connect(function(ok: boolean, message: string)
	driver:FireServer("SelectionResult", ok, message)
end)
local lobby = RS:WaitForChild("SurvivalState"):WaitForChild("HostLobby")
assert(lobby:IsA("Folder"), "Lobby must not accept client start commands")
local gui = player:WaitForChild("PlayerGui"):WaitForChild("MatchLobby", 30)
assert(gui and gui:IsA("ScreenGui"), "Village instructions missing")
local village = workspace:WaitForChild("LobbyVillage", 30)
assert(village and village:WaitForChild("SingleLane", 5) and village:WaitForChild("Arena", 5), "Missing public circle")
assert(not village:FindFirstChild("Classic"), "Hidden battlefield visible in village")
driver:FireServer("Ready")
