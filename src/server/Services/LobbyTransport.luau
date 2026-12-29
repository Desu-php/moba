--!strict
local Http = game:GetService("HttpService")
local Players = game:GetService("Players")
local Teleport = game:GetService("TeleportService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.GameModeConfig)
local readTicket = require(Shared.Game.LobbyTicket)
local Transport = {}

function Transport.arrival(player: Player): (string?, number?, number?, string?)
	if game.PrivateServerId == "" or game.PrivateServerOwnerId ~= 0 then return nil, nil, nil, nil end
	local join = player:GetJoinData()
	if join.SourceGameId ~= game.GameId or join.SourcePlaceId ~= game.PlaceId then return nil, nil, nil, nil end
	local mode, count, training = readTicket(join.TeleportData, player.UserId, Config.TeamCapacity * #Config.Teams)
	-- The routing ID is shared across all source servers. The per-request
	-- failure token below is unique to each local TeleportAsync call.
	return mode, count, training, if mode then game.PrivateServerId else nil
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
	if player.Parent == Players then transfer.failed(player) end
end

Players.PlayerRemoving:Connect(clear)
Teleport.TeleportInitFailed:Connect(function(player, _, _, placeId, options)
	if placeId ~= game.PlaceId or not pending[player] or not options then return end
	-- Roblox supplies a new options object for retries. A late failure must
	-- never unlock a player who has already joined a different group.
	local data: any = options:GetTeleportData()
	if typeof(data) == "table" and typeof(data.ticket) == "string" then fail(player, data.ticket) end
end)

local function send(mode: string?, group: {Player}, failed: Failure, roster: {number}?, reservation: string?, training: number?, context: any?)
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
			if context and context.match then
				options.ReservedServerId = context.server
				options:SetTeleportData({ticket=ticket, match=context.match, epoch=context.epoch, nonce=context.nonce})
			elseif mode then
				-- Keep the private routing ID out of client-visible teleport data.
				options.ReservedServerId = reservation or Http:GenerateGUID(false)
				local data: {[string]: any} = {ticket = ticket, mode = mode, users = roster or users, training = training}
				options:SetTeleportData(data)
			else
				-- ForcePublicServer is newer than the project's offline type definitions.
				(options :: any).ForcePublicServer = true
				options:SetTeleportData({ticket = ticket, intent = context})
			end
			Teleport:TeleportAsync(game.PlaceId, players, options)
		end)
		if not ok then
			warn("[Lobby] Teleport failed: " .. tostring(message))
			for _, player in players do fail(player, ticket) end
		end
	end)
end

function Transport.depart(mode: string, group: {Player}, failed: Failure, users: {number}?, reservationId: string?, trainingSize: number?)
	send(mode, group, failed, users, reservationId, trainingSize)
end

function Transport.rejoin(player: Player, route: any, failed: Failure)
	send(nil,{player},failed,nil,nil,nil,route)
end

function Transport.returnToVillage(group: {Player}, failed: Failure, intent: any?)
	send(nil, group, failed, nil, nil, nil, intent)
end

return Transport
