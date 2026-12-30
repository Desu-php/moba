--!strict
-- Only in the isolated Studio fixture, never in the release.
assert(game:GetService("RunService"):IsStudio())
local Storage = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local I18n = require(script.Parent:WaitForChild("Client"):WaitForChild("Localization"))
local driver = Storage:WaitForChild("RoundTestDriver") :: RemoteEvent
local state = Storage:WaitForChild("SurvivalState")
local selection = Storage:WaitForChild("HeroSelection") :: RemoteEvent
local results = state:WaitForChild("ArenaReturn") :: RemoteEvent
local shop = Storage:WaitForChild("ItemShop") :: RemoteEvent

local function status()
	local copies = 0
	for _, screen in gui:GetChildren() do
		if screen.Name == "MatchResults" then copies += 1 end
	end
	local screen = gui:FindFirstChild("MatchResults")
	local panel = screen and screen:FindFirstChild("Results",true)
	local title = panel and panel:FindFirstChild("ResultText")
	local source = if title and title:IsA("TextLabel") then I18n.source(title) else ""
	return {
		visible = screen and screen:IsA("ScreenGui") and screen.Enabled,
		-- Validate the displayed translation and report a locale-independent result to the server.
		title = if title and title:IsA("TextLabel") and title.Text == I18n.text(source) then source else "",
		copies = copies,
		complete = panel and panel:FindFirstChild("Replay") and panel:FindFirstChild("ChangeMode")
			and panel:FindFirstChild("Village") and panel:FindFirstChild("Table") and panel:FindFirstChild("Podium") ~= nil,
		roundId = state:GetAttribute("RoundId"),
	}
end
driver.OnClientEvent:Connect(function(id: number, action: string, roundId: number, value: string?)
	if action == "Highlight" or action == "Confirm" then
		selection:FireServer(value, roundId, action)
	elseif action == "Leave" then
		local leave = state:WaitForChild("HostLobby"):WaitForChild("Leave") :: RemoteEvent
		leave:FireServer()
	elseif action == "Buy" then
		-- Duplicate transaction ID must not repeat the debit.
		for _ = 1, 2 do shop:FireServer(1, "IronBlade", roundId) end
	elseif action == "Inspect" then
		local untilTime = os.clock() + 4
		repeat
			local screen = status()
			if screen.roundId == roundId and screen.visible and screen.complete and screen.title ~= "" then break end
			task.wait(.1)
		until os.clock() > untilTime
	elseif action == "Replay" or action == "Search" or action == "Village" or action == "ChangeMode" then
		results:FireServer(action, roundId)
	end
	driver:FireServer(id, status())
end)
gui:WaitForChild("MatchLobby")
driver:FireServer(0, status())
