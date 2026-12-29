--!strict
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local driver = RS:WaitForChild("DuelDriver") :: RemoteEvent
local selection = RS:WaitForChild("HeroSelection") :: RemoteEvent
local state = RS:WaitForChild("SurvivalState")
local lobby = state:WaitForChild("HostLobby")
assert(lobby:IsA("Folder"), "Lobby must not accept client start commands")
local leave = lobby:WaitForChild("Leave") :: RemoteEvent
local playerGui = player:WaitForChild("PlayerGui")
local gui = playerGui:WaitForChild("MatchLobby", 30)
assert(gui and gui:IsA("ScreenGui"), "Village instructions missing")
local village = workspace:WaitForChild("LobbyVillage", 30)
assert(village and village:FindFirstChild("Konoha"), "Missing village")
local config = require(RS.Shared.Config.VillageLobby)
for key,pad in config.Pads do
	local ring = village:FindFirstChild(key)
	local chakra = ring and ring:FindFirstChild("Chakra")
	assert(chakra and chakra:IsA("BasePart"), "Missing seal for "..key)
	local delta = chakra.Position - config.Origin - pad.Offset
	assert(math.abs(delta.X)<.01 and math.abs(delta.Z)<.01, "Seal misses queue position: "..key)
	assert((gui:FindFirstChild(key) ~= nil) == (key == pad.Wing), "Expected one label per side: "..key)
end
assert(not village:FindFirstChild("Classic"), "Hidden battlefield visible in village")

driver.OnClientEvent:Connect(function(action: string)
	if action == "LeaveQueue" then
		local runner = playerGui:WaitForChild("QueueRunner",8)
		assert(runner and runner:IsA("ScreenGui") and runner.Enabled and not gui.Enabled, "Queue overlay missing")
		local run = runner:WaitForChild("Backdrop"):WaitForChild("Run")
		local button = run:WaitForChild("Leave")
		assert(button:IsA("TextButton") and button.Visible and run:FindFirstChild("Forest")
			and run:FindFirstChild("Jump") and village.Parent, "Mini-game or Leave unavailable")
		leave:FireServer()
		local deadline = os.clock()+5
		repeat task.wait(.05) until (gui.Enabled and not runner.Parent) or os.clock() >= deadline
		assert(gui.Enabled and not runner.Parent and village.Parent, "Lobby not restored after Leave")
		driver:FireServer("LeftQueue")
	else
		selection:FireServer(action,state:GetAttribute("RoundId"),"Confirm")
	end
end)
selection.OnClientEvent:Connect(function(ok: boolean, message: string, roundId: number)
	assert(roundId==state:GetAttribute("RoundId"),"Selection answer from another round")
	driver:FireServer("SelectionResult", ok, message)
end)
driver:FireServer("Ready")
