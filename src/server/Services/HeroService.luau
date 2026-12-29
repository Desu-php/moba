--!strict
local Metrics=require(script.Parent.SimulationMetrics)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.HeroConfig)
local Combat = require(Shared.Config.CombatConfig)
local Ids = require(Shared.Config.AnimationIds)
local Appearance = require(script.Parent.HeroAppearanceService)
local Teams = require(script.Parent.TeamService)
local SelectionRules = require(Shared.Game.HeroSelectionRules)
local HeroService = {}
local connections: { [Player]: { RBXScriptConnection } } = {}
local prepared: { [Model]: boolean } = setmetatable({}, { __mode = "k" })
local started = false
local selections:{[Player]:number}={}
local choices: {[number]: {heroId: string, roundId: number}} = {}
function HeroService.TrySelect(player: Player, id: any): (boolean, string)
	local state = Teams.GetState()
	if not state then return false, "Матч ещё загружается" end
	local reason = SelectionRules.rejection(state.phase, Teams.IsParticipant(player),
		typeof(id) == "string" and Config.Heroes[id] ~= nil, player:GetAttribute("HeroChosenRound") == state.roundId)
	if reason then return false, reason end
	local heroId = id :: string
	choices[player.UserId] = {heroId = heroId, roundId = state.roundId}
	player:SetAttribute("HeroId", heroId)
	player:SetAttribute("HeroChosenRound", state.roundId)
	Teams.RequestHeroSpawn(player)
	return true, heroId
end
function HeroService.AllReady(): boolean
	local state = Teams.GetState()
	if not state or Teams.Count() == 0 then return false end
	for _, player in Players:GetPlayers() do
		if Teams.IsParticipant(player) then
			local choice = choices[player.UserId]
			if not choice or choice.roundId ~= state.roundId or choice.heroId ~= player:GetAttribute("HeroId")
				or not Teams.IsSpawnReady(player) then return false end
		end
	end
	return true
end
function HeroService.Assign(player: Player, model: Model)
	local id = player:GetAttribute("HeroId")
	if typeof(id) ~= "string" or not Config.Heroes[id] then id = Config.DefaultHero end
	local hero = Config.Heroes[id :: string]
	player:SetAttribute("HeroId", id); model:SetAttribute("HeroId", id)
	model:SetAttribute("CombatProfileId", hero.Profile)
end
local function prepare(player: Player, model: Model)
	HeroService.Assign(player, model)
	-- Never dress a visitor, including a delayed CharacterAppearanceLoaded after queue completion.
	if player:GetAttribute("InVillage") or model:GetAttribute("VillageVisitor") then
		model:SetAttribute("VillageVisitor",true)
		return
	end
	task.spawn(function()
		local humanoid = model:WaitForChild("Humanoid", Combat.CharacterReadyTimeout)
		local head = model:WaitForChild("Head", Combat.CharacterReadyTimeout)
		if player.Character ~= model or not head or not humanoid or not humanoid:IsA("Humanoid") then return end
		if humanoid.RigType ~= Enum.HumanoidRigType.R15 then warn("[Heroes] OrangeNinja needs R15; synchronize default.project.json"); return end
		-- CharacterAdded can run before LoadCharacterAsync parents the new rig to Workspace.
		-- A cached costume completes synchronously, so wait for this specific spawn.
		local deadline = os.clock() + Combat.CharacterReadyTimeout
		while not model:IsDescendantOf(workspace) do
			if player.Character ~= model or player.Parent ~= Players or os.clock() >= deadline then return end
			RunService.Heartbeat:Wait()
		end
		if player.Character ~= model then return end
		Appearance.Apply(model)
		if prepared[model] then return end; prepared[model] = true
		local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = humanoid
		local profile = Combat.Profiles[tostring(model:GetAttribute("CombatProfileId"))]
		local set = if profile then Ids[profile.AnimationSet] else nil
		-- Only explicitly configured, accessible tracks suppress the procedural fallback.
		for key, asset in set or {} do
			if not string.match(asset, "^rbxassetid://[1-9]%d*$") then continue end
			task.spawn(function()
				local animation = Instance.new("Animation"); animation.AnimationId = asset
				local loaded = false
				local ok = pcall(function()
					ContentProvider:PreloadAsync({ animation }, function(_, status) loaded = status == Enum.AssetFetchStatus.Success end)
				end)
				animation:Destroy()
				if model.Parent and player.Character == model then model:SetAttribute("TrackReady_" .. key, ok and loaded) end
			end)
		end
	end)
end
local function bind(player: Player)
	if connections[player] then return end
	local choice = choices[player.UserId]
	local state = Teams.GetState()
	if choice and state and choice.roundId == state.roundId then
		player:SetAttribute("HeroId", choice.heroId); player:SetAttribute("HeroChosenRound", choice.roundId)
	else
		player:SetAttribute("HeroId", Config.DefaultHero); player:SetAttribute("HeroChosenRound", nil)
	end
	connections[player] = {
		player.CharacterAdded:Connect(function(model) prepare(player, model) end),
		player.CharacterAppearanceLoaded:Connect(function(model) prepare(player, model) end),
	}
	if player.Character then prepare(player, player.Character) end
end
function HeroService.Start()
	if started then return end; started = true
	game:GetService("StarterPlayer").LoadCharacterAppearance = false
	local selection = Instance.new("RemoteEvent"); selection.Name = "HeroSelection"; selection.Parent = game.ReplicatedStorage
	selection.OnServerEvent:Connect(function(player: Player, id: any, ...: any)
		if select("#", ...) ~= 0 then return end
		local now = os.clock()
		if now - (selections[player] or -10) < .5 then
			Metrics.calls+=1; selection:FireClient(player, false, "Подождите перед повторным выбором"); return
		end
		selections[player] = now
		local ok, message = HeroService.TrySelect(player, id)
		Metrics.calls+=1; selection:FireClient(player, ok, message)
	end)
	Players.PlayerAdded:Connect(bind)
	Players.PlayerRemoving:Connect(function(player)
		for _, connection in connections[player] or {} do connection:Disconnect() end
		connections[player] = nil; selections[player] = nil
	end)
	for _, player in Players:GetPlayers() do bind(player) end
end
return HeroService
