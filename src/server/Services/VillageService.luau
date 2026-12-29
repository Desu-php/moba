--!strict
local Players = game:GetService("Players")
local Physics = game:GetService("PhysicsService")
local Run = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.VillageLobby)
local Directory = require(script.Parent.RejoinDirectory)
local Sizes = require(Shared.Config.MatchSizes)
local Transport = require(script.Parent.LobbyTransport)
local CrossServer = require(script.Parent.CrossServerQueue)
local Queue = require(Shared.Game.VillageQueue)

local Village = {}
local nextSample = 0
type Arrival = {mode:string, count:number, training:number?, ticket:string, deadline:number}
local gathering: Arrival? = nil
local launch: (string, {Player}, number?) -> ()
local lobby: Folder
local entrances: {SpawnLocation} = {}
local queue: typeof(CrossServer.new(function() end, function() end))
local function set(object: Instance, key: string, value: any)
	if object:GetAttribute(key) ~= value then object:SetAttribute(key, value) end
end

function Village.init(capacity: number)
	local room = Instance.new("Folder")
	room.Name = "VillageBounds"
	local function part(name: string, at: Vector3, size: Vector3): Part
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanTouch, p.CastShadow = name, true, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(223,187,131)
		p.Size, p.Position = size, Config.Origin + at
		p.Transparency = if name == "Court" then 0 else 1
		p.Parent = room
		return p
	end
	local width, depth = Config.MaxX-Config.MinX, Config.MaxZ-Config.MinZ
	part("Court", Vector3.new(0,-1,0), Vector3.new(width+46,2,depth+46))
	for _, x in {Config.MinX-.5,Config.MaxX+.5} do part("Side", Vector3.new(x,6,0), Vector3.new(1,12,depth+2)) end
	for _, z in {Config.MinZ-.5,Config.MaxZ+.5} do part("Edge", Vector3.new(0,6,z), Vector3.new(width+2,12,1)) end
	for _, offset in Config.Gardens do
		local tree = part("Garden",offset+Vector3.new(0,3,0),Vector3.new(6,Config.GardenRadius*2,Config.GardenRadius*2))
		tree.Shape = Enum.PartType.Cylinder
		tree.CFrame *= CFrame.Angles(0,0,math.pi/2)
	end
	-- RespawnLocation is applied after CharacterAdded, including during an avatar reload.
	local columns = {0,-1,1,-2,2}
	for i = 1, capacity do
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "Arrival"..i
		spawn.Anchored, spawn.CanCollide, spawn.CanTouch, spawn.CanQuery = true,false,false,false
		spawn.Neutral, spawn.Transparency, spawn.Duration = true,1,0
		spawn.Size = Vector3.new(.5,.1,.5)
		spawn.Position = Config.Origin + Config.Spawn + Vector3.new(columns[(i-1)%5+1]*4.5,0,math.floor((i-1)/5)*5)
		spawn.Parent = room
		entrances[i] = spawn
	end
	room.Parent = workspace
	if not Physics:IsCollisionGroupRegistered("VillageVisitors") then Physics:RegisterCollisionGroup("VillageVisitors") end
	Physics:CollisionGroupSetCollidable("VillageVisitors","VillageVisitors",false)
end

local function clear(player: Player)
	for _, key in {"QueueMode","QueueSize","QueueCount","QueueTraining","QueueMessage","QueueSince","QueueStatus"} do
		set(player,key,nil)
	end
end

local function freeze(player: Player, locked: boolean)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then return end
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	root.Anchored = locked
	root:SetAttribute("LobbyFrozen",if locked then true else nil)
	local hp = character:FindFirstChildOfClass("Humanoid")
	if hp then
		hp:Move(Vector3.zero)
		hp.WalkSpeed = if locked then 0 else Config.WalkSpeed
		hp.AutoRotate = not locked
	end
end

local function describe(p: Player, mode: string, size: number, training: boolean)
	set(p,"QueueMode",mode)
	set(p,"QueueSize",size)
	set(p,"QueueTraining",training)
	set(p,"QueueCount",1)
	set(p,"QueueSince",workspace:GetServerTimeNow())
end

local function failed(player: Player)
	if player.Parent ~= Players or not player:GetAttribute("InVillage") then return end
	set(player,"QueueStatus","Retry")
	set(player,"QueueMessage","Не удалось перейти на сервер")
end

local function returnGroup(group: {Player}, intent: any?)
	for _, p in group do
		p:SetAttribute("QueueStatus","Departing")
		freeze(p,true)
	end
	Transport.returnToVillage(group,failed,intent)
end

local function offer(p: Player)
	if Run:IsStudio() then return end
	task.spawn(function()
		local route = Directory.lookup(p)
		if not route then
			-- Joining a village can race the old server's PlayerRemoving write.
			task.wait(2)
			if p.Parent == Players and p:GetAttribute("InVillage") then route = Directory.lookup(p) end
		end
		if route and p.Parent == Players and p:GetAttribute("InVillage") then
			set(p,"RejoinMode",route.mode)
			set(p,"RejoinEnds",route.expires)
		end
	end)
end

local function applyIntent(p: Player, intent: any)
	if typeof(intent) ~= "table" then return end
	if intent.action == "ChangeMode" then
		set(p,"SuggestedMode",if intent.mode == "Arena" then "SingleLane" else "Arena")
	elseif intent.action == "Search" and typeof(intent.mode) == "string" and typeof(intent.size) == "number"
		and Sizes.valid(intent.mode,intent.size) then
		set(p,"SearchAfterLoad",intent.mode)
		set(p,"SearchSize",intent.size)
	end
end

function Village.exit(player: Player, seat: number, intent: any)
	player.RespawnLocation = entrances[seat]
	clear(player)
	set(player,"InVillage",true)
	set(player,"ArrivalUsed",true)
	if Run:IsStudio() then
		applyIntent(player,intent)
	else
		returnGroup({player},intent)
	end
end

function Village.enter(player: Player, seat: number)
	player.RespawnLocation = entrances[seat]
	if player:GetAttribute("QueueStatus") ~= "Departing" then clear(player) end
	player:SetAttribute("InVillage",true)
	if player:GetAttribute("ArrivalUsed") then return end
	local mode, count, training, ticket = Transport.arrival(player)
	if mode and count and ticket then
		player:SetAttribute("ArrivalUsed",true)
		local group = gathering
		if not group then
			group = {mode=mode, count=count, training=training, ticket=ticket, deadline=workspace:GetServerTimeNow()+35}
			gathering = group
		end
		if group and group.ticket == ticket and group.mode == mode and group.count == count and group.training == training then
			describe(player,mode,training or count,training ~= nil)
			set(player,"QueueStatus","Gathering")
			return
		end
	end
	if game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then
		returnGroup({player})
	else
		local join = player:GetJoinData()
		if join.SourceGameId == game.GameId and join.SourcePlaceId == game.PlaceId and typeof(join.TeleportData) == "table" then
			applyIntent(player,(join.TeleportData :: any).intent)
		end
		offer(player)
	end
end

function Village.place(player: Player, character: Model, entrance: SpawnLocation)
	character:SetAttribute("VillageVisitor",true)
	character:PivotTo(entrance.CFrame + Vector3.new(0,3.5,0))
	local status = player:GetAttribute("QueueStatus")
	freeze(player,status ~= nil and status ~= "Busy")
end

function Village.release(player: Player)
	local character = player.Character
	local entrance = player.RespawnLocation
	if character and entrance then character:PivotTo(entrance.CFrame + Vector3.new(0,3.5,0)) end
	clear(player)
	freeze(player,false)
end

function Village.lock(player: Player)
	player:SetAttribute("InVillage", nil)
	for _, key in {"RejoinMode","RejoinEnds","SuggestedMode","SearchAfterLoad","SearchSize"} do set(player,key,nil) end
	clear(player)
	freeze(player,true)
end

local function readyRoot(player: Player): BasePart?
	local model = player.Character
	local hp = model and model:FindFirstChildOfClass("Humanoid")
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not model or not model:GetAttribute("VillageVisitor") or not hp or hp.Health <= 0
		or not root or not root:IsA("BasePart") or not player:GetAttribute("HeroSpawnReady") then return nil end
	return root
end

local function dispatch(mode: string, group: {Player}, users: {number}?, reservation: string?, training: number?)
	if Run:IsStudio() then
		launch(mode,group,training)
		return
	end
	for _, player in group do
		set(player,"QueueCount",player:GetAttribute("QueueSize"))
		set(player,"QueueStatus","Departing")
		freeze(player,true)
	end
	Transport.depart(mode,group,failed,users,reservation,training)
end

function Village.returnToHub()
	if not Run:IsStudio() then returnGroup(Players:GetPlayers()) end
end

function Village.attach(folder: Folder, startGroup: (string,{Player},number?)->())
	lobby, launch = folder, startGroup
	queue = CrossServer.new(function(mode, group, users, reservation)
		dispatch(mode,group,users,reservation,nil)
	end,function(player, count, message)
		if player:GetAttribute("QueueStatus") ~= "Searching" then return end
		set(player,"QueueCount",count)
		set(player,"QueueMessage",message)
	end)
	local rejoin = Instance.new("RemoteEvent")
	rejoin.Name = "Rejoin"
	rejoin.OnServerEvent:Connect(function(p: Player)
		if not p:GetAttribute("InVillage") or p:GetAttribute("QueueStatus") or p:GetAttribute("RejoinBusy")
			or ((p:GetAttribute("RejoinEnds") :: number?) or 0) <= workspace:GetServerTimeNow() then return end
		set(p,"RejoinBusy",true)
		local route = Directory.lookup(p)
		if p.Parent ~= Players then return end
		if not route or not p:GetAttribute("InVillage") or p:GetAttribute("QueueStatus") then
			set(p,"RejoinBusy",nil)
			set(p,"RejoinEnds",nil)
			return
		end
		freeze(p,true)
		Transport.rejoin(p,route,function(player)
			set(player,"RejoinBusy",nil)
			set(player,"QueueMessage","Не удалось вернуться в матч")
			freeze(player,false)
		end)
	end)
	rejoin.Parent = lobby
	local leave = Instance.new("RemoteEvent")
	leave.Name = "Leave"
	leave.OnServerEvent:Connect(function(player: Player)
		if not player:GetAttribute("InVillage") then return end
		local status = player:GetAttribute("QueueStatus")
		if not Queue.canLeave(status) then return end
		queue:leave(player)
		if game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then
			returnGroup({player})
		else
			Village.release(player)
		end
	end)
	leave.Parent = lobby
end

function Village.stop()
	gathering = nil
	queue:clear()
end

function Village.update(now: number)
	if now < nextSample then return end
	nextSample = now + Config.PollInterval
	local players = Players:GetPlayers()
	set(lobby,"Visitors",#players)
	local ticket = gathering
	if ticket then
		local ready: {Player} = {}
		for _, p in players do
			if p:GetAttribute("QueueStatus") == "Gathering" and readyRoot(p) then table.insert(ready,p) end
		end
		for _, p in ready do set(p,"QueueCount",#ready) end
		if #ready == ticket.count then
			gathering = nil
			launch(ticket.mode,ready,ticket.training)
		elseif now >= ticket.deadline then
			gathering = nil
			-- Only participants who finished loading may continue searching.
			for _, p in players do
				local intent = if table.find(ready,p) and not ticket.training then
					{action="Search",mode=ticket.mode,size=ticket.count} else nil
				returnGroup({p},intent)
			end
		end
		return
	end
	for _, p in players do
		if not p:GetAttribute("InVillage") or p:GetAttribute("QueueStatus") or p:GetAttribute("RejoinBusy") then continue end
		local root = readyRoot(p)
		if not root or root.Anchored then continue end
		local search = p:GetAttribute("SearchAfterLoad")
		if search then
			local size = p:GetAttribute("SearchSize") :: number
			set(p,"SearchAfterLoad",nil)
			set(p,"SearchSize",nil)
			describe(p,search :: string,size,false)
			freeze(p,true)
			set(p,"QueueStatus","Searching")
			if not queue:join(p,search :: string,size) then Village.release(p) end
			continue
		end
		local point = root.Position - Config.Origin
		for _, pad in Config.Pads do
			local d = point - pad.Offset
			if not Queue.inside(d.X,d.Y,d.Z,pad.Radius) then continue end
			describe(p,pad.Mode,pad.Size,pad.Training)
			freeze(p,true)
			if pad.Training then
				dispatch(pad.Mode,{p},nil,nil,pad.Size)
			else
				set(p,"QueueStatus","Searching")
				if not queue:join(p,pad.Mode,pad.Size) then Village.release(p) end
			end
			if lobby:GetAttribute("Started") then return end
			break
		end
	end
	queue:step(now)
end

return Village
