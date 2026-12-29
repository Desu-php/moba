--!strict
local I18n = require(script.Parent.Parent.Localization)
local Identity = require(game:GetService("ReplicatedStorage").Shared.Game.CloneIdentity)
local Arena=require(game:GetService("ReplicatedStorage").Shared.Game.ArenaRules)
local ArenaHUD=require(script.Parent.ArenaHUD)
local Visibility=require(script.Parent.KamuiVisibility)
local Appearance=require(script.Parent.HeroAppearanceTransition)
local Heroes=require(game:GetService("ReplicatedStorage").Shared.Config.HeroConfig).Heroes
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Touch = require(script.Parent.TouchLayout)
local RunService = game:GetService("RunService")
local Collection = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CameraRules = require(ReplicatedStorage.Shared.Combat.CombatCameraRules)
local profiles = require(ReplicatedStorage.Shared.Config.JungleConfig).Profiles
local towerReduction = math.round((1 - require(ReplicatedStorage.Shared.Config.TowerConfig).UnsupportedDamage) * 100)
local waveShield = "−" .. towerReduction .. "%  "
local Controller = {}
local started = false

type Bar = {track: Frame, fill: Frame}
type Plate = {
	gui: BillboardGui, badge: TextLabel?, header: TextLabel, health: Bar, mana: Bar, kurama: Bar?,
	level: TextLabel?, leader: boolean, owned: boolean, friendly: boolean, compact: boolean,
	hp: Humanoid, display: Enum.HumanoidDisplayDistanceType,
}

local function bar(parent: BillboardGui, name: string, color: Color3, y: number, height: number): Bar
	local track = Instance.new("Frame")
	track.Name = name
	track.Size = UDim2.new(1, 0, 0, height)
	track.Position = UDim2.fromOffset(0, y)
	track.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
	track.BorderSizePixel = 0
	track.Parent = parent
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = track
	return {track = track, fill = fill}
end

local function heroBars(gui: BillboardGui, health: Bar, mana: Bar, owned: boolean, friendly: boolean, compact: boolean): TextLabel
	local accent = if owned then Color3.fromRGB(93, 231, 109)
		elseif friendly then Color3.fromRGB(53, 207, 218) else Color3.fromRGB(245, 78, 71)
	local dark = Color3.fromRGB(13, 20, 30)
	local badge = if compact then 12 else 18
	gui.Size = if compact then UDim2.fromOffset(if owned then 74 else 66, 14)
		else UDim2.fromOffset(if owned then 118 else 103, 20)
	gui.AlwaysOnTop = owned
	local level = Instance.new("TextLabel")
	level.Name = "Level"
	level.Size = UDim2.fromOffset(badge, badge)
	level.Position = UDim2.fromOffset(1, 1)
	level.BackgroundColor3 = dark
	level.BorderSizePixel = 0
	level.Font = Enum.Font.GothamBold
	level.TextSize = if compact then 10 else 12
	level.TextColor3 = Color3.new(1, 1, 1)
	level.Parent = gui
	local rim = Instance.new("UIStroke")
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Color = accent
	rim.Parent = level
	for _, row in {health, mana} do
		local isHP = row == health
		local y = if compact then (if isHP then 2 else 10) else (if isHP then 3 else 14)
		local h = if compact then (if isHP then (if friendly or owned then 6 else 10) else 2) else (if isHP then 9 else 3)
		row.track.Position = UDim2.fromOffset(badge+3, y)
		row.track.Size = UDim2.new(1, -badge-4, 0, h)
		row.fill.BackgroundColor3 = if isHP then accent else Color3.fromRGB(67, 152, 255)
		local stroke = Instance.new("UIStroke")
		stroke.Color = dark
		stroke.Parent = row.track
	end
	local segments = if compact then 4 else 10
	for i = 1, segments-1 do
		local tick = Instance.new("Frame")
		tick.Name = "Divider"
		tick.Size = UDim2.new(0, 1, 1, 0)
		tick.Position = UDim2.fromScale(i / segments, 0)
		tick.BackgroundColor3 = dark
		tick.BackgroundTransparency = if i == segments/2 then .12 else .47
		tick.BorderSizePixel = 0
		tick.ZIndex = 2
		tick.Parent = health.track
	end
	return level
end

local function make(hp: Humanoid, root: BasePart, kind: string, leader: boolean, friendly: boolean, owned: boolean, compact: boolean): Plate
	local gui = Instance.new("BillboardGui")
	gui.Name = if owned then "SelfVitals" elseif friendly then "AllyVitals" else "EnemyVitals"
	gui.Adornee = root
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	local header = Instance.new("TextLabel")
	header.Name = "UnitName"
	header.Size = UDim2.new(1, 0, 0, 16)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBold
	header.TextSize = 13
	header.TextColor3 = Color3.fromRGB(255, 224, 208)
	header.TextStrokeTransparency = .15
	header.TextTruncate = Enum.TextTruncate.AtEnd
	header.Visible = not compact and not friendly and (kind ~= "Minion" or leader)
	header.Parent = gui
	local top = if header.Visible then 16 else 0
	local h = if compact then (if leader then 5 else 3) elseif kind == "Minion" and not leader then 5 else 8
	local health = bar(gui, "HP", Color3.fromRGB(176, 54, 57), top, h)
	local mana = bar(gui, "MP", Color3.fromRGB(43, 109, 172), top + h + 1, 5)
	mana.track.Visible = false
	local level = if kind == "Hero" and (compact or friendly) then heroBars(gui, health, mana, owned, friendly, compact) else nil
	if compact and level and hp.Parent and hp.Parent:GetAttribute("TrainingBotId") then
		-- Reserve space in the same collision row, clear of the arena badge.
		local width = gui.Size.X.Offset
		gui.Size = UDim2.fromOffset(width+33,gui.Size.Y.Offset)
		health.track.Size = UDim2.fromOffset(width-16,health.track.Size.Y.Offset)
		header.Position,header.Size = UDim2.fromOffset(width+1,1),UDim2.fromOffset(31,12)
		header.Visible,header.TextScaled,header.TextTruncate = true,true,Enum.TextTruncate.None
		header.BackgroundColor3,header.BackgroundTransparency = Color3.fromRGB(13,20,30),.12
		I18n.set(header,"Бот")
	end
	local kurama: Bar? = nil
	if owned and compact then
		-- The self plate is the only persistent resource display on touch.
		-- Keep the extra gauge inside the same 14px footprint.
		kurama = bar(gui, "KuramaChakra", Color3.fromRGB(255,159,52), 12, 2)
		kurama.track.Size = mana.track.Size
		kurama.track.Position = UDim2.fromOffset(15,12)
		kurama.track.Visible = false
	end
	if compact and not level then
		gui.Size = UDim2.fromOffset(if leader then 50 elseif kind == "Summon" then 36 else 28, h)
		gui.SizeOffset = Vector2.new(0,.8)
		health.fill.BackgroundColor3 = Color3.fromRGB(242, 77, 66)
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(31,17,22)
		stroke.Parent = health.track
	end
	local display = hp.DisplayDistanceType
	hp.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	gui.Archivable = false
	gui.Parent = root
	return {gui = gui, header = header, health = health, mana = mana, kurama = kurama, hp = hp, display = display,
		level = level, leader = leader, owned = owned, friendly = friendly, compact = compact}
end

local function remove(plate: Plate)
	if plate.hp.Parent then plate.hp.DisplayDistanceType = plate.display end
	plate.gui:Destroy()
end

local function arenaBadge(plate: Plate, id: number, source: Model, hunted: boolean, now: number)
	local shielded = ((source:GetAttribute("ArenaShield") or 0) :: number) > now
	local caption = Arena.badge(ArenaHUD.streak(id), hunted, shielded)
	local label = plate.badge
	if caption == "" then
		if label then label.Visible = false end
		return
	end
	if not label then
		label = Instance.new("TextLabel")
		label.Name = "ArenaBadge"
		label.AnchorPoint = Vector2.new(.5, 1)
		label.Position = UDim2.fromScale(.5, 0)
		label.Size = if plate.compact then UDim2.fromOffset(116, 12) else UDim2.fromOffset(168, 16)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextStrokeTransparency = .18
		plate.gui.ClipsDescendants = false
		label.Parent = plate.gui
		plate.badge = label
	end
	if not label then return end
	I18n.set(label, caption)
	label.TextColor3 = if shielded then Color3.fromRGB(113,231,255) elseif hunted then Color3.fromRGB(255,125,95) else Color3.fromRGB(255,211,117)
	label.Visible = true
end

local function updateBar(row: Bar, current: number, maximum: number)
	local fraction = math.clamp(current / math.max(1, maximum), 0, 1)
	row.fill.Size = UDim2.fromScale(fraction, 1)
end

-- BillboardGui.MaxDistance measures from the camera lens. Keep the same
-- battlefield radius for health bars and signs as the player changes zoom.
local function structureLabel(board: BillboardGui, compact: boolean)
	local large = board:FindFirstChild("TextLabel")
	if not large or not large:IsA("TextLabel") then return end
	local tower = board.Name == "TowerHealth"
	local small = board:FindFirstChild("TouchHealth") :: TextLabel?
	if not compact then
		if small then
			small.Visible = false
			large.Visible = true
			board.Size = if tower then UDim2.fromOffset(230,88) else UDim2.fromOffset(200,68)
		end
		return
	end
	local model = board:FindFirstAncestorOfClass("Model")
	if not model then return end
	if not small then
		small = large:Clone() :: TextLabel
		small.Name = "TouchHealth"
		small.Size = UDim2.new(1,0,1,-6)
		small.TextSize = 11
		small.TextStrokeTransparency = .1
		small.Parent = board
	end
	if not small then return end
	large.Visible = false
	small.Visible = true
	board.Size = UDim2.fromOffset(92,20)
	local shield = model:GetAttribute("ProtectedByPreviousTower") or model:GetAttribute("ProtectedByTowers")
	local hp = (model:GetAttribute("CurrentHealth") or 0) :: number
	local prefix = if shield then "ЩИТ  " elseif tower and model:GetAttribute("WaveShield") then waveShield else ""
	I18n.set(small, prefix .. math.ceil(hp))
end

local function updateLabels(origin: Vector3?, compact: boolean)
	for _, board in Collection:GetTagged("BattlefieldLabel") do
		if not board:IsA("BillboardGui") then continue end
		local part = board.Adornee or board.Parent
		local range = board:GetAttribute("DisplayRange")
		local visible = origin ~= nil and part ~= nil and part:IsA("BasePart")
			and typeof(range) == "number" and range > 0 and (origin - part.Position).Magnitude <= range
		if visible then
			if board.Name == "Wayfinding" then
				-- Road signs are decoration. They should never cover a duel on a phone.
				visible = not compact
			elseif board.Name == "TowerHealth" or board.Name == "BaseHealth" then
				local model = board:FindFirstAncestorOfClass("Model")
				if model and ((compact and model:GetAttribute("IsDestroyed"))
					or (model:GetAttribute("TeamId")~=Players.LocalPlayer:GetAttribute("TeamId")
						and not Visibility.visibleAt(model:GetPivot().Position))) then
					visible = false
				else
					structureLabel(board, compact)
				end
			end
		end
		if board.Enabled ~= visible then board.Enabled = visible end
	end
end

function Controller.Start()
	if started then return end
	started = true
	local viewer = Players.LocalPlayer
	local plates: {[Model]: Plate} = {}
	-- A hidden unit must not regain its native nameplate when its custom one is removed.
	local suppressed: {[Humanoid]: Enum.HumanoidDisplayDistanceType} = {}
	local function suppress(m: Model, hp: Humanoid?)
		local plate=plates[m]
		if plate then remove(plate);plates[m]=nil end
		if hp and not suppressed[hp] and hp.DisplayDistanceType~=Enum.HumanoidDisplayDistanceType.None then
			suppressed[hp]=hp.DisplayDistanceType
			hp.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
		end
	end
	local tracked: {[Player]:Model}={}
	local function release(player:Player)
		local old=tracked[player]
		if old then Appearance.conceal(old,0);tracked[player]=nil end
	end
	Players.PlayerRemoving:Connect(release)
	local function hidden(model: Model): boolean
		return Visibility.presentation(model)==1
	end
	RunService.PreRender:Connect(function()
		for _,player in Players:GetPlayers() do
			local m=player.Character
			if tracked[player] and tracked[player]~=m then release(player) end
			if not m then continue end
			local alpha=Visibility.presentation(m)
			if alpha>0 then
				Appearance.conceal(m,alpha)
				tracked[player]=m
			elseif tracked[player] then release(player) end
			if alpha==1 then suppress(m,m:FindFirstChildOfClass("Humanoid")) end
		end
	end)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < .15 then return end
		elapsed = 0
		-- Recheck suppressed labels at the same cadence as visible plates.
		for hp,display in suppressed do
			local m=hp.Parent
			if not m or not m:IsA("Model") or not m:IsDescendantOf(workspace) or not hidden(m) then
				if m then hp.DisplayDistanceType=display end
				suppressed[hp]=nil
			end
		end
		local seen: {[Model]: boolean} = {}
		-- Focus follows the battlefield cursor only during Kamui travel.
		local camera = workspace.CurrentCamera
		local origin = if camera then camera.Focus.Position else nil
		local view = CameraRules.view(camera)
		local match = ReplicatedStorage:FindFirstChild("SurvivalState")
		local team = viewer:GetAttribute("TeamId")
		local round = if match then match:GetAttribute("RoundId") else nil
		local compact = Input.PreferredInput == Enum.PreferredInput.Touch
		local rows: {Touch.Row} = {}
		local hunted = match and match:GetAttribute("Hunted")
		local now = workspace:GetServerTimeNow()
		updateLabels(if match and match:GetAttribute("Phase") == "InProgress" then origin else nil, compact)
		local function visit(model: Instance, kind: string, player: Player?)
			if not origin or not model:IsA("Model") or model:GetAttribute("EntityKind") ~= kind then return end
			local other = model:GetAttribute("TeamId")
			local friendly = other == team
			local owned = player == viewer
			-- Resolve the owner on every plate refresh, including clones created before a title change.
			local source = model
			local ownerId = if friendly then nil else Identity.cloneOwnerId(model)
			if ownerId then
				player = Players:GetPlayerByUserId(ownerId)
				local character = player and player.Character
				if not character or character:GetAttribute("TeamId") ~= other or character:GetAttribute("RoundId") ~= round then return end
				source = character
				kind = "Hero"
			end
			local guardName = model:GetAttribute("GuardName")
			local allyWave = friendly and kind=="Minion" and model:GetAttribute("MinionVisual")~=nil
			if not other or (friendly and not player and not guardName and not allyWave) or model:GetAttribute("RoundId") ~= round then return end
			local root = model:FindFirstChild("HumanoidRootPart")
			if not root or not root:IsA("BasePart") then return end
			local range = if kind == "Hero" then 125 elseif kind == "Summon" then 90 else 55
			if (origin - root.Position).Magnitude > range then return end
			-- Keep the same gameplay ranges and allow for raised labels,
			-- large forms and a small margin at the screen edge.
			if not owned and not CameraRules.intersects(view, root.Position, if player then 30 else 16) then return end
			local hp = model:FindFirstChildOfClass("Humanoid")
			if not hp or hp.Health <= 0 or suppressed[hp] then return end
			-- The hidden physical rig no longer draws a native label on damage.
			if allyWave and hp.Health>=hp.MaxHealth then return end
			if hidden(model) then suppress(model,hp);return end
			seen[model] = true
			local profile = profiles[model:GetAttribute("ForestKind") :: string]
			local leader = guardName ~= nil or (profile ~= nil and model:GetAttribute("PackSlot") == 1)
			local plate = plates[model]
			if not plate or plate.hp ~= hp or plate.gui.Parent ~= root or plate.leader ~= leader
				or plate.owned ~= owned or plate.friendly ~= friendly or plate.compact ~= compact then
				if plate then remove(plate) end
				plate = make(hp, root, kind, leader, friendly, owned, compact)
				if allyWave then
					plate.health.fill.BackgroundColor3 = Color3.fromRGB(53,207,218)
					if not compact then plate.gui.Size = UDim2.fromOffset(58,5) end
				end
				plates[model] = plate
			end
			plate.gui.Adornee = root
			local height = math.max(4, root.Size.Y / 2 + 2)
			if profile then height = if leader then profile.barHeight else .25 end
			if model:GetAttribute("KuramaActive") then height = 18
			elseif ((model:GetAttribute("SusanooForm") or 0) :: number) >= 3 then height = 16 end
			plate.gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
			local actorId = if player then player.UserId else source:GetAttribute("TrainingBotId")
			if typeof(actorId) == "number" and source:GetAttribute("Arena") then
				arenaBadge(plate, actorId, source, hunted == actorId, now)
			elseif plate.badge then
				plate.badge.Visible = false
			end
			if plate.level and actorId then
				local state = if player then player:FindFirstChild("HeroState") else source
				plate.level.Text = tostring(if state then state:GetAttribute("Level") or 1 else 1)
				if compact and camera then
					local point, visible = camera:WorldToViewportPoint(root.Position + plate.gui.StudsOffsetWorldSpace)
					local lift = if visible then Touch.heroRow(rows,point.X,point.Y,plate.gui.Size.X.Offset) else 0
					plate.gui.SizeOffset = Vector2.new(0, .5 + (lift+2)/plate.gui.Size.Y.Offset)
				end
			elseif guardName then
				I18n.set(plate.header, tostring(guardName))
				if friendly then
					plate.header.Visible = not compact
					plate.header.TextColor3 = Color3.fromRGB(169,235,246)
					plate.health.fill.BackgroundColor3 = Color3.fromRGB(53,207,218)
					plate.health.track.Position = UDim2.fromOffset(0,if compact then 0 else 16)
				end
				plate.gui.Size = if compact then UDim2.fromOffset(48,5) else UDim2.fromOffset(114,24)
			elseif leader then
				I18n.set(plate.header, profile.name)
			elseif player then
				local hero=Heroes[tostring(source:GetAttribute("HeroId"))]
				I18n.set(plate.header, (if hero then hero.Name:split(" · ")[1] else "Герой") .. " · {player}", player.DisplayName)
			elseif actorId then
				I18n.set(plate.header, source.Name)
			elseif kind == "Summon" and not compact then
				I18n.set(plate.header, if model:GetAttribute("ItachiClone") then model.Name elseif model:GetAttribute("NativeAoda") then "Аода" elseif model:GetAttribute("NativeGamakichi") then "Гамакичи" elseif model:GetAttribute("NativeMeditationClone") then "Медитирующий клон" else "Теневой клон")
			end
			updateBar(plate.health, hp.Health, hp.MaxHealth)
			if profile then
				-- Wildlife has no mana. Reuse that row for the shared return timer.
				local patience = model:GetAttribute("CampPatience")
				local row = plate.mana
				local h = if compact then 2 else 3
				if row.track.Name ~= "CampPatience" then
					row.track.Name = "CampPatience"
					row.track.Size = UDim2.new(1, 0, 0, h)
				end
				row.track.Visible = typeof(patience) == "number"
				if typeof(patience) == "number" then
					row.fill.BackgroundColor3 = if patience <= 30 then Color3.fromRGB(255,112,51) else Color3.fromRGB(255,213,81)
					updateBar(row,patience,100)
				end
				local bottom = plate.health.track.Position.Y.Offset + plate.health.track.Size.Y.Offset
				local width = if compact then (if leader then 50 else 28) else (if leader then 160 else 58)
				plate.gui.Size = UDim2.fromOffset(width, bottom + (if row.track.Visible then h+1 else 0))
			elseif (friendly or owned) and (not compact or player ~= nil) then
				local mana, maxMana = source:GetAttribute("Mana"), source:GetAttribute("MaxMana")
				plate.mana.track.Visible = typeof(mana) == "number" and typeof(maxMana) == "number" and maxMana > 0
				if plate.mana.track.Visible then updateBar(plate.mana, mana :: number, maxMana :: number) end
			end
			local kurama = plate.kurama
			if kurama then
				local value, limit = model:GetAttribute("KuramaChakra"), model:GetAttribute("KuramaChakraThreshold")
				-- Sage Mode borrows the gauge: the nature chakra drains until the mode ends.
				local readyAt, expiresAt = model:GetAttribute("SageReadyAt"), model:GetAttribute("SageExpiresAt")
				if model:GetAttribute("SagePhase") == "Active" and typeof(readyAt) == "number" and typeof(expiresAt) == "number" and expiresAt > readyAt then
					value, limit = math.clamp(expiresAt - workspace:GetServerTimeNow(), 0, expiresAt - readyAt), expiresAt - readyAt
					kurama.fill.BackgroundColor3 = Color3.fromRGB(150, 224, 96)
				else
					kurama.fill.BackgroundColor3 = Color3.fromRGB(255, 159, 52)
				end
				local show = typeof(value) == "number" and typeof(limit) == "number" and limit > 0
				if show ~= kurama.track.Visible then
					kurama.track.Visible = show
					plate.mana.track.Position = UDim2.fromOffset(15, if show then 8 else 10)
					plate.health.track.Size = UDim2.new(1,-16,0,if show then 4 else 6)
				end
				if show then updateBar(kurama, value :: number, limit :: number) end
			end
			if not profile and not guardName and not friendly and not compact then
				local width = if leader then 160 elseif actorId then 156 elseif kind == "Summon" then 125 else 58
				plate.gui.Size = UDim2.fromOffset(width, if plate.header.Visible then 24 else 5)
			end
		end
		if team and round and match and match:GetAttribute("Phase") == "InProgress" and not viewer:GetAttribute("Spectating") then
			if viewer.Character then visit(viewer.Character, "Hero", viewer) end
			for _, player in Players:GetPlayers() do
				if player == viewer then continue end
				local model = player.Character
				if model then visit(model, "Hero", player) end
			end
			local bots = workspace:FindFirstChild("TrainingBots")
			if bots then for _, model in bots:GetChildren() do visit(model, "Hero", nil) end end
			local summons = workspace:FindFirstChild("HeroSummons")
			if summons then for _, model in summons:GetChildren() do visit(model, "Summon", nil) end end
			local wild=workspace:FindFirstChild("JungleCamps")
			local guards=workspace:FindFirstChild("BaseGuards")
			if guards then for _,model in guards:GetChildren() do visit(model,"Minion",nil) end end
			if wild then for _,model in wild:GetChildren() do visit(model,"Minion",nil) end end
			local npcs = workspace:FindFirstChild("NPCs")
			local minions = if npcs then npcs:FindFirstChild("SurvivalMinions") else nil
			if minions then for _, model in minions:GetChildren() do visit(model, "Minion", nil) end end
		end
		for model, plate in plates do
			if not seen[model] then remove(plate); plates[model] = nil end
		end
	end)
end

return Controller
