--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
assert(game:GetService("RunService"):IsStudio())
local player = Players.LocalPlayer
local remote = Replicated:WaitForChild("LearningTestDriver") :: RemoteEvent
local controllers = player.PlayerScripts:WaitForChild("Client"):WaitForChild("Controllers")
local abilities = require(controllers.AbilityController)

remote.OnClientEvent:Connect(function(id: number, expectedLevel: number)
    local state = player:WaitForChild("HeroState")
    local panel = player.PlayerGui:WaitForChild("AbilityHUD"):WaitForChild("Abilities")
    local rasengan = panel:WaitForChild("AbilitySlot1") :: GuiButton
    local clones = panel:WaitForChild("AbilitySlot2") :: GuiButton
    local limit = os.clock() + 3
    repeat task.wait(.05) until (state:GetAttribute("ProgressionLevel") == expectedLevel
        and clones.Visible and rasengan.Visible == (expectedLevel >= 6)) or os.clock() >= limit
    remote:FireServer(id, {
        level = state:GetAttribute("Level"),
        cloneRank = state:GetAttribute("Rank_ShadowClones"),
        qRank = state:GetAttribute("Rank_Rasengan"),
        manualPoints = state:GetAttribute("SkillPoints"),
        canUseRasengan = abilities.IsUnlocked("Rasengan"),
        clonesVisible = clones.Visible,
        rasenganVisible = rasengan.Visible,
    })
end)
