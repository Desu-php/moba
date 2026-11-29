--!strict
assert(game:GetService("RunService"):IsStudio() and workspace:GetAttribute("TaijutsuPractice"))
local Players = game:GetService("Players")
local Fighters = require(game.ServerScriptService.Server.Services.FighterStateService)
local chosen: {[Player]: string} = {}
local labels = {RockLee = "Рок Ли", MightGuy = "Майто Гай", OrangeNinja = "Обычная связка"}
local function equip(player: Player, model: Model, style: string)
	local fighter = Fighters.GetOrCreate(model)
	if not fighter then return end
	chosen[player] = style
	Fighters.SetAttackProfile(fighter, style)
	model:SetAttribute("HeroId", style)
	model:SetAttribute("EntityKind", "Hero")
	fighter.humanoid.DisplayName = labels[style]
	fighter.humanoid.WalkSpeed = 19
	for _, limb in model:GetChildren() do
		if limb:IsA("BasePart") and (limb.Name:find("Torso") or limb.Name:find("UpperArm") or limb.Name:find("UpperLeg")) then
			limb.Color = if style == "OrangeNinja" then Color3.fromRGB(216,116,49) elseif style == "RockLee" then Color3.fromRGB(64,128,78) else Color3.fromRGB(54,90,65)
		end
	end
end

for index, style in {"RockLee", "MightGuy", "OrangeNinja"} do
	local stand = Instance.new("Part")
	stand.Name = style
	stand.Anchored = true
	stand.Size = Vector3.new(2, 2, 2)
	stand.Position = Vector3.new((index-2)*6, 1, 7)
	stand.Color = if index == 1 then Color3.fromRGB(100,182,99) elseif index == 2 then Color3.fromRGB(62,124,82) else Color3.fromRGB(212,132,70)
	stand.Parent = workspace
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = labels[style]
	prompt.ActionText = "Выбрать стиль"
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 5
	prompt.Parent = stand
	prompt.Triggered:Connect(function(player)
		if player.Character then equip(player, player.Character, style) end
	end)
end

local hasTargets = false
local function dummy(template: Model, kind: string, position: Vector3, moving: boolean)
	local model = template:Clone()
	for _, child in model:GetDescendants() do
		if child:IsA("LuaSourceContainer") or child:IsA("ForceField") or child:IsA("ObjectValue") then child:Destroy() end
	end
	model.Name = if moving then "Спарринг-партнёр" else "Крип"
	model:SetAttribute("EntityKind", kind)
	model:SetAttribute("HeroId", nil)
	model:SetAttribute("CombatProfileId", "Default")
	local hp = model:FindFirstChildOfClass("Humanoid")
	assert(hp)
	hp.MaxHealth = 500
	hp.Health = hp.MaxHealth
	hp.DisplayName = model.Name
	hp.WalkSpeed = 10
	model:PivotTo(CFrame.new(position))
	model.Parent = workspace
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root:SetNetworkOwner(nil)
	task.spawn(function()
		local side = 1
		while model.Parent and hp.Health > 0 do
			if moving then
				hp:MoveTo(position + Vector3.xAxis * 5 * side)
				side = -side
			end
			task.wait(if moving then 1.05 else .5)
		end
		model:Destroy()
		if template.Parent then dummy(template, kind, position, moving) end
	end)
end
local function bind(player: Player)
	local function spawnFighter(model: Model)
		model:WaitForChild("HumanoidRootPart")
		model:WaitForChild("Humanoid")
		while player.Character == model and not model:IsDescendantOf(workspace) do task.wait() end
		if player.Character ~= model then return end
		equip(player, model, chosen[player] or "RockLee")
		if hasTargets then return end
		hasTargets = true
		model.Archivable = true
		local template = model:Clone()
		template.Parent = game:GetService("ServerStorage")
		dummy(template, "Hero", Vector3.new(0, 4, -4), true)
		dummy(template, "Minion", Vector3.new(3, 4, -5), false)
	end
	player.CharacterAdded:Connect(spawnFighter)
	if player.Character then task.spawn(spawnFighter, player.Character) end
end
Players.PlayerAdded:Connect(bind)
Players.PlayerRemoving:Connect(function(player) chosen[player] = nil end)
for _, player in Players:GetPlayers() do bind(player) end
