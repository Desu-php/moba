--!strict
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local driver = RS:WaitForChild("DuelDriver") :: RemoteEvent
local selection = RS:WaitForChild("HeroSelection") :: RemoteEvent
driver.OnClientEvent:Connect(function(heroId: string) selection:FireServer(heroId) end)
selection.OnClientEvent:Connect(function(ok: boolean, message: string)
	driver:FireServer("SelectionResult", ok, message)
end)
local gui = player:WaitForChild("PlayerGui"):WaitForChild("HeroSelection",30)
assert(gui, "Hero selection screen missing")
driver:FireServer("Ready")
