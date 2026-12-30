--!strict
-- Only routing information crosses servers. The destination owns the seat,
-- the combat snapshot and the deadline. Never trust a client-supplied profile.
local Http = game:GetService("HttpService")
local Memory = game:GetService("MemoryStoreService")
local Run = game:GetService("RunService")
local Players = game:GetService("Players")
local Config = require(game.ReplicatedStorage.Shared.Config.RoundConfig)
local Directory = {window=Config.ReconnectSeconds}
local studio = Run:IsStudio()
local routes = if studio then nil else Memory:GetHashMap("RoundReturn/v1/"..game.PlaceId)
local match = Http:GenerateGUID(false)
type Ticket = {
	user: number, match: string, epoch: number, nonce: string, mode: string,
	server: string, expires: number,
}
local seats: {[number]: Ticket} = {}

function Directory.id(): string return match end

local function update(ticket: Ticket, remove: boolean)
	local map = routes
	if not map or ticket.server == "" then return end
	task.spawn(function()
		local delay = 1
		for retry = 1, 11 do
			local left = ticket.expires - workspace:GetServerTimeNow()
			if left <= 0 or (not remove and seats[ticket.user] ~= ticket) then return end
			local ok = pcall(function()
				map:UpdateAsync(tostring(ticket.user), function(old: any): any
					if remove then
						if not old or old.nonce ~= ticket.nonce then return nil end
						return {expires=0}
					end
					if seats[ticket.user] ~= ticket or ticket.expires <= workspace:GetServerTimeNow()
						or (old and old.expires >= ticket.expires) then return nil end
					return ticket
				end, if remove then 1 else math.clamp(math.ceil(left),1,Config.ReconnectSeconds))
			end)
			if ok then return end
			if retry == 1 then warn("[Rounds] Rejoin directory temporarily unavailable") end
			if left <= 1 then return end
			task.wait(math.min(delay,left-1))
			delay = math.min(8,delay*2)
		end
	end)
end

function Directory.reserve(user: number, epoch: number, mode: string, expires: number)
	local ticket = {user=user, match=match, epoch=epoch, mode=mode,
		nonce=Http:GenerateGUID(false), server=game.PrivateServerId, expires=expires}
	seats[user] = ticket
	update(ticket,false)
end

function Directory.release(user: number)
	local ticket = seats[user]
	if not ticket then return end
	seats[user] = nil
	update(ticket,true)
end

function Directory.clear()
	for user in seats do Directory.release(user) end
end

function Directory.reset()
	Directory.clear()
	match = Http:GenerateGUID(false)
end

function Directory.accepts(player: Player, epoch: number, now: number): boolean
	local seat = seats[player.UserId]
	if not seat or seat.match ~= match or seat.epoch ~= epoch or seat.expires <= now then return false end
	if studio then return true end
	local join = player:GetJoinData()
	local data: any = join.TeleportData
	-- A direct reconnection to this running Valley has no village transfer.
	-- Only the local seat for this exact account, match and round can admit it.
	if seat.mode == "SingleLane" and data == nil and join.SourceGameId == nil and join.SourcePlaceId == nil then
		return true
	end
	return join.SourceGameId == game.GameId and join.SourcePlaceId == game.PlaceId
		and typeof(data) == "table" and data.match == match and data.epoch == epoch and data.nonce == seat.nonce
end

export type LookupStatus = "Found" | "Missing" | "Expired" | "Unavailable"
function Directory.lookup(player: Player): (Ticket?, LookupStatus)
	local map = routes
	if not map or player.Parent ~= Players then return nil,"Missing" end
	local ok, value = pcall(function() return map:GetAsync(tostring(player.UserId)) end)
	if not ok then return nil,"Unavailable" end
	if typeof(value) ~= "table" or typeof(value.expires) ~= "number" then return nil,"Missing" end
	if value.expires <= workspace:GetServerTimeNow() then return nil,"Expired" end
	if value.user ~= player.UserId or typeof(value.server) ~= "string" or value.server == ""
		or typeof(value.match) ~= "string" or typeof(value.epoch) ~= "number" or typeof(value.nonce) ~= "string"
		or (value.mode ~= "Arena" and value.mode ~= "SingleLane") then return nil,"Missing" end
	return value,"Found"
end

return Directory
