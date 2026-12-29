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
local Party = require(script.Parent.VillageParty)

local Village = {}
local blocked: {[Player]: string} = {}
local searching: {[Player]: string} = {}
local checkingRejoin: {[Player]: boolean} = {}
local privateHub = false
local function matchServer(): boolean
	return not privateHub and game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
end
local nextSample = 0
type Arrival = {users: {number}, mode:string, count:number, training:number?, ticket:string, deadline:number}
local gathering: Arrival? = nil
type StartGroup = (string, {Player}, number?, {number}?) -> ()
local launch: StartGroup
local lobby: Folder
local bounds: Folder
local available: {SpawnLocation} = {}
local assigned: {[Player]: SpawnLocation} = {}
local entranceCount = 0
local queue: typeof(CrossServer.new(function() end, function() end))
local function set(object: Instance, key: string, value: any)
	if object:GetAttribute(key) ~= value then object:SetAttribute(key, value) end
end

function Village.init()
	local room = Instance.new("Folder")
	bounds = room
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
	for _, offset in Config.Stalls do
		part("Market",offset+Vector3.new(0,3,0),Vector3.new(10,6,15))
	end
	room.Parent = workspace
	if not Physics:IsCollisionGroupRegistered("VillageVisitors") then Physics:RegisterCollisionGroup("VillageVisitors") end
	Physics:CollisionGroupSetCollidable("VillageVisitors","VillageVisitors",false)
end

-- Allocate only for visitors who actually arrive. Reuse the same spawn on
-- avatar reload and release it on departure, independently of combat slots.
local function entrance(player: Player): SpawnLocation
	local current = assigned[player]
	if current then return current end
	local spawn = table.remove(available)
	if not spawn then
		entranceCount += 1
		spawn = Instance.new("SpawnLocation")
		spawn.Name = "Arrival"..entranceCount
		spawn.Anchored, spawn.CanCollide, spawn.CanTouch, spawn.CanQuery = true,false,false,false
		spawn.Neutral, spawn.Transparency, spawn.Duration = true,1,0
		spawn.Size = Vector3.new(.5,.1,.5)
		spawn.Position = Config.arrival(entranceCount)
		spawn.Parent = bounds
	end
	assigned[player] = spawn
	return spawn
end

local function freeEntrance(player: Player)
	local spawn = assigned[player]
	if not spawn then return end
	assigned[player] = nil
	table.insert(available,spawn)
end

-- Pad occupancy is local to this street. The shared queue reserves a team
-- across servers, never this street's physical number within that team.
local function vacate(player: Player)
	blocked[player] = nil
	local id = player:GetAttribute("QueuePad")
	if typeof(id) == "string" and lobby:GetAttribute(id) == player.UserId then
		lobby:SetAttribute(id,nil)
	end
	set(player,"QueuePad",nil)
end

local function clear(player: Player)
	vacate(player)
	searching[player] = nil
	for _, key in {"PartyHint","QueueMode","QueueSize","QueueCount","QueueTraining","QueueMessage","QueueSince","QueueSide","QueueStatus"} do
		set(player,key,nil)
	end
end

local function seatAvatar(root: BasePart, pad: Config.Pad)
	local centre = Config.Origin + pad.Offset
	local pos = Vector3.new(centre.X,root.Position.Y,centre.Z)
	root.CFrame = CFrame.lookAt(pos,pos+Vector3.new(-math.sign(pad.Offset.X),0,.25))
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

-- A results timeout or a cancelled arrival can release several players in the
-- same frame. Keep compatible party returns in one teleport without waiting
-- for anyone to vote, or forcing a player to leave with a teammate.
type Return = {members: {Player}, intent: any}
local returning: {[string]: Return} = {}
local function rememberSide(intent: any, p: Player, side: any)
	if intent and intent.action == "Search" and intent.mode == "SingleLane"
		and (side == "Blue" or side == "Red") then
		intent.sides = intent.sides or {}
		intent.sides[tostring(p.UserId)] = side
	end
end

local function returnGroup(group: {Player}, intent: any?)
	for _, p in group do
		p:SetAttribute("QueueStatus","Departing")
		freeze(p,true)
	end
	local id = if #group == 1 then Party.id(group[1]) else ""
	if id == "" then Transport.returnToVillage(group,failed,intent); return end
	local key = id .. "/" .. (if intent then intent.action.."/"..intent.mode.."/"..intent.size else "")
	local pending = returning[key]
	if pending then
		local p = group[1]
		if intent and intent.sides then rememberSide(pending.intent,p,intent.sides[tostring(p.UserId)]) end
		table.insert(pending.members,p)
		return
	end
	returning[key] = {members=group, intent=intent}
	task.defer(function()
		local batch = returning[key]
		returning[key] = nil
		local online: {Player} = {}
		for _, p in batch.members do
			if p.Parent == Players and p:GetAttribute("QueueStatus") == "Departing" then table.insert(online,p) end
		end
		if #online > 0 then Transport.returnToVillage(online,failed,batch.intent) end
	end)
end

local function offer(p: Player)
	if Run:IsStudio() then return end
	checkingRejoin[p] = true
	task.spawn(function()
		local route = Directory.lookup(p)
		if not route then
			-- Joining a village can race the old server's PlayerRemoving write.
			task.wait(2)
			if p.Parent == Players and p:GetAttribute("InVillage") then route = Directory.lookup(p) end
		end
		checkingRejoin[p] = nil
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
		local side = if typeof(intent.sides) == "table" then intent.sides[tostring(p.UserId)] else nil
		set(p,"SearchSide",if intent.mode == "SingleLane" and (side == "Blue" or side == "Red") then side else nil)
	end
end

function Village.exit(player: Player, intent: any)
	if intent then rememberSide(intent,player,intent.side) end
	player.RespawnLocation = entrance(player)
	clear(player)
	set(player,"InVillage",true)
	set(player,"ArrivalUsed",true)
	if Run:IsStudio() then
		applyIntent(player,intent)
	else
		returnGroup({player},intent)
	end
end

function Village.enter(player: Player)
	player.RespawnLocation = entrance(player)
	if player:GetAttribute("QueueStatus") ~= "Departing" then clear(player) end
	player:SetAttribute("InVillage",true)
	if player:GetAttribute("ArrivalUsed") then return end
	local join = player:GetJoinData()
	local internal = join.SourceGameId == game.GameId and join.SourcePlaceId == game.PlaceId
		and typeof(join.TeleportData) == "table"
	if internal and (join.TeleportData :: any).partyVillage == true and not gathering
		and game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then privateHub = true end
	local mode, count, training, ticket, users = Transport.arrival(player)
	if mode and count and ticket and users and not privateHub then
		player:SetAttribute("ArrivalUsed",true)
		local group = gathering
		if not group then
			group = {users=users, mode=mode, count=count, training=training, ticket=ticket, deadline=workspace:GetServerTimeNow()+35}
			gathering = group
		end
		if group and group.ticket == ticket and group.mode == mode and group.count == count and group.training == training
			and Transport.sameRoster(group.users,users) then
			describe(player,mode,training or count,training ~= nil)
			local index = table.find(users,player.UserId)
			if index and mode == "SingleLane" and not training then
				set(player,"QueueSide",if index % 2 == 1 then "Blue" else "Red")
			end
			set(player,"QueueStatus","Gathering")
			return
		end
	end
	if matchServer() then
		returnGroup({player})
	else
		if internal then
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
	local id = player:GetAttribute("QueuePad")
	local root = character:FindFirstChild("HumanoidRootPart")
	if typeof(id) == "string" and Config.Pads[id] and root and root:IsA("BasePart") then
		seatAvatar(root,Config.Pads[id])
	end
end

function Village.release(player: Player)
	local character = player.Character
	local entrance = player.RespawnLocation
	if character and entrance then character:PivotTo(entrance.CFrame + Vector3.new(0,3.5,0)) end
	clear(player)
	freeze(player,false)
end

function Village.lock(player: Player)
	freeEntrance(player)
	player:SetAttribute("InVillage", nil)
	for _, key in {"RejoinMode","RejoinEnds","SuggestedMode","SearchAfterLoad","SearchSize","SearchSide"} do set(player,key,nil) end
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
		launch(mode,group,training,users)
		return
	end
	for _, player in group do
		searching[player] = nil
		set(player,"QueueCount",player:GetAttribute("QueueSize"))
		set(player,"QueueStatus","Departing")
		freeze(player,true)
	end
	Transport.depart(mode,group,failed,users,reservation,training)
end

function Village.returnToHub()
	if not Run:IsStudio() then returnGroup(Players:GetPlayers()) end
end

local function cancel(player: Player)
	local id = searching[player] or Party.id(player)
	queue:leave(player)
	for other, key in searching do
		if other == player or (id ~= "" and key == id) then
			queue:leave(other)
			if other.Parent == Players then Village.release(other) else searching[other] = nil end
		end
	end
end

local function validGroup(members: {Player}): boolean
	local id = searching[members[1]]
	if id == nil then return false end
	for _, member in members do
		if searching[member] ~= id or member:GetAttribute("QueueStatus") ~= "Searching"
			or not member:GetAttribute("InVillage") then return false end
	end
	return Party.valid(id,members)
end

function Village.attach(folder: Folder, startGroup: StartGroup)
	lobby, launch = folder, startGroup
	queue = CrossServer.new(function(mode, group, users, reservation)
		dispatch(mode,group,users,reservation,nil)
	end,function(player, count, message)
		if player:GetAttribute("QueueStatus") ~= "Searching" then return end
		set(player,"QueueCount",count)
		set(player,"QueueMessage",message)
	end,validGroup)
	Players.PlayerRemoving:Connect(function(player)
		freeEntrance(player)
		checkingRejoin[player] = nil
		vacate(player)
		cancel(player)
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
		if status == "Searching" then
			cancel(player)
		elseif matchServer() then
			returnGroup({player})
		else
			Village.release(player)
		end
	end)
	leave.Parent = lobby
end

function Village.stop()
	gathering = nil
	table.clear(blocked)
	table.clear(searching)
	Party.clear()
	queue:clear()
end

local function updateParty(group: Party.Group, now: number)
	local members = group.members
	local first: Player? = nil
	local canMove = true
	local ready = 0
	local conflict = false
	for _, p in members do
		local status = p:GetAttribute("QueueStatus")
		if checkingRejoin[p] or p:GetAttribute("RejoinBusy") or ((p:GetAttribute("RejoinEnds") :: number?) or 0) > now
			or (status and status ~= "Searching") then canMove = false end
		if not searching[p] then continue end
		if not first then first = p
		elseif p:GetAttribute("QueueSize") ~= first:GetAttribute("QueueSize") or p:GetAttribute("QueueMode") ~= first:GetAttribute("QueueMode") then
			conflict = true
		end
		if readyRoot(p) then ready += 1 end
	end
	-- A group transfer never consumes a live reconnect offer. Re-evaluate after
	-- the offer is used or expires. Keep a common search choice across the hop.
	local target = group.target
	if target and canMove and target ~= game.JobId and target ~= game.PrivateServerId then
		local intent = if first and not conflict and ready == #members
			then {action="Search",mode=first:GetAttribute("QueueMode"),size=first:GetAttribute("QueueSize")} else nil
		for _, p in members do
			rememberSide(intent,p,p:GetAttribute("QueueSide"))
			queue:leave(p)
			clear(p)
			set(p,"QueueStatus","Departing")
			freeze(p,true)
		end
		Transport.toVillageInstance(members,target,failed,group.reserved,intent)
		return
	end

	local hint = if not group.ready then group.message or "Проверяем состав пати…" else nil
	if not hint and first then
		local size = first:GetAttribute("QueueSize") :: number
		if conflict then
			hint = "Пати выбрала разные форматы"
		elseif size < #members then
			hint = "Выберите формат с большим числом мест"
		elseif ready ~= #members then
			local mode = if first:GetAttribute("QueueMode") == "Arena" then "Арена · "..size
				else string.format("Долина · %d×%d",size/2,size/2)
			hint = string.format("Пати %d/%d  ·  %s",ready,#members,mode)
		elseif not queue:joinGroup(members,first:GetAttribute("QueueMode") :: string,size) then
			hint = "Проверяем состав пати…"
		end
	end
	for _, p in members do
		if searching[p] then
			if hint then
				queue:leave(p)
				set(p,"QueueCount",ready)
				set(p,"QueueMessage",hint)
			end
		else
			set(p,"PartyHint",hint or (if #members > 1 then "Пати · выберите разные места в одном формате" else nil))
		end
	end
end

-- Claim before any yielding operation. A second avatar on this footprint
-- remains mobile and must leave it before it can trigger another attempt.
local function claim(p: Player, root: BasePart, id: string, pad: Config.Pad)
	lobby:SetAttribute(id,p.UserId)
	set(p,"QueuePad",id)
	set(p,"QueueSide",pad.Side)
	set(p,"QueueMessage",nil)
	describe(p,pad.Mode,pad.Size,pad.Training)
	freeze(p,true)
	seatAvatar(root,pad)
	if pad.Training then
		dispatch(pad.Mode,{p},nil,nil,pad.Size)
	else
		searching[p] = Party.id(p)
		set(p,"QueueStatus","Searching")
	end
end

local function resume(p: Player, root: BasePart, mode: string)
	local size, side = p:GetAttribute("SearchSize") :: number, p:GetAttribute("SearchSide")
	set(p,"SearchAfterLoad",nil)
	set(p,"SearchSize",nil)
	set(p,"SearchSide",nil)
	for i = 1, size do
		local id = mode..size.."_"..i
		local pad = Config.Pads[id]
		if pad and (not side or side == pad.Side) and not lobby:GetAttribute(id) then
			claim(p,root,id,pad)
			return
		end
	end
	-- A transfer can land in an already occupied village. Never silently
	-- put the returning player on the opposite team or share a footprint.
	set(p,"QueueMessage","Место занято · выбери свободный круг")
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
			launch(ticket.mode,ready,ticket.training,ticket.users)
		elseif now >= ticket.deadline then
			gathering = nil
			-- Only participants who finished loading may continue searching.
			for _, p in players do
				local intent = if table.find(ready,p) and not ticket.training then
					{action="Search",mode=ticket.mode,size=ticket.count} else nil
				rememberSide(intent,p,p:GetAttribute("QueueSide"))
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
			resume(p,root,search :: string)
			continue
		end
		local point = root.Position - Config.Origin
		local previous = blocked[p]
		blocked[p] = nil
		if math.abs(point.X) < 9 then continue end
		for id, pad in Config.Pads do
			local d = point - pad.Offset
			if not Queue.inside(d.X,d.Y,d.Z,pad.Radius) then continue end
			if id == previous or lobby:GetAttribute(id) then
				blocked[p] = id
			else
				claim(p,root,id,pad)
				if lobby:GetAttribute("Started") then return end
			end
			break
		end
	end
	for player, id in searching do
		if Party.id(player) ~= id then cancel(player) end
	end
	for _, p in players do
		if searching[p] == "" then
			if not queue:joinGroup({p},p:GetAttribute("QueueMode") :: string,p:GetAttribute("QueueSize") :: number) then
				Village.release(p)
			end
		end
		if Party.id(p) == "" then set(p,"PartyHint",nil) end
	end
	if not matchServer() then
		for _, group in Party.update(players,now) do updateParty(group,now) end
	end
	queue:step(now)
end

return Village
