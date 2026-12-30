--!strict
-- The public village and the match server share a place. Only an unlocked
-- village participates in rendezvous. A private match never advertises itself.
local Players = game:GetService("Players")
local Social = game:GetService("SocialService")
local Http = game:GetService("HttpService")
local Memory = game:GetService("MemoryStoreService")
local studio = game:GetService("RunService"):IsStudio()

local Party = {}
type Destination = {job: string?, reserved: boolean?, full: {[string]: number}?, lease: number?, fresh: boolean?}
export type Group = {
	members: {Player}, ready: boolean, message: string?, target: string?, reserved: boolean?,
	busy: boolean, searching: boolean, nextPoll: number, validUntil: number, roster: {number}?, timeout: number?,
}
local groups: {[string]: Group} = {}

function Party.id(player: Player): string
	return player.PartyId
end

local function sameMembers(a: {Player}, b: {Player}): boolean
	if #a ~= #b then return false end
	for _, p in a do if not table.find(b,p) then return false end end
	return true
end

-- Only a server running an unlocked village can nominate itself. A private
-- presence alone can equally be an active fight or a VIP, never nominate it.
-- A follower updating this key must not extend the chosen host's lease.
local function destination(id: string, group: Group, jobs: {[string]: boolean}, count: number): Destination?
	local rooms = Memory:GetHashMap("VillagePartyV2/"..game.PlaceId)
	local reserved = Http:GenerateGUID(false)
	local private = game.PrivateServerId ~= ""
	local here = if private then game.PrivateServerId else game.JobId
	return rooms:UpdateAsync(id, function(old: Destination?): Destination?
		if groups[id] ~= group then return nil end
		for _, p in group.members do
			if p.Parent ~= Players or not p:GetAttribute("InVillage") or Party.id(p) ~= id then return nil end
		end
		local now = workspace:GetServerTimeNow()
		local full: {[string]: number} = {}
		if old and old.full then
			for job, untilTime in old.full do
				if jobs[job] ~= nil and untilTime > now then full[job] = untilTime end
			end
		end
		local space = Players.MaxPlayers - #Players:GetPlayers() + #group.members
		full[here] = if space < count then now + 12 else nil
		local chosen = old and old.job
		if old and chosen and chosen ~= here and not full[chosen] and (old.lease or 0) > now
			and (old.fresh or jobs[chosen] ~= nil) then
			return {job=chosen,reserved=old.reserved,lease=old.lease,full=full,fresh=old.fresh}
		end
		if not full[here] then return {job=here,reserved=private,full=full,lease=now+12} end
		for job, public in jobs do if public and not full[job] then return {full=full} end end
		return {job=reserved,reserved=true,fresh=true,lease=now+45}
	end, 45)
end

local function inspect(id: string, group: Group): (boolean, string?, Destination?)
	local data = Social:GetPartyAsync(id)
	local jobs: {[string]: boolean} = {}
	local seen: {[number]: boolean} = {}
	local count, here = 0, 0
	local pending = "Собираем пати в Конохе…"
	for _, entry in data do
		if entry.PlaceId ~= game.PlaceId or not entry.JobId or entry.JobId == "" then return false,pending,nil end
		if seen[entry.UserId] then return false,pending,nil end
		seen[entry.UserId] = true
		count += 1
		if entry.JobId == game.JobId then here += 1 end
		if not entry.PrivateServerId or entry.PrivateServerId == "" then
			jobs[entry.JobId] = true
		else
			jobs[entry.PrivateServerId] = false
		end
	end
	if groups[id] ~= group or here ~= #group.members then return false,pending,nil end
	for _, p in group.members do
		if not seen[p.UserId] or p.Parent ~= Players or Party.id(p) ~= id then return false,pending,nil end
	end
	local roster: {number} = {}
	for user in seen do table.insert(roster,user) end
	group.roster = roster
	if here == count then return true,nil,nil end
	if count > Players.MaxPlayers then return false,"Пати больше вместимости деревни",nil end
	-- Never follow a player into a reserved fight or move visitors out of a VIP server.
	if game.PrivateServerOwnerId ~= 0 then return false,"Пати в другой деревне",nil end
	local route = destination(id,group,jobs,count)
	return false,pending,route
end

local function refresh(id: string, group: Group)
	group.busy = true
	group.timeout = workspace:GetServerTimeNow()+12
	local searching = group.searching
	task.spawn(function()
		local ok, ready, message, route = pcall(inspect,id,group)
		if groups[id] ~= group then return end
		group.busy = false
		if searching ~= group.searching then group.nextPoll = 0; return end
		local now = workspace:GetServerTimeNow()
		group.ready = ok and ready == true
		group.target = if ok and route then route.job else nil
		group.reserved = if ok and route then route.reserved else nil
		group.message = if ok then message else "Проверяем состав пати…"
		group.validUntil = math.min(now + 12,if ok and route and route.lease then route.lease else math.huge)
		group.nextPoll = now + (if not group.ready then 3 elseif searching then 5 else 10)
	end)
end

function Party.update(players: {Player}, now: number): {[string]: Group}
	local localGroups: {[string]: {Player}} = {}
	for _, p in players do
		local id = Party.id(p)
		if id == "" or not p:GetAttribute("InVillage") then continue end
		localGroups[id] = localGroups[id] or {}
		table.insert(localGroups[id],p)
	end
	for id in groups do if not localGroups[id] then groups[id] = nil end end
	for id, members in localGroups do
		local searching = false
		for _, p in members do
			if p:GetAttribute("QueueStatus") == "Searching" then searching = true end
		end
		local group: Group = groups[id]
		if not group or not sameMembers(group.members,members) or (group.busy and now >= (group.timeout or math.huge)) then
			group = {members=members, ready=studio, searching=searching, nextPoll=0, validUntil=math.huge, busy=false} :: Group
			groups[id] = group
		end
		if studio then continue end
		if searching ~= group.searching then
			group.searching = searching
			if searching then group.validUntil,group.nextPoll = 0,0 end
		end
		if now >= group.validUntil then
			group.ready,group.target,group.message = false,nil,"Проверяем состав пати…"
		end
		if not group.busy and now >= group.nextPoll then refresh(id,group) end
	end
	return groups
end

function Party.invalidate(id: string)
	local group = groups[id]
	if group then groups[id] = nil end
end

-- Synchronous, also used from inside MemoryStore.UpdateAsync and on delivery.
function Party.valid(id: string, members: {Player}): boolean
	if id == "" then return #members == 1 and Party.id(members[1]) == "" end
	local group = groups[id]
	if not group or not group.ready or workspace:GetServerTimeNow() >= group.validUntil
		or not sameMembers(group.members,members) then return false end
	for _, p in members do if Party.id(p) ~= id then return false end end
	for _, p in Players:GetPlayers() do
		if Party.id(p) == id and not table.find(members,p) then return false end
	end
	return true
end

function Party.clear()
	table.clear(groups)
end

return Party
