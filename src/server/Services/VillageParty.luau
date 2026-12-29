--!strict
-- The public village and the match server share a place. Only an unlocked
-- village participates in rendezvous. A private match never advertises itself.
local Players = game:GetService("Players")
local Social = game:GetService("SocialService")
local Http = game:GetService("HttpService")
local Memory = game:GetService("MemoryStoreService")
local studio = game:GetService("RunService"):IsStudio()

local Party = {}
type Destination = {job: string?, reserved: boolean?, full: {[string]: number}?}
export type Group = {
	members: {Player}, ready: boolean, message: string?, target: string?, reserved: boolean?,
	busy: boolean, searching: boolean, nextPoll: number, validUntil: number,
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

-- Elect an actual participating public server with space, regardless of which
-- subset joined first. If every room reported full, allocate ONE fresh village.
-- TTL covers staggered transfers without a permanent party -> instance binding.
local function destination(id: string, group: Group, jobs: {[string]: boolean}, count: number): Destination?
	local rooms = Memory:GetHashMap("VillagePartyV1/"..game.PlaceId)
	local reserved = Http:GenerateGUID(false)
	return rooms:UpdateAsync(id, function(old: Destination?): Destination?
		if groups[id] ~= group then return nil end
		local now = workspace:GetServerTimeNow()
		if game.PrivateServerId ~= "" then return {job=game.PrivateServerId,reserved=true} end
		if old and old.reserved then return old end
		local full: {[string]: number} = {}
		if old and old.full then
			for job, untilTime in old.full do
				if jobs[job] and untilTime > now then full[job] = untilTime end
			end
		end
		local space = Players.MaxPlayers - #Players:GetPlayers() + #group.members
		full[game.JobId] = if space < count then now + 12 else nil
		local chosen = old and old.job
		if chosen and jobs[chosen] and not full[chosen] then return {job=chosen, full=full} end
		if not full[game.JobId] then return {job=game.JobId, full=full} end
		for job in jobs do if not full[job] then return {full=full} end end
		return {job=reserved,reserved=true}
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
		if not entry.PrivateServerId or entry.PrivateServerId == "" then jobs[entry.JobId] = true end
	end
	if groups[id] ~= group or here ~= #group.members then return false,pending,nil end
	for _, p in group.members do
		if not seen[p.UserId] or p.Parent ~= Players or Party.id(p) ~= id then return false,pending,nil end
	end
	if here == count then return true,nil,nil end
	if count > Players.MaxPlayers then return false,"Пати больше вместимости деревни",nil end
	-- Never follow a player into a reserved fight or move visitors out of a VIP server.
	if game.PrivateServerOwnerId ~= 0 then return false,"Пати в другой деревне",nil end
	if game.PrivateServerId == "" and not next(jobs) then return false,pending,nil end
	local route = destination(id,group,jobs,count)
	return false,pending,route
end

local function refresh(id: string, group: Group)
	group.busy = true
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
		group.validUntil = now + 12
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
		if not group or not sameMembers(group.members,members) then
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
