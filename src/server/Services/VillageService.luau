--!strict
local Players = game:GetService("Players")
local Physics = game:GetService("PhysicsService")
local Run = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.VillageLobby)
local Cards = require(Shared.Config.Battlefields).Cards
local Queue = require(Shared.Game.VillageQueue)
local Transport = require(script.Parent.LobbyTransport)

local Village = {}
local clocks: {[string]: Queue.State} = {}
local nextSample = 0
local gathering: {mode:string, count:number, deadline:number}? = nil
local launch: (string, {Player}) -> ()
local lobby: Folder
local soloRequests: {[Player]: number} = {}

local function set(object: Instance, key: string, value: any)
	if object:GetAttribute(key) ~= value then object:SetAttribute(key, value) end
end

local entrances: {SpawnLocation} = {}

function Village.init(capacity: number)
	local room = Instance.new("Folder")
	room.Name = "VillageBounds"
	local function part(name: string, at: Vector3, size: Vector3)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanTouch, p.CastShadow = name, true, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(223,187,131)
		p.Size, p.Position = size, Config.Origin + at
		p.Transparency = if name == "Court" then 0 else 1
		p.Parent = room
	end
	part("Court", Vector3.new(0,-1,0), Vector3.new(140,2,140))
	for _, x in {-27.5,27.5} do part("Side", Vector3.new(x,6,3), Vector3.new(1,12,44)) end
	for _, z in {-16.5,23.5} do part("Edge", Vector3.new(0,6,z), Vector3.new(56,12,1)) end
	-- Roblox applies RespawnLocation after CharacterAdded. Spawn in the
	-- village itself so there is no frame at a fountain, even with streaming.
	local columns = {0,-1,1,-2,2}
	for i = 1, capacity do
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "Arrival"..i
		spawn.Anchored, spawn.CanCollide, spawn.CanTouch, spawn.CanQuery = true,false,false,false
		spawn.Neutral, spawn.Transparency, spawn.Duration = true,1,0
		spawn.Size = Vector3.new(.5,.1,.5)
		spawn.Position = Config.Origin + Vector3.new(columns[(i-1)%5+1]*4.5,0,13+math.floor((i-1)/5)*5)
		spawn.Parent = room
		entrances[i] = spawn
	end
	room.Parent = workspace
	if not Physics:IsCollisionGroupRegistered("VillageVisitors") then Physics:RegisterCollisionGroup("VillageVisitors") end
	Physics:CollisionGroupSetCollidable("VillageVisitors","VillageVisitors",false)
end

local function resetClocks()
	for _, card in Cards do
		clocks[card.Id] = Queue.new()
		set(lobby,"Count"..card.Id,0)
		set(lobby,"Ends"..card.Id,nil)
	end
end

function Village.enter(player: Player, seat: number)
	player.RespawnLocation = entrances[seat]
	local mode, count = Transport.arrival(player)
	-- An arrival ticket is consumed only on the first join. Subsequent resets
	-- (including an aborted draft) must never replay that teleport.
	if mode and count and not player:GetAttribute("ArrivalUsed") then
		player:SetAttribute("ArrivalUsed", true)
		if not gathering then
			gathering = {mode=mode, count=count, deadline=workspace:GetServerTimeNow()+35}
		end
	end
	player:SetAttribute("InVillage", true)
	player:SetAttribute("QueueMode", nil)
	player:SetAttribute("QueueStatus", if gathering then "Gathering" else nil)
end

function Village.place(character: Model, root: BasePart, hp: Humanoid, entrance: SpawnLocation)
	character:SetAttribute("VillageVisitor", true)
	hp.WalkSpeed = Config.WalkSpeed
	hp.AutoRotate = true
	hp.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	root.Anchored = false
	root:SetAttribute("LobbyFrozen", nil)
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	character:PivotTo(entrance.CFrame + Vector3.new(0,3.5,0))
end

function Village.lock(player: Player)
	player:SetAttribute("InVillage", nil)
	player:SetAttribute("QueueMode", nil)
	player:SetAttribute("QueueStatus", nil)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
		root:SetAttribute("LobbyFrozen", true)
	end
end

local function position(player: Player): Vector3?
	if not player:GetAttribute("InVillage") or player:GetAttribute("QueueStatus") == "Departing" then return nil end
	local model = player.Character
	local hp = model and model:FindFirstChildOfClass("Humanoid")
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not model or not model:GetAttribute("VillageVisitor") or not hp or hp.Health <= 0
		or not root or not root:IsA("BasePart") or root.Anchored then return nil end
	return root.Position - Config.Origin
end

local function modeAt(player: Player): string?
	local point = position(player)
	if point then
		for _, card in Cards do
			local pad = Config.Pads[card.Id]
			if pad then
				local d = point - pad.Offset
				if Queue.inside(d.X,d.Y,d.Z,pad.Radius) then return card.Id end
			end
		end
	end
	return nil
end

local function failed(player: Player)
	if player.Parent ~= Players or not player:GetAttribute("InVillage") then return end
	player:SetAttribute("QueueStatus","Retry")
	player:SetAttribute("QueueMode",nil)
	local m = player.Character
	local root = m and m:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then root.Anchored = false end
end

local function dispatch(mode: string, group: {Player})
	if Run:IsStudio() then
		launch(mode,group)
		return
	end
	for _, player in group do
		player:SetAttribute("QueueStatus","Departing")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then root.Anchored = true end
	end
	Transport.depart(mode, group, failed)
end

function Village.returnToHub()
	if Run:IsStudio() then return end
	local group = Players:GetPlayers()
	if #group == 0 then return end
	for _, p in group do p:SetAttribute("QueueStatus","Departing") end
	Transport.returnToVillage(group, failed)
end

function Village.attach(folder: Folder, startGroup: (string,{Player})->())
	lobby, launch = folder, startGroup
	resetClocks()
	local solo = Instance.new("RemoteEvent")
	solo.Name = "Solo"
	solo.OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		if now < (soloRequests[player] or 0) then return end
		soloRequests[player] = now + .5
		if gathering or lobby:GetAttribute("Started") or player:GetAttribute("QueueStatus")
			or player:GetAttribute("QueueMode") ~= "SingleLane" or modeAt(player) ~= "SingleLane" then return end
		for _, other in Players:GetPlayers() do
			if other ~= player and modeAt(other) == "SingleLane" then return end
		end
		dispatch("SingleLane",{player})
	end)
	solo.Parent = lobby
	Players.PlayerRemoving:Connect(function(p) soloRequests[p] = nil end)
end

function Village.stop()
	gathering = nil
	resetClocks()
end

function Village.update(now: number)
	if now < nextSample then return end
	nextSample = now + Config.PollInterval
	local players = Players:GetPlayers()
	set(lobby,"Visitors",#players)
	local ticket = gathering
	if ticket then
		local ready = {}
		for _, p in players do
			if p:GetAttribute("QueueStatus") == "Gathering" and position(p) then table.insert(ready,p) end
		end
		if #ready == ticket.count and #players == ticket.count then
			gathering = nil
			launch(ticket.mode,ready)
		elseif now >= ticket.deadline then
			gathering = nil
			Village.returnToHub()
		end
		return
	end
	local groups: {[string]: {Player}} = {}
	for _, card in Cards do groups[card.Id] = {} end
	for _, p in players do
		local mode = modeAt(p)
		local status = p:GetAttribute("QueueStatus")
		if status == "Retry" then
			if not mode then p:SetAttribute("QueueStatus",nil) end
			continue
		end
		if status then continue end
		set(p,"QueueMode",mode)
		if mode then table.insert(groups[mode],p) end
	end
	for _, card in Cards do
		local mode = card.Id
		local clock, group = clocks[mode], groups[mode]
		local ids = {}
		for _, p in group do table.insert(ids,p.UserId) end
		if Queue.step(clock,ids,now,Config.MinPlayers,Config.Countdown) then
			dispatch(mode, group)
			if Run:IsStudio() then return end
		end
		set(lobby,"Count"..mode,#group)
		set(lobby,"Ends"..mode,clock.endsAt)
	end
end
return Village
