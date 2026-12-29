--!strict
-- Only routing information crosses servers. The destination owns the seat,
-- the combat snapshot and the deadline. Never trust a client-supplied profile.
local Http = game:GetService("HttpService")
local Memory = game:GetService("MemoryStoreService")
local Run = game:GetService("RunService")
local Players = game:GetService("Players")
local Config = require(game.ReplicatedStorage.Shared.Config.RoundConfig)
local Directory = {}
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
		for retry = 1, 3 do
			local ok = pcall(function()
				map:UpdateAsync(tostring(ticket.user), function(old: any): any
					if remove then
						if not old or old.nonce ~= ticket.nonce then return nil end
						return {expires=0}
					end
					if seats[ticket.user] ~= ticket or (old and old.expires >= ticket.expires) then return nil end
					return ticket
				end, if remove then 1 else Config.ReconnectSeconds)
			end)
			if ok then return end
			task.wait(retry)
		end
		warn("[Rounds] Rejoin directory temporarily unavailable")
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

function Directory.lookup(player: Player): Ticket?
	local map = routes
	if not map or player.Parent ~= Players then return nil end
	local ok, value = pcall(function() return map:GetAsync(tostring(player.UserId)) end)
	if ok and value and value.user == player.UserId and value.expires > workspace:GetServerTimeNow() then return value end
	return nil
end

return Directory
