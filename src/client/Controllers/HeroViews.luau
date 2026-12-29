--!strict
-- Combat models only. Each caller still tests sight at the body's own position.
local Players = game:GetService("Players")
local Identity = require(game:GetService("ReplicatedStorage").Shared.Game.CloneIdentity)
local Views = {}

function Views.enemyCopies(): {Model}
	local copies: {Model} = {}
	local folder = workspace:FindFirstChild("HeroSummons")
	local me = Players.LocalPlayer
	local own = me.Character
	local team = me:GetAttribute("TeamId")
	if not folder or not own or not team then return copies end
	local round = own:GetAttribute("RoundId")
	for _,m in folder:GetChildren() do
		if not m:IsA("Model") or m:GetAttribute("TeamId") == team
			or m:GetAttribute("RoundId") ~= round or not Identity.cloneOwnerId(m) then continue end
		local hp = m:FindFirstChildOfClass("Humanoid")
		if hp and hp.Health > 0 and m:FindFirstChild("HumanoidRootPart") then table.insert(copies,m) end
	end
	return copies
end

function Views.models(): {Model}
	local models = Views.enemyCopies()
	local bots = workspace:FindFirstChild("TrainingBots")
	if bots then
		for _, m in bots:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("TrainingBotId") then table.insert(models, m) end
		end
	end
	for _,p in Players:GetPlayers() do
		if p.Character then table.insert(models,p.Character) end
	end
	return models
end
return table.freeze(Views)
