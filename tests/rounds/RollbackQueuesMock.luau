--!nocheck
-- Offline only. The two server versions have distinct module state and only
-- exchange serialized service data. Run via scripts/check-rollback-queues.mjs.
local now, clock, maps, presence, serial
local function reset()
	now, clock, maps, presence, serial = 100, {}, {}, {}, 0
end
local function copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in value do out[k] = copy(v) end
	return out
end
local function resume(thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	assert(ok, err)
end
local task = {}
function task.spawn(fn, ...) resume(coroutine.create(fn), ...) end
function task.delay(delay, fn, ...)
	local args = {...}
	local t = coroutine.create(function() fn(table.unpack(args)) end)
	clock[t] = now + delay
	return t
end
function task.defer(fn) task.delay(0, fn) end
function task.cancel(t) clock[t] = nil end
function task.wait(delay)
	clock[coroutine.running()] = now + delay
	coroutine.yield()
end
local function advance(seconds)
	local untilTime = now + seconds
	while true do
		local nextTask, at = nil, math.huge
		for t, due in clock do if due < at then nextTask, at = t, due end end
		if at > untilTime then break end
		now, clock[nextTask] = at, nil
		resume(nextTask)
	end
	now = untilTime
end
local function signal()
	local handlers = {}
	return {
		Connect = function(_, fn) table.insert(handlers, fn) end,
		fire = function(...) for _, fn in handlers do fn(...) end end,
	}
end
local function attr(obj)
	function obj:GetAttribute(k) return self[k] end
	function obj:SetAttribute(k, v) self[k] = v end
	return obj
end
local workspace = {GetServerTimeNow = function() return now end}
local Vector3 = {new=vector.create, zero=vector.zero}
local Color3 = {fromHex=tostring, fromRGB=tostring}
local CFrame = {lookAt=function(pos) return pos end}
local function warn(msg) error(msg) end
local loaders = {}
-- LOADERS

local function server(version, job, private)
	local room = {
		JobId=job, PlaceId=1234, GameId=4321, PrivateServerId=private or "", PrivateServerOwnerId=0,
		Players={MaxPlayers=30, list={}, PlayerRemoving=signal()}, PhysicsService={},
		RunService={IsStudio=function() return false end},
		HttpService={GenerateGUID=function() serial+=1; return "test-"..serial end},
		ReplicatedStorage={Shared={Config={}, Game={}}, WaitForChild=function(self,k) return self[k] end},
		SocialService={GetPartyAsync=function(_,id) return copy(assert(presence[id])) end},
		TeleportService={TeleportInitFailed=signal()}, MemoryStoreService={},
		modules={}, remotes={}, sent={}, lobby=attr({}), starts=0,
	}
	function room:GetService(name) return assert(self[name], name) end
	function room.Players:GetPlayers() return table.clone(self.list) end
	function room.MemoryStoreService:GetHashMap(name)
		maps[name] = maps[name] or {}
		local map, data = {}, maps[name]
		function map:GetAsync(key)
			local entry = data[key]
			if entry and entry.expires > now then return copy(entry.value) end
			return nil
		end
		function map:UpdateAsync(key, change, ttl)
			local value = change(self:GetAsync(key))
			if value then data[key] = {value=copy(value), expires=now+ttl} end
			if room.hold == name then
				room.hold, room.awaiting = nil, coroutine.running()
				coroutine.yield()
			end
			return copy(value)
		end
		return map
	end
	local Instance = {new=function(class)
		local o = {}
		if class == "RemoteEvent" then
			o.OnServerEvent = {Connect=function(_,fn) room.remotes[o.Name] = fn end}
		elseif class == "TeleportOptions" then
			function o:SetTeleportData(data) self.data = copy(data) end
			function o:GetTeleportData() return copy(self.data) end
		else
			assert(class == "SpawnLocation")
			setmetatable(o, {__index=function(self,key) if key=="CFrame" then return self.Position end end})
		end
		return o
	end}
	function room.TeleportService:TeleportAsync(place, group, options)
		assert(place == room.PlaceId)
		table.insert(room.sent, {group=group, options=options, data=options:GetTeleportData()})
	end
	room.modules.AccountService = {canStartRewardedMatch=function() return not room.paused end}
	loaders[version](room, Instance)
	local village = room.modules.VillageService
	local cfg = room.ReplicatedStorage.Shared.Config.VillageLobby
	village.attach(room.lobby, function(mode, group, training, users)
		room.starts += 1
		room.start = {mode=mode, group=group, training=training, users=users}
	end)
	function room:add(id, party, packet)
		local root = attr({IsA=function(_,class) return class == "BasePart" end})
		local model = attr({HumanoidRootPart=root, Humanoid={Health=100, Move=function() end}})
		function model:FindFirstChild(k) return self[k] end
		model.FindFirstChildOfClass = model.FindFirstChild
		function model:PivotTo(at) root.Position = at end
		local p = attr({UserId=id, Parent=self.Players, PartyId=party or "", Character=model, HeroSpawnReady=true, root=root})
		function p:GetJoinData()
			if not packet then return {} end
			return {SourceGameId=room.GameId, SourcePlaceId=room.PlaceId, TeleportData=copy(packet.data)}
		end
		table.insert(self.Players.list,p)
		village.enter(p)
		village.place(p,model,p.RespawnLocation)
		return p
	end
	function room:stand(p, pad)
		p.root.Position = cfg.Origin + assert(cfg.Pads[pad],pad).Offset + vector.create(0,3,0)
	end
	function room:tick()
		village.update(now)
		advance(0)
	end
	function room:fail(player, packet)
		self.TeleportService.TeleportInitFailed.fire(player, nil, nil, self.PlaceId, packet.options)
	end
	return room
end

local function view(id, ...)
	local list = {}
	for _, room in {...} do
		for _, p in room.Players.list do
			if p.PartyId == id then
				table.insert(list,{UserId=p.UserId, PlaceId=room.PlaceId, JobId=room.JobId, PrivateServerId=room.PrivateServerId})
			end
		end
	end
	presence[id] = list
end

local old, new = if loaders.quick then "base" else "legacy", if loaders.quick then "quick" else "base"
local v3, v4 = "VillageMatchV3/1234", "VillageMatchV4/1234"
local function key(version, mode, count)
	if bothV4 or version == "quick" then return v4, "All" end
	return v3, mode.."/"..count
end
local function depart(version, mode, count, party, quick)
	local hub = server(version,"source")
	for i=1,count do
		local p = hub:add(i,party)
		if quick then hub.remotes.QuickPlay(p,"Quick",quick)
		else hub:stand(p,mode..count.."_"..i) end
	end
	if party then view(party,hub) end
	hub:tick()
	assert(#hub.sent==1)
	local packet = hub.sent[1]
	local name, pool = key(version,mode,count)
	local row = maps[name][pool]
	assert(row.expires==now+60 and packet.options.ReservedServerId==row.value.batches[1].id)
	assert(#packet.data.users==count and packet.data.mode==mode)
	assert(packet.data.expires==(if version=="legacy" then nil else now+35))
	return hub, packet
end

local function cross(source, dest)
	local label = source.." -> "..dest
	local formats = 0
	for _, mode in {"Arena", "SingleLane"} do
		for count=2,(if mode=="Arena" then 8 else 10),2 do
			reset()
			local _, packet = depart(source,mode,count)
			local match = server(dest,"game",packet.options.ReservedServerId)
			for i=count,1,-1 do
				local p = match:add(i,nil,packet)
				assert(p.QueueStatus=="Gathering")
				if mode=="SingleLane" then assert(p.QueueSide==(if i%2==1 then "Blue" else "Red")) end
			end
			match:tick()
			assert(match.starts==1 and match.start.mode==mode and #match.start.group==count)
			assert(match.modules.LobbyTransport.sameRoster(match.start.users,packet.data.users))
			formats += 1
		end
		reset()
		local hub = server(source,"training")
		hub:stand(hub:add(1),mode.."Training")
		hub:tick()
		local packet = assert(hub.sent[1])
		local match = server(dest,"game",packet.options.ReservedServerId)
		match:add(1,nil,packet)
		match:tick()
		assert(match.starts==1 and match.start.training==(if mode=="Arena" then 4 else 2))
	end
	print("OK", label, formats, "exact formats + 2 training tickets, ordered roster and sides")

	-- Both directions use a real return intent. A full Blue side must leave
	-- the visitor free, even when the opposite Red pad is still vacant.
	reset()
	local _, initial = depart(source,"SingleLane",2)
	local match = server(dest,"game",initial.options.ReservedServerId)
	local left = match:add(1,nil,initial)
	match:add(2,nil,initial)
	match:tick()
	assert(match.starts==1)
	local hub = server(source,"village")
	match.modules.VillageService.exit(left, {action="Search",mode="SingleLane",size=2,side="Blue"})
	local home = match.sent[#match.sent]
	assert(home.options.ForcePublicServer and home.data.intent.sides["1"]=="Blue")
	hub:stand(hub:add(9),"SingleLane2_1")
	local guest = hub:add(1,nil,home)
	hub:tick()
	assert(hub.lobby.SingleLane2_1==9 and not hub.lobby.SingleLane2_2)
	assert(not guest.QueuePad and not guest.QueueStatus and guest.QueueMessage and not guest.root.Anchored)
	print("OK", label, "occupied Blue after return, no silent side swap")

	reset()
	local origin, packet = depart(source,"SingleLane",2,"pair")
	local fight = server(dest,"game",packet.options.ReservedServerId)
	local p, q = origin.Players.list[1], origin.Players.list[2]
	local first = fight:add(1,"pair",packet)
	fight:tick()
	assert(first.QueueStatus=="Gathering" and fight.starts==0)
	origin.Players.PlayerRemoving.fire(p)
	origin:fail(q,packet)
	assert(q.QueueStatus=="Retry")
	advance(3)
	origin.remotes.Leave(q,"Retry",q.QueueRetry)
	origin:fail(q,packet)
	if source=="legacy" then
		assert(#origin.sent==1 and not q.QueueStatus)
		print("BLOCK", label, "legacy retry only releases the second player")
	else
		local retry = assert(origin.sent[2])
		assert(#origin.sent==2 and #retry.group==1 and retry.group[1]==q and q.QueueStatus=="Departing")
		assert(retry.data.ticket~=packet.data.ticket and retry.options.ReservedServerId==packet.options.ReservedServerId)
		assert(retry.data.expires==packet.data.expires and fight.modules.LobbyTransport.sameRoster(retry.data.users,packet.data.users))
		local second = fight:add(2,"pair",retry)
		fight:tick()
		assert(fight.starts==1 and first.QueueSide=="Blue" and second.QueueSide=="Red")
		print("OK", label, "partial party retry after 3s, same reservation, stale failure ignored, one start")
	end

	reset()
	local from, sent = depart(source,"Arena",2,"pair")
	local target = server(dest,"game",sent.options.ReservedServerId)
	local early = target:add(1,"pair",sent)
	target:tick()
	advance(35)
	target:tick()
	assert(target.starts==0 and early.QueueStatus=="Departing" and #target.sent==1)
	local late = target:add(2,"pair",sent)
	target:tick()
	assert(target.starts==0)
	if dest=="legacy" then
		assert(late.QueueStatus=="Gathering")
		print("BLOCK", label, "expired ticket reopens gathering on legacy target")
	else
		assert(late.QueueStatus=="Departing")
		print("OK", label, "35s gathering closed, late party member returned")
	end
	advance(10)
	local delayed = from.Players.list[2]
	assert(delayed.QueueStatus=="Retry")
	local token = delayed.QueueRetry
	from:fail(delayed,sent)
	assert(delayed.QueueStatus=="Retry" and delayed.QueueRetry==token and #from.sent==1)
	print("OK", label, "45s transport timeout, late failure is idempotent")

	if loaders.quick then
		-- Only one member made it back and the party API also omits the second.
		-- The original roster on the return packet must prevent a solo start.
		reset()
		local _, outbound = depart(source,"Arena",2,"duo")
		local battle = server(dest,"fight",outbound.options.ReservedServerId)
		local one = battle:add(1,"duo",outbound)
		local two = battle:add(2,"duo",outbound)
		battle:tick()
		assert(battle.starts==1)
		for _, member in {one,two} do
			battle.modules.VillageService.exit(member,{action="Search",mode="Arena",size=2})
		end
		advance(0)
		local incoming = assert(battle.sent[1])
		assert(#incoming.data.intent.roster==2 and #incoming.group==2)
		local homeVillage = server(source,"return")
		local only = homeVillage:add(1,"duo",incoming)
		view("duo",homeVillage)
		homeVillage:stand(homeVillage:add(3),"Arena2_2")
		for _=1,45 do
			homeVillage:tick()
			assert(only.QueueStatus=="Searching" and #homeVillage.sent==0)
			advance(1)
		end
		homeVillage:tick()
		assert(not only.QueueStatus and not only.QueuePad and #homeVillage.sent==0)
		print("OK",label,"partial returning party not matched solo, released at 45s")
	end

	for _, mode in {"SingleLane","Arena"} do
		reset()
		local arena = server(dest,"battle","reserved")
		local village = server(source,"return")
		local directory = arena.modules.RejoinDirectory
		directory.reserve(30,7,mode,now+60)
		assert(maps["RoundReturn/v1/1234"]["30"].expires==now+60)
		local visitor = village:add(30)
		assert(visitor.RejoinMode==mode)
		advance(59)
		village.remotes.Rejoin(visitor)
		local rejoin = assert(village.sent[1])
		assert(rejoin.options.ReservedServerId=="reserved")
		local member = {UserId=30,GetJoinData=function()
			return {SourceGameId=4321, SourcePlaceId=1234, TeleportData=rejoin.data}
		end}
		advance(.99)
		assert(directory.accepts(member,7,now) and not directory.accepts(member,8,now))
		assert(not server(dest,"restarted","reserved").modules.RejoinDirectory.accepts(member,7,now))
		advance(.01)
		assert(not directory.accepts(member,7,now) and not village.modules.RejoinDirectory.lookup(visitor))
	end
	print("OK", label, "RoundReturn/v1 both modes: alive 59.99s only, 60s/wrong epoch/restarted server denied")
end
cross(old,new)
cross(new,old)

-- Do two complementary searches see each other? Verify with fresh same-version controls.
local function pairing(a, b)
	reset()
	local left, right = server(a,"left"), server(b,"right")
	left:stand(left:add(1),"SingleLane2_1")
	right:stand(right:add(2),"SingleLane2_2")
	for _=1,11 do
		left:tick()
		right:tick()
		advance(2)
	end
	if a~=b and loaders.quick and not bothV4 then
		assert(#left.sent==0 and #right.sent==0)
		assert(#maps[v3]["SingleLane/2"].value.waiting==1 and #maps[v4].All.value.waiting==1)
		print("BLOCK", a, b, "V3 SingleLane/2 and V4 All, 1+1 waiting after 11 polls over 20s")
	else
		assert(#left.sent==1 and #right.sent==1)
		assert(left.sent[1].options.ReservedServerId==right.sent[1].options.ReservedServerId)
		print("OK", a, b, "two villages, one reservation")
	end
end
pairing(old,old)
pairing(new,new)
pairing(old,new)
pairing(new,old)

-- Exercise the queue component of a cold cutover only. No running matches,
-- no new visitors and no refresh from the retired coordinator after cancel.
-- Cache expiry is not a substitute for checking active servers or saves.
if loaders.quick and not bothV4 then
	for _, order in {{"base","quick"}, {"quick","base"}} do
		reset()
		local before, after = order[1], order[2]
		local previous = server(before,"previous")
		local lone = previous:add(1)
		previous:stand(lone,"SingleLane2_1")
		previous:tick()
		previous.remotes.Leave(lone)
		assert(not lone.QueueStatus and #previous.sent==0)
		local name,pool = key(before,"SingleLane",2)
		local orphan = previous.MemoryStoreService:GetHashMap(name)
		advance(59)
		assert(#orphan:GetAsync(pool).waiting==1)
		advance(1)
		assert(not orphan:GetAsync(pool))
		local left, right = server(after,"first"), server(after,"second")
		left:stand(left:add(1),"SingleLane2_1")
		right:stand(right:add(2),"SingleLane2_2")
		for _=1,4 do left:tick(); right:tick(); advance(2) end
		assert(#left.sent==1 and #right.sent==1 and not orphan:GetAsync(pool))
		assert(left.sent[1].options.ReservedServerId==right.sent[1].options.ReservedServerId)
		print("OK queue-only isolation",before,"->",after,"stale record expired by TTL at 60s, one homogeneous reservation")
	end
end

for _, version in {old,new} do
	reset()
	local hub = server(version,"paused")
	hub.hold = key(version,"Arena",2)
	for i=1,2 do hub:stand(hub:add(i),"Arena2_"..i) end
	hub:tick()
	assert(hub.awaiting and #hub.sent==0)
	advance(15)
	hub:tick()
	assert(#hub.sent==(if version=="legacy" then 0 else 1))
	resume(hub.awaiting)
	assert(#hub.sent==1)
	print("OK", version, "late MemoryStore reply at 15s, one transfer", if version=="legacy" then "only on resume" else "before resume")
end

reset()
local a, b = server(old,"A"), server(new,"B")
local p, q = a:add(1,"duo"), b:add(2,"duo")
view("duo",a,b)
for _=1,12 do
	local l = a.modules.VillageParty.update(a.Players.list, now).duo
	local r = b.modules.VillageParty.update(b.Players.list, now).duo
	assert(not l.ready and not r.ready and l.target=="A")
	assert(r.target==(if loaders.quick then "A" else "B"))
	advance(5)
end
assert(maps["VillagePartyV2/1234"].duo)
if loaders.legacy then
	assert(maps["VillagePartyV1/1234"].duo)
	print("BLOCK legacy/base V1 vs V2 elect different public villages on 12/12 polls")
else
	assert(not maps["VillagePartyV1/1234"])
	print("OK base/quick VillagePartyV2 elect the same public village on 12/12 polls")

	-- A mixed-revision party can rendezvous while losing one member's filter.
	b.remotes.QuickPlay(q,"Quick","Any")
	b:tick()
	local hop = assert(b.sent[1])
	assert(hop.options.ServerInstanceId=="A" and hop.data.intent.choices["2"].mode=="Any")
	local arrived = a:add(2,"duo",hop)
	if bothV4 then
		assert(arrived.SearchAfterLoad=="Any" and arrived.SearchSize==0)
		print("OK V4 -> previous V4: Any/0 party intent retained")
	else
		assert(not arrived.SearchAfterLoad and not arrived.QuickFilter)
		print("BLOCK quick -> base: V2 destination valid, Any/0 party intent dropped")
	end

	-- A concrete game ticket is understood, but the return request is not symmetric.
	for _, version in {"quick","base"} do
		reset()
		local _, packet = depart("quick","Arena",2,nil,"Arena")
		assert(packet.data.filters["1"]=="Arena")
		local match = server(version,"match",packet.options.ReservedServerId)
		local first = match:add(1,nil,packet)
		match:add(2,nil,packet)
		match:tick()
		local supportsFilter = bothV4 or version=="quick"
		assert(match.starts==1 and first.PreviousFilter==(if supportsFilter then "Arena" else nil))
		match.modules.VillageService.exit(first,{action="Search",mode="Arena",size=2})
		local sent = match.sent[1]
		assert(sent.data.intent.size==(if supportsFilter then 0 else 2))
		local previous = server("base","previous"):add(1,nil,sent)
		local current = server("quick","current"):add(1,nil,sent)
		assert(current.SearchSize==sent.data.intent.size and current.SearchAfterLoad=="Arena")
		if bothV4 then
			assert(previous.SearchAfterLoad=="Arena" and previous.SearchSize==0)
			print("OK both V4 villages retained Arena/0 after match on",version)
		elseif version=="quick" then
			assert(not previous.SearchAfterLoad)
			print("BLOCK quick match -> base village: Arena/0 return ignored, quick village accepts")
		else
			assert(previous.SearchSize==2)
			print("BLOCK quick village -> base match: Arena filter lost, repeat reduced to exact Arena/2")
		end
	end
	-- Unrestricted simultaneous searches in one village, without prior seats.
	for count=1,4 do
		reset()
		local hub = server("quick","public")
		for i=1,count do hub.remotes.QuickPlay(hub:add(i),"Quick","Any") end
		hub:tick()
		local state = maps[v4].All.value
		assert(#state.waiting==count%2)
		if count==1 then
			for _=1,30 do advance(1); hub:tick() end
			assert(#hub.sent==0)
			local seeker = hub.Players.list[1]
			hub.remotes.QuickPlay(seeker,"Practice","Arena",nil,seeker.QueueSince)
			assert(#hub.sent==1 and hub.sent[1].data.training==4)
		else
			assert(#hub.sent==1 and #hub.sent[1].data.users==count-count%2)
			assert(hub.sent[1].data.mode==(if count==4 then "SingleLane" else "Arena"))
		end
	end
	print("OK quick Any: 1 waits for explicit practice, 2 Arena, 3 Arena + 1 waiting, 4 Valley 2v2")
end
print("Rehearsal complete. BLOCK = reproduced incompatibility, NOT release approval.")
