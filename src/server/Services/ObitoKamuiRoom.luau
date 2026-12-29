--!strict
local Map = require(game.ReplicatedStorage.Shared.Config.MapConfig)
local Landing = require(game.ReplicatedStorage.Shared.Combat.ObitoKamuiLanding)
local Room = {}
local slots: {[number]: Model} = {}

local function block(parent: Model, name: string, size: Vector3, position: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = position
	part.Anchored = true
	part.Color = color
	part.Material = Enum.Material.Slate
	part.Parent = parent
	return part
end

local function build(round: number): (Model, CFrame)
	local slot = 1
	while slots[slot] do slot += 1 end
	local center = Map.Origin + Vector3.new(2000 + slot * 240, 350, 0)
	local room = Instance.new("Model")
	room.Name = "Kamui_" .. round
	room.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local stone = Color3.fromRGB(54, 57, 64)
	local darkness = Color3.fromRGB(22, 23, 30)
	block(room, "Floor", Vector3.new(100, 8, 100), center - Vector3.yAxis * 4, stone)
	for _, side in {-1, 1} do
		block(room, "Wall", Vector3.new(102, 62, 2), center + Vector3.new(0, 29, side * 50), darkness)
		block(room, "Wall", Vector3.new(2, 62, 102), center + Vector3.new(side * 50, 29, 0), darkness)
		for i = -2, 2 do
			local height = 6 + ((i + 2) * 7 + side * 2) % 20
			block(room, "Pillar", Vector3.new(11, height, 11), center + Vector3.new(i * 17, height / 2, side * 31), stone)
		end
	end
	block(room, "Ceiling", Vector3.new(102, 2, 102), center + Vector3.yAxis * 60, darkness)
	local floor = block(room, "Arrival", Vector3.new(16, 2, 16), center + Vector3.yAxis, Color3.fromRGB(81, 81, 88))
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(201, 203, 231)
	light.Brightness = 2
	light.Range = 54
	light.Parent = floor
	slots[slot] = room
	room.Destroying:Once(function() slots[slot] = nil end)
	room.Parent = workspace
	return room, CFrame.new(center + Vector3.yAxis * 5)
end

type Realm = {room: Model, spawn: CFrame, places: {[number]: boolean}}
local realms: {[number]: Realm} = {}
local guestExits: {[Model]: ()->()} = {}

function Room.guestExit(guest: Model): (()->())?
	return guestExits[guest]
end

function Room.id(character: Model): number
	local round = character:GetAttribute("RoundId")
	assert(typeof(round)=="number", "Kamui requires an active round")
	return round
end

-- Both eyes open into the same room for this round. Each arrival reserves a spot.
function Room.acquire(character: Model): (CFrame, ()->())
	local round = Room.id(character)
	local realm = realms[round]
	if not realm then
		local room, spawn = build(round)
		realm = {room=room, spawn=spawn, places={}}
		realms[round] = realm
	end
	local leased = realm
	local place = 0
	while leased.places[place] do place += 1 end
	leased.places[place] = true
	local column = (place+5)%11-5
	local row = (math.floor(place/11)+3)%7-3
	local spawn = leased.spawn * CFrame.new(column*6,0,row*6)
	local released = false
	return spawn, function()
		if released then return end
		released = true
		leased.places[place] = nil
		if not next(leased.places) then
			realms[round] = nil
			leased.room:Destroy()
		end
	end
end

-- Guests can move and fight until their own technique timer expires.
function Room.sendGuest(owner: Model, guest: Model, duration: number, onLeave: ()->()): (()->())?
	if owner:GetAttribute("ObitoRealm") or guest:GetAttribute("ObitoRealm") or guest:GetAttribute("ObitoPhase")
		or guest:GetAttribute("RoundId")~=owner:GetAttribute("RoundId") then return nil end
	local from = guest:GetPivot()
	local ownerLife = owner:GetAttribute("LifeId")
	local life, round = guest:GetAttribute("LifeId"), guest:GetAttribute("RoundId")
	local spawn, release = Room.acquire(owner)
	local humanoid = assert(guest:FindFirstChildOfClass("Humanoid"))
	local finished = false
	local connections: {RBXScriptConnection} = {}
	local function leave()
		if finished then return end
		finished = true
		guestExits[guest] = nil
		for _, conn in connections do conn:Disconnect() end
		if guest.Parent then
			guest:SetAttribute("ObitoRealm", nil)
			if owner == guest then guest:SetAttribute("ArenaSelfKamui", nil) end
			if humanoid.Health > 0 and guest:GetAttribute("LifeId")==life and guest:GetAttribute("RoundId")==round then
				local ally = guest~=owner and owner.Parent and guest:GetAttribute("TeamId")==owner:GetAttribute("TeamId")
				local ownerHp = owner:FindFirstChildOfClass("Humanoid")
				local goal = if ally and ownerHp and ownerHp.Health>0 and owner:GetAttribute("LifeId")==ownerLife and owner:GetAttribute("RoundId")==round and not owner:GetAttribute("ObitoRealm")
					then owner:GetPivot()*CFrame.new(0,0,-150/16) else from
				local safe = Room.landing(guest,goal.Position,nil)
				guest:PivotTo(if safe then CFrame.new(safe)*goal.Rotation else from)
			end
		end
		release()
		onLeave()
	end
	guestExits[guest] = leave
	-- Kakashi can use this same transfer for himself or for a victim.
	if owner == guest and guest:GetAttribute("Arena") then guest:SetAttribute("ArenaSelfKamui", true) end
	guest:SetAttribute("ObitoRealm",Room.id(owner))
	guest:PivotTo(spawn)
	table.insert(connections, humanoid.Died:Connect(leave))
	table.insert(connections, guest.Destroying:Connect(leave))
	task.delay(duration,leave)
	return leave
end

Room.landing = Landing.findFree
return Room
