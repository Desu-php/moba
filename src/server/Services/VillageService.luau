--!strict
local Players = game:GetService("Players")
local Physics = game:GetService("PhysicsService")
local Run = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.VillageLobby)
local Accounts = require(script.Parent.AccountService)
local Directory = require(script.Parent.RejoinDirectory)
local Sizes = require(Shared.Config.MatchSizes)
local Transport = require(script.Parent.LobbyTransport)
local CrossServer = require(script.Parent.CrossServerQueue)
local Queue = require(Shared.Game.VillageQueue)
local Party = require(script.Parent.VillageParty)

local Village = {observe = function(_p:Player, _key:string, _value:any?) end}
local blocked: {[Player]: string} = {}
local searching: {[Player]: string} = {}
type Probe = {deadline: number, nextAt: number, graceEnds: number, interval: number, busy: boolean,
	request: number, timeout: number, manualAfter: number, nonce: string?}
type Journey = {kind: "Village" | "Party" | "Match", intent: any?, target: string?, users: {number}?,
	training: number?, expires: number?}
type Retry = {journey: Journey, party: string, token: number}
local probes: {[Player]: Probe} = {}
local retries: {[Player]: Retry} = {}
local continuing: {[Player]: {users: {number}, deadline: number}} = {}
local declined: {[Player]: string} = {}
local nextInput: {[Player]: number} = {}
local retryId = 0
local privateHub = false
local arrivalClosed = false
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
	return assert(spawn)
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
	retries[player],continuing[player] = nil,nil
	for _, key in {"PartyHint","QueueMode","QueueSize","QueueCount","QueueTraining","QueueMessage","QueueSince","QueueSide","QueueStatus","QueueRetry","PartyReady","PartyTotal","QuickFilter"} do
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

-- The failed member can retry independently of members already in transit.
-- The client supplies only a button action and a single-use prompt number.
local function failure(group: {Player}, journey: Journey): (Player) -> ()
	local parties: {[Player]: string} = {}
	for _, p in group do parties[p] = Party.id(p) end
	return function(player: Player)
		if player.Parent ~= Players or not player:GetAttribute("InVillage")
			or player:GetAttribute("QueueStatus") ~= "Departing" then return end
		retryId += 1
		retries[player] = {journey=journey, party=parties[player], token=retryId}
		set(player,"QueueRetry",retryId)
		set(player,"QueueMessage","Не удалось перейти на сервер")
		set(player,"QueueStatus","Retry")
	end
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

local function sendHome(group: {Player}, intent: any?)
	if intent and intent.action == "Search" and not intent.roster then
		local id = Party.id(group[1])
		if id ~= "" then
			intent.roster = {}
			for _, member in Players:GetPlayers() do
				if Party.id(member) == id then table.insert(intent.roster,member.UserId) end
			end
		end
	end
	Transport.returnToVillage(group,failure(group,{kind="Village",intent=intent}),intent)
end

local function returnGroup(group: {Player}, intent: any?)
	-- A return to the village is always allowed. A search attached to that
	-- return (including a retry after a failed teleport) is a new admission.
	if intent and intent.action == "Search" and not Accounts.canStartRewardedMatch() then intent = nil end
	for _, p in group do
		if intent and intent.action == "Search" then
			describe(p,intent.mode,intent.size,false)
			set(p,"QueueSide",if intent.sides then intent.sides[tostring(p.UserId)] else nil)
		end
		p:SetAttribute("QueueStatus","Departing")
		freeze(p,true)
	end
	local id = if #group == 1 then Party.id(group[1]) else ""
	if id == "" then sendHome(group,intent); return end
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
		if #online > 0 then sendHome(online,batch.intent) end
	end)
end

local function hideOffer(p: Player)
	set(p,"RejoinMode",nil)
	set(p,"RejoinEnds",nil)
	if p:GetAttribute("QueueMessage") == "Не удалось вернуться в матч" then set(p,"QueueMessage",nil) end
end

-- The original server can still be executing PlayerRemoving. Poll only for
-- one return window. A route always carries the original absolute deadline.
local function checkOffer(p: Player, probe: Probe, clicked: boolean, now: number)
	probe.request += 1
	probe.busy,probe.timeout = true,now+8
	local request = probe.request
	if clicked then
		Village.observe(p,"ReturnAttempt",nil)
		probe.manualAfter = now+1
		set(p,"RejoinBusy",true)
	end
	task.spawn(function()
		local route, status = Directory.lookup(p)
		if probes[p] ~= probe or probe.request ~= request or p.Parent ~= Players or not p:GetAttribute("InVillage") then return end
		probe.busy = false
		if status=="Unavailable" then Village.observe(p,"Memory","Route") end
		local at = workspace:GetServerTimeNow()
		local previous = probe.nonce
		if route and route.expires > at then
			probe.nonce = route.nonce
			probe.interval = 6
			probe.deadline = route.expires
			if p:GetAttribute("QueueMessage")=="Не удалось вернуться в матч" then set(p,"QueueMessage",nil) end
			set(p,"RejoinMode",route.mode)
			set(p,"RejoinEnds",route.expires)
		elseif status ~= "Unavailable" or ((p:GetAttribute("RejoinEnds") :: number?) or 0) <= at then
			probe.nonce = nil
			hideOffer(p)
		end
		probe.nextAt = if probe.deadline-at > 1 then math.min(at+probe.interval,probe.deadline-1) else probe.deadline
		probe.interval = math.min(6,probe.interval*2)
		if not clicked then return end
		if not route or route.expires <= at or previous ~= route.nonce or p:GetAttribute("QueueStatus") then
			set(p,"RejoinBusy",nil)
			Village.observe(p,"ReturnOutcome",status or "Missing")
			if status == "Unavailable" then set(p,"QueueMessage","Не удалось вернуться в матч") end
			return
		end
		freeze(p,true)
		Transport.rejoin(p,route,function(player)
			Village.observe(player,"ReturnOutcome","Teleport")
			if not player:GetAttribute("InVillage") then return end
			set(player,"RejoinBusy",nil)
			set(player,"QueueMessage","Не удалось вернуться в матч")
			freeze(player,false)
		end)
	end)
end

local function offer(p: Player)
	if Run:IsStudio() then return end
	local now = workspace:GetServerTimeNow()
	local probe: Probe = {deadline=now+Directory.window,nextAt=now,graceEnds=now+3,interval=1,busy=false,request=0,timeout=0,manualAfter=0}
	probes[p] = probe
	checkOffer(p,probe,false,now)
end

local function pollOffers(now: number)
	for p, probe in probes do
		if probe.busy and now >= probe.timeout then
			probe.request += 1
			probe.busy,probe.nextAt = false,now+1
			set(p,"RejoinBusy",nil)
		end
		if now >= probe.deadline then
			if probe.busy then set(p,"RejoinBusy",nil) end
			probes[p] = nil
			hideOffer(p)
		elseif not probe.busy and now >= probe.nextAt and not p:GetAttribute("RejoinBusy")
			and (not p:GetAttribute("QueueStatus") or p:GetAttribute("QueueStatus")=="Searching") then
			checkOffer(p,probe,false,now)
		end
	end
end

local function applyIntent(p: Player, intent: any)
	if typeof(intent) ~= "table" then return end
	if intent.action == "Party" and typeof(intent.choices) == "table" then
		intent = intent.choices[tostring(p.UserId)]
		if typeof(intent) ~= "table" then return end
	end
	if intent.action == "ChangeMode" then
		set(p,"SuggestedMode",if intent.mode == "Arena" then "SingleLane" else "Arena")
	elseif intent.action == "Search" and typeof(intent.mode) == "string" and typeof(intent.size) == "number"
		and Queue.validSearch(intent.mode,intent.size,1) and Accounts.canStartRewardedMatch() then
		if typeof(intent.roster) == "table" and #intent.roster > 1 then
			if Party.id(p) == "" or not table.find(intent.roster,p.UserId) then return end
			continuing[p] = {users=intent.roster, deadline=workspace:GetServerTimeNow()+Sizes.Search.PartyGrace}
		end
		set(p,"SearchAfterLoad",intent.mode)
		set(p,"SearchSize",intent.size)
		local side = if typeof(intent.sides) == "table" then intent.sides[tostring(p.UserId)] else nil
		set(p,"SearchSide",if intent.mode == "SingleLane" and (side == "Blue" or side == "Red") then side else nil)
	end
end

function Village.exit(player: Player, intent: any)
	local last = player:GetAttribute("PreviousFilter")
	if intent and (intent.action=="Quick" or (intent.action=="Search" and last)) then
		intent = {action="Search",mode=if intent.action=="Quick" then "Any" else last,size=0}
	end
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
	-- A results reset may run while the first player is still retrying.
	if player:GetAttribute("QueueStatus") ~= "Departing" and not retries[player] then clear(player) end
	player:SetAttribute("InVillage",true)
	if player:GetAttribute("ArrivalUsed") then return end
	local join = player:GetJoinData()
	local internal = join.SourceGameId == game.GameId and join.SourcePlaceId == game.PlaceId
		and typeof(join.TeleportData) == "table"
	if internal and (join.TeleportData :: any).partyVillage == true and not gathering and not arrivalClosed
		and game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then privateHub = true end
	local mode, count, training, ticket, users = Transport.arrival(player)
	if mode and count and ticket and users and not privateHub and not arrivalClosed then
		player:SetAttribute("ArrivalUsed",true)
		local group = gathering
		if not group then
			group = {users=users, mode=mode, count=count, training=training, ticket=ticket, deadline=workspace:GetServerTimeNow()+35}
			gathering = group
		end
		if group and group.ticket == ticket and group.mode == mode and group.count == count and group.training == training
			and Transport.sameRoster(group.users,users) then
			local data: any = join.TeleportData
			local filter = if internal and typeof(data.filters)=="table" then data.filters[tostring(player.UserId)] else nil
			set(player,"PreviousFilter",if filter=="Any" or filter==mode then filter else nil)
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
	probes[player],declined[player] = nil,nil
	player:SetAttribute("InVillage", nil)
	for _, key in {"RejoinMode","RejoinEnds","RejoinBusy","SuggestedMode","SearchAfterLoad","SearchSize","SearchSide"} do set(player,key,nil) end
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

local function dispatch(mode: string, group: {Player}, users: {number}?, reservation: string?, training: number?, deadline: number?)
	-- Also covers a committed batch arriving after the pause and retries of
	-- an already issued ticket. Training is always an explicit choice.
	if not training and not Accounts.canStartRewardedMatch() then
		for _, p in group do Village.release(p) end
		return
	end
	for _,p in group do
		if not training and users then
			if p:GetAttribute("QueueStatus")=="Searching" then
				set(p,"PreviousFilter",p:GetAttribute("QuickFilter"))
			end
			set(p,"QueueMode",mode)
			set(p,"QueueSize",#users)
			local seat = table.find(users,p.UserId)
			if seat and mode=="SingleLane" then set(p,"QueueSide",if seat%2==1 then "Blue" else "Red") end
		elseif training then
			set(p,"PreviousFilter",nil)
		end
		Village.observe(p,"Matched",{mode=mode,size=if users then #users else training,bots=training~=nil})
	end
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
	local expires = deadline or workspace:GetServerTimeNow()+35
	local retry: Journey = {kind="Match",target=reservation,users=users,training=training,expires=expires}
	Transport.depart(mode,group,failure(group,retry),users,reservation,training,expires)
end

function Village.returnToHub()
	if not Run:IsStudio() then returnGroup(Players:GetPlayers()) end
end

local function cancel(player: Player)
	local id = searching[player] or Party.id(player)
	queue:leave(player)
	for other, key in searching do
		if other == player or (id ~= "" and key == id) then
			Village.observe(other,"Cancel",nil)
			queue:leave(other)
			if other.Parent == Players then Village.release(other) else searching[other] = nil end
		end
	end
end

local function validGroup(members: {Player}): boolean
	if not Accounts.canStartRewardedMatch() then return false end
	local id = searching[members[1]]
	if id == nil then return false end
	for _, member in members do
		if searching[member] ~= id or member:GetAttribute("QueueStatus") ~= "Searching"
			or not member:GetAttribute("InVillage") then return false end
		local expected = continuing[member]
		if expected then
			if #expected.users ~= #members then return false end
			for _, p in members do if not table.find(expected.users,p.UserId) then return false end end
		end
	end
	return Party.valid(id,members)
end

local function resolveFailure(player: Player, action: unknown, token: unknown)
	local retry = retries[player]
	if not retry or token ~= retry.token or (action ~= "Retry" and action ~= "Cancel") then return end
	retries[player] = nil
	set(player,"QueueRetry",nil)
	set(player,"QueueMessage",nil)
	local journey = retry.journey
	local same = Party.id(player) == retry.party
	if action == "Cancel" or not same then
		if matchServer() then
			clear(player)
			returnGroup({player})
		else
			if journey.kind == "Party" then declined[player] = Party.id(player) end
			Village.release(player)
		end
	elseif journey.kind == "Village" then
		returnGroup({player},journey.intent)
	elseif journey.kind == "Party" then
		-- The former target may have filled or expired. Re-elect and let the
		-- regular co-location path move this member, keeping their consent.
		Party.invalidate(retry.party)
		Village.release(player)
		applyIntent(player,journey.intent)
	else
		local mode = player:GetAttribute("QueueMode") :: string
		if journey.training or (journey.expires or 0) > workspace:GetServerTimeNow() then
			dispatch(mode,{player},journey.users,journey.target,journey.training,if journey.training then nil else journey.expires)
		else
			-- An expired reservation must never open another copy of that match.
			local filter = player:GetAttribute("PreviousFilter")
			local intent = {action="Search",mode=filter or mode,size=if filter then 0 else player:GetAttribute("QueueSize")}
			if not filter then rememberSide(intent,player,player:GetAttribute("QueueSide")) end
			Village.release(player)
			applyIntent(player,intent)
		end
	end
end

-- Publish only counts, never tokens, destinations or cross-server identities.
-- A missing sample clears the numbers instead of showing an empty queue.
local function display(snapshot: {[string]: {count:number, blue:number, red:number}}?)
	for mode, sizes in Sizes.Options do
		for _, size in sizes do
			local row = snapshot and snapshot[mode.."/"..size]
			local key = "Waiting"..mode..size
			set(lobby,key,if row then row.count else nil)
			if mode=="SingleLane" then
				set(lobby,key.."Blue",if row then row.blue else nil)
				set(lobby,key.."Red",if row then row.red else nil)
			end
		end
	end
end

local function begin(p: Player, mode: string, size: number, source: string, side: string?)
	declined[p]=nil
	describe(p,mode,size,false)
	set(p,"QueueMessage",nil)
	set(p,"QueueSide",side)
	set(p,"QuickFilter",if size==0 then mode else nil)
	searching[p]=Party.id(p)
	freeze(p,true)
	set(p,"QueueStatus","Searching")
	Village.observe(p,"Queue",{mode=mode,size=size,side=side,bots=false,source=source})
end

local function button(p: Player, action: unknown, mode: unknown, size: unknown, stamp: unknown)
	if not p:GetAttribute("InVillage") or p:GetAttribute("RejoinBusy") or p:GetAttribute("SearchAfterLoad")
		or lobby:GetAttribute("Started") or matchServer() or not readyRoot(p) then return end
	local status = p:GetAttribute("QueueStatus")
	local now = workspace:GetServerTimeNow()
	if now < (nextInput[p] or 0) or typeof(mode)~="string" then return end
	if action ~= "Practice" and not Accounts.canStartRewardedMatch() then return end
	if action=="Quick" and status==nil and Queue.validSearch(mode,0,1) then
		local total=(p:GetAttribute("PartyTotal") :: number?) or 1
		if not Queue.validSearch(mode,0,total) then
			set(p,"QueueMessage","Выберите формат с большим числом мест")
			return
		end
		nextInput[p]=now+Sizes.Search.InputCooldown
		begin(p,mode,0,"Quick",nil)
		return
	end
	-- A delayed choice from a previous search must never replace a new one.
	if status~="Searching" or not searching[p] or stamp~=p:GetAttribute("QueueSince") or typeof(stamp)~="number" then return end
	local elapsed = now-stamp
	local alone = searching[p]=="" and Party.id(p)==""
	if action=="Practice" and alone and elapsed>=Sizes.Search.Choices and Sizes.Training[mode] then
		nextInput[p]=now+Sizes.Search.InputCooldown
		queue:leave(p)
		vacate(p)
		searching[p],continuing[p]=nil,nil
		Village.observe(p,"Switch","Training")
		set(p,"QueueSide",nil)
		set(p,"QueueMessage",nil)
		describe(p,mode,Sizes.Training[mode],true)
		Village.observe(p,"Queue",{mode=mode,size=Sizes.Training[mode],bots=true,source="Practice"})
		dispatch(mode,{p},nil,nil,Sizes.Training[mode])
		return
	end
	local expand = action=="Expand" and elapsed>=Sizes.Search.Choices and mode=="Any" and size==0 and p:GetAttribute("QueueMode")~="Any"
	local change = action=="Alternative" and alone and elapsed>=Sizes.Search.Alternatives
		and typeof(size)=="number" and Sizes.valid(mode,size) and (mode~=p:GetAttribute("QueueMode") or size~=p:GetAttribute("QueueSize"))
		and ((lobby:GetAttribute("Waiting"..mode..size) :: number?) or 0)>0
	if not expand and not change then return end
	nextInput[p]=now+Sizes.Search.InputCooldown
	queue:leave(p)
	vacate(p)
	Village.observe(p,"Switch",action)
	begin(p,mode,size :: number,if expand then "Expand" else "Alternative",nil)
end

function Village.attach(folder: Folder, startGroup: StartGroup)
	lobby, launch = folder, startGroup
	queue = CrossServer.new(function(mode, group, users, reservation, deadline)
		dispatch(mode,group,users,reservation,nil,deadline)
	end,function(player, count, message)
		if player:GetAttribute("QueueStatus") ~= "Searching" then return end
		set(player,"QueueCount",count)
		set(player,"QueueMessage",message)
	end,validGroup,display)
	local quick = Instance.new("RemoteEvent")
	quick.Name="QuickPlay"
	quick.OnServerEvent:Connect(button)
	quick.Parent=lobby
	Players.PlayerRemoving:Connect(function(player)
		freeEntrance(player)
		nextInput[player]=nil
		probes[player],retries[player],declined[player],continuing[player] = nil,nil,nil,nil
		vacate(player)
		cancel(player)
	end)
	local rejoin = Instance.new("RemoteEvent")
	rejoin.Name = "Rejoin"
	rejoin.OnServerEvent:Connect(function(p: Player)
		local probe = probes[p]
		local now = workspace:GetServerTimeNow()
		if not probe or probe.busy or now < probe.manualAfter or not p:GetAttribute("InVillage")
			or p:GetAttribute("QueueStatus") or p:GetAttribute("RejoinBusy")
			or ((p:GetAttribute("RejoinEnds") :: number?) or 0) <= now then return end
		checkOffer(p,probe,true,now)
	end)
	rejoin.Parent = lobby
	local leave = Instance.new("RemoteEvent")
	leave.Name = "Leave"
	leave.OnServerEvent:Connect(function(player: Player, action: unknown, token: unknown)
		if not player:GetAttribute("InVillage") then return end
		local status = player:GetAttribute("QueueStatus")
		if not Queue.canLeave(status) then return end
		if status == "Retry" then resolveFailure(player,action,token)
		elseif status == "Searching" and action == nil then cancel(player) end
	end)
	leave.Parent = lobby
end

function Village.stop()
	gathering = nil
	if matchServer() then arrivalClosed = true end
	table.clear(blocked)
	table.clear(searching)
	table.clear(probes)
	table.clear(continuing)
	table.clear(declined)
	Party.clear()
	queue:clear()
end

local function updateParty(group: Party.Group, now: number)
	local members = group.members
	local first: Player? = nil
	local canMove = true
	local ready = 0
	local conflict = false
	local filter, exact = "Any", 0
	local flexible, blue, red = false,false,false
	for _, p in members do
		local status = p:GetAttribute("QueueStatus")
		local probe = probes[p]
		if (probe and (probe.busy or now < probe.graceEnds)) or declined[p] == Party.id(p)
			or p:GetAttribute("RejoinBusy") or ((p:GetAttribute("RejoinEnds") :: number?) or 0) > now
			or (status and status ~= "Searching") then canMove = false end
		if not searching[p] then continue end
		if not first then first = p end
		local selected = p:GetAttribute("QueueMode") :: string
		local seats = p:GetAttribute("QueueSize") :: number
		flexible = flexible or seats==0
		blue = blue or p:GetAttribute("QueueSide")=="Blue"
		red = red or p:GetAttribute("QueueSide")=="Red"
		if selected~="Any" then
			if filter~="Any" and selected~=filter then conflict=true end
			filter=selected
		end
		if seats>0 then
			if exact>0 and exact~=seats then conflict=true end
			exact=seats
		end
		if readyRoot(p) then ready += 1 end
	end
	-- A group transfer never consumes a live reconnect offer. Re-evaluate after
	-- the offer is used or expires. Keep a common search choice across the hop.
	local target = group.target
	if target and canMove and target ~= game.JobId and target ~= game.PrivateServerId then
		-- A member who hasn't chosen a circle must never be enrolled by a
		-- teammate. Preserve the individual choices across a split arrival.
		local choices: {[string]: any} = {}
		for _, p in members do
			local mode = if searching[p] then p:GetAttribute("QueueMode") else p:GetAttribute("SearchAfterLoad")
			if mode then
				local size = if searching[p] then p:GetAttribute("QueueSize") else p:GetAttribute("SearchSize")
				local expected = continuing[p]
				local choice = {action="Search",mode=mode,size=size,roster=if expected then expected.users else group.roster}
				rememberSide(choice,p,p:GetAttribute("QueueSide") or p:GetAttribute("SearchSide"))
				choices[tostring(p.UserId)] = choice
				set(p,"SearchAfterLoad",nil)
				set(p,"SearchSide",nil)
				set(p,"SearchSize",nil)
			end
			queue:leave(p)
			clear(p)
			set(p,"QueueStatus","Departing")
			freeze(p,true)
		end
		local intent = if next(choices) then {action="Party",choices=choices} else nil
		Transport.toVillageInstance(members,target,failure(members,{kind="Party",intent=intent}),group.reserved,intent)
		return
	end

	local hint = if not group.ready then group.message or "Проверяем состав пати…" else nil
	if not hint and first then
		local size = exact
		if conflict or (flexible and blue and red) then
			hint = "Пати выбрала разные форматы"
		elseif not Queue.validSearch(filter,size,#members)
			or (flexible and filter=="SingleLane" and size>0 and #members>size/2) then
			hint = "Выберите формат с большим числом мест"
		elseif ready ~= #members then
			local mode = if size==0 then "Быстрый бой" elseif filter == "Arena" then "Арена · "..size
				else string.format("Долина · %d×%d",size/2,size/2)
			hint = string.format("Пати %d/%d  ·  %s",ready,#members,mode)
		elseif not queue:joinGroup(members,filter,size) then
			hint = "Проверяем состав пати…"
		else
			for _, p in members do continuing[p] = nil end
		end
	end
	for _, p in members do
		set(p,"PartyReady",ready)
		set(p,"PartyTotal",if group.roster then #group.roster else #members)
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
local function claim(p: Player, root: BasePart, id: string, pad: Config.Pad, returningPlayer: boolean?)
	declined[p] = nil
	lobby:SetAttribute(id,p.UserId)
	set(p,"QueuePad",id)
	set(p,"QueueSide",pad.Side)
	set(p,"QueueMessage",nil)
	describe(p,pad.Mode,pad.Size,pad.Training)
	Village.observe(p,"Queue",{mode=pad.Mode,size=pad.Size,side=pad.Side,bots=pad.Training,source=if returningPlayer then "Repeat" else "Circle"})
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
	if size==0 then
		begin(p,mode,0,"Repeat",nil)
		return
	end
	for i = 1, size do
		local id = mode..size.."_"..i
		local pad = Config.Pads[id]
		if pad and (not side or side == pad.Side) and not lobby:GetAttribute(id) then
			claim(p,root,id,pad,true)
			return
		end
	end
	-- A transfer can land in an already occupied village. Never silently
	-- put the returning player on the opposite team or share a footprint.
	continuing[p] = nil
	set(p,"QueueMessage","Место занято · выбери свободный круг")
end

function Village.update(now: number)
	if now < nextSample then return end
	nextSample = now + Config.PollInterval
	pollOffers(now)
	local players = Players:GetPlayers()
	set(lobby,"Visitors",#players)
	local paused = not Accounts.canStartRewardedMatch()
	set(lobby,"RewardsPaused",paused)
	local ticket = gathering
	if ticket then
		if paused and not ticket.training then
			-- An in-flight teleport cannot be withdrawn. Close this reservation
			-- at the destination, including late arrivals, without requeueing it.
			gathering,arrivalClosed = nil,true
			for _, p in players do
				if p:GetAttribute("QueueStatus") == "Gathering" then returnGroup({p}) end
			end
			return
		end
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
			arrivalClosed = true
			-- Only participants who finished loading may continue searching.
			for _, p in players do
				if p:GetAttribute("QueueStatus") ~= "Gathering" then continue end
				Village.observe(p,"Aborted","ArrivalTimeout")
				local filter = p:GetAttribute("PreviousFilter")
				local intent = if table.find(ready,p) and not ticket.training then
					{action="Search",mode=filter or ticket.mode,size=if filter then 0 else ticket.count} else nil
				if not filter then rememberSide(intent,p,p:GetAttribute("QueueSide")) end
				returnGroup({p},intent)
			end
		end
		return
	end
	for _, p in players do
		if paused then
			if searching[p] ~= nil then
				queue:leave(p)
				Village.observe(p,"Switch","SavePause")
				Village.release(p)
			end
			if p:GetAttribute("SearchAfterLoad") then
				continuing[p] = nil
				for _, key in {"SearchAfterLoad","SearchSize","SearchSide"} do set(p,key,nil) end
			end
		end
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
			if id == previous or lobby:GetAttribute(id) or (paused and not pad.Training) then
				blocked[p] = id
			else
				claim(p,root,id,pad)
				if lobby:GetAttribute("Started") then return end
			end
			break
		end
	end
	for player, id in searching do
		local expected = continuing[player]
		if Party.id(player) ~= id or (expected and now >= expected.deadline) then cancel(player) end
	end
	for _, p in players do
		if searching[p] == "" then
			if not queue:joinGroup({p},p:GetAttribute("QueueMode") :: string,p:GetAttribute("QueueSize") :: number) then
				Village.release(p)
			end
		end
		if Party.id(p) == "" then
			set(p,"PartyHint",nil)
			set(p,"PartyTotal",nil)
			set(p,"PartyReady",nil)
		end
	end
	if not matchServer() then
		for _, group in Party.update(players,now) do updateParty(group,now) end
	end
	queue:step(now)
end

return Village
