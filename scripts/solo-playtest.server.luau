if not game:GetService("RunService"):IsStudio() then return end

local services = game.ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local heroes = require(services.HeroService)
local dev = require(services.DeveloperCommandService)
local state = game.ReplicatedStorage:WaitForChild("SurvivalState")
local players = game:GetService("Players")
local player = players:GetPlayers()[1] or players.PlayerAdded:Wait()
local choice = script:FindFirstChild("HeroId")
local heroId = if choice and choice:IsA("StringValue") then choice.Value else nil

while player.Parent and state:GetAttribute("Phase") ~= "InProgress" do
    dev.Execute(player, "solo")
    -- The default hero still has to be confirmed; a repeated pick is simply rejected.
    if heroId then
        heroes.TrySelect(player, heroId)
    end
    task.wait(.25)
end

if player.Parent and (not heroId or player:GetAttribute("HeroId") == heroId) then
    for _, command in {"level 30", "refresh"} do
        local ok, message = dev.Execute(player, command)
        if not ok then warn(message) end
    end
end
