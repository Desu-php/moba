--!strict
local Http = game:GetService("HttpService")
local Players = game:GetService("Players")
local Teleport = game:GetService("TeleportService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.GameModeConfig)
local readTicket = require(Shared.Game.LobbyTicket)
local Transport = {
	observe = function(_p:Player, _key:string, _value:any?) end,
	pack = nil :: (({Player},any)->any)?,
}

function Transport.arrival(player: Player): (string?, number?, number?, string?, {number}?)
	if game.PrivateServerId == "" or game.PrivateServerOwnerId ~= 0 then return nil, nil, nil, nil, nil end
	local join = player:GetJoinData()
	if join.SourceGameId ~= game.GameId or join.SourcePlaceId ~= game.PlaceId then return nil, nil, nil, nil, nil end
	local data: any = join.TeleportData
	if typeof(data) == "table" and typeof(data.expires) == "number" and data.expires <= workspace:GetServerTimeNow() then
		return nil, nil, nil, nil, nil
	end
	local mode, count, training, users = readTicket(join.TeleportData, player.UserId, Config.TeamCapacity * #Config.Teams)
	-- The routing ID is shared across all source servers. The per-request
	-- failure token below is unique to each local TeleportAsync call.
	return mode, count, training, if mode then game.PrivateServerId else nil, users
end

function Transport.sameRoster(first: {number}, second: {number}): boolean
	if #first ~= #second then return false end
	for i, user in first do
		if second[i] ~= user then return false end
	end
	return true
end

type Failure = (Player) -> ()
type Transfer = {ticket: string, failed: Failure, timeout: thread}
local pending: {[Player]: Transfer} = {}

local function clear(player: Player)
	local transfer = pending[player]
	if not transfer then return end
	pending[player] = nil
	if transfer.timeout ~= coroutine.running() then task.cancel(transfer.timeout) end
end

local function fail(player: Player, ticket: string)
	local transfer = pending[player]
	if not transfer or transfer.ticket ~= ticket then return end
	clear(player)
	if player.Parent == Players then
		Transport.observe(player,"TransferFailed",nil)
		transfer.failed(player)
	end
end

Players.PlayerRemoving:Connect(clear)
Teleport.TeleportInitFailed:Connect(function(player, _, _, placeId, options)
	if placeId ~= game.PlaceId or not pending[player] or not options then return end
	-- Roblox supplies a new options object for retries. A late failure must
	-- never unlock a player who has already joined a different group.
	local data: any = options:GetTeleportData()
	if typeof(data) == "table" and typeof(data.ticket) == "string" then fail(player, data.ticket) end
end)

local function send(group: {Player}, failed: Failure, configure: (TeleportOptions, string, {number}) -> ())
	if #group == 0 then return end
	local ticket = Http:GenerateGUID(false)
	local players = table.clone(group)
	local users: {number} = {}
	for i, player in players do
		users[i] = player.UserId
		clear(player)
		pending[player] = {ticket = ticket, failed = failed, timeout = task.delay(45, fail, player, ticket)}
	end
	task.spawn(function()
		local ok, message = pcall(function()
			local options = Instance.new("TeleportOptions")
			configure(options, ticket, users)
			local pack=Transport.pack
			if pack then
				-- A metrics failure or oversized payload must not abort the transfer.
				pcall(function()
					local data:any=options:GetTeleportData()
					data.traces=pack(players,data)
					if #Http:JSONEncode(data)<=3500 then options:SetTeleportData(data) end
				end)
			end
			Teleport:TeleportAsync(game.PlaceId, players, options)
		end)
		if not ok then
			warn("[Lobby] Teleport failed: " .. tostring(message))
			for _, player in players do fail(player, ticket) end
		end
	end)
end

function Transport.depart(mode: string, group: {Player}, failed: Failure, users: {number}?, reservationId: string?, trainingSize: number?, expires: number?)
	send(group, failed, function(options, ticket, localUsers)
		-- Keep the private routing ID out of client-visible teleport data.
		options.ReservedServerId = reservationId or Http:GenerateGUID(false)
		local filters: {[string]: string} = {}
		for _,p in group do
			local value = p:GetAttribute("PreviousFilter")
			if typeof(value)=="string" and (value=="Any" or value==mode) then filters[tostring(p.UserId)]=value end
		end
		options:SetTeleportData({ticket = ticket, mode = mode, users = users or localUsers,
			training = trainingSize, expires = expires, filters = if next(filters) then filters else nil})
	end)
end

function Transport.rejoin(player: Player, route: any, failed: Failure)
	send({player}, failed, function(options, ticket)
		options.ReservedServerId = route.server
		options:SetTeleportData({ticket = ticket, match = route.match, epoch = route.epoch, nonce = route.nonce})
	end)
end

function Transport.returnToVillage(group: {Player}, failed: Failure, intent: any?)
	send(group, failed, function(options, ticket)
		-- ForcePublicServer is newer than the project's offline type definitions.
		(options :: any).ForcePublicServer = true
		options:SetTeleportData({ticket = ticket, intent = intent})
	end)
end

function Transport.toVillageInstance(group: {Player}, jobId: string, failed: Failure, reserved: boolean?, intent: any?)
	send(group, failed, function(options, ticket)
		if reserved then
			options.ReservedServerId = jobId
		else
			options.ServerInstanceId = jobId
		end
		options:SetTeleportData({ticket = ticket, partyVillage = true, intent = intent})
	end)
end

return Transport
