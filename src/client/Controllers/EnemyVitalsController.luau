--!strict
local Visibility=require(game:GetService("ReplicatedStorage").Shared.Combat.EnemyVisibility)
local Appearance=require(script.Parent.HeroAppearanceTransition)
local Heroes=require(game:GetService("ReplicatedStorage").Shared.Config.HeroConfig).Heroes
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Collection = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CameraRules = require(ReplicatedStorage.Shared.Combat.CombatCameraRules)
local profiles = require(ReplicatedStorage.Shared.Config.JungleConfig).Profiles
local Controller = {}
local started = false

type Bar = {track: Frame, fill: Frame}
type Plate = {
	gui: BillboardGui, header: TextLabel, health: Bar, mana: Bar,
	level: TextLabel?, leader: boolean, owned: boolean,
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

local function heroBars(gui: BillboardGui, health: Bar, mana: Bar, owned: boolean): TextLabel
	local accent = if owned then Color3.fromRGB(93, 231, 109) else Color3.fromRGB(53, 207, 218)
	local dark = Color3.fromRGB(13, 20, 30)
	gui.Size = UDim2.fromOffset(if owned then 118 else 103, 20)
	gui.AlwaysOnTop = owned
	local level = Instance.new("TextLabel")
	level.Name = "Level"
	level.Size = UDim2.fromOffset(18, 18)
	level.Position = UDim2.fromOffset(1, 1)
	level.BackgroundColor3 = dark
	level.BorderSizePixel = 0
	level.Font = Enum.Font.GothamBold
	level.TextSize = 12
	level.TextColor3 = Color3.new(1, 1, 1)
	level.Parent = gui
	local rim = Instance.new("UIStroke")
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Color = accent
	rim.Parent = level
	for _, row in {health, mana} do
		local isHP = row == health
		row.track.Position = UDim2.fromOffset(21, if isHP then 3 else 14)
		row.track.Size = UDim2.new(1, -22, 0, if isHP then 9 else 3)
		row.fill.BackgroundColor3 = if isHP then accent else Color3.fromRGB(67, 152, 255)
		local stroke = Instance.new("UIStroke")
		stroke.Color = dark
		stroke.Parent = row.track
	end
	for i = 1, 9 do
		local tick = Instance.new("Frame")
		tick.Name = "Divider"
		tick.Size = UDim2.new(0, 1, 1, 0)
		tick.Position = UDim2.fromScale(i / 10, 0)
		tick.BackgroundColor3 = dark
		tick.BackgroundTransparency = if i == 5 then .12 else .47
		tick.BorderSizePixel = 0
		tick.ZIndex = 2
		tick.Parent = health.track
	end
	return level
end

local function make(hp: Humanoid, root: BasePart, kind: string, leader: boolean, friendly: boolean, owned: boolean): Plate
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
	header.Visible = not friendly and (kind ~= "Minion" or leader)
	header.Parent = gui
	local top = if header.Visible then 16 else 0
	local h = if kind == "Minion" and not leader then 5 else 8
	local health = bar(gui, "HP", Color3.fromRGB(176, 54, 57), top, h)
	local mana = bar(gui, "MP", Color3.fromRGB(43, 109, 172), top + h + 1, 5)
	local level = if friendly then heroBars(gui, health, mana, owned) else nil
	local display = hp.DisplayDistanceType
	hp.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	gui.Archivable = false
	gui.Parent = root
	return {gui = gui, header = header, health = health, mana = mana, hp = hp, display = display,
		level = level, leader = leader, owned = owned}
end

local function remove(plate: Plate)
	if plate.hp.Parent then plate.hp.DisplayDistanceType = plate.display end
	plate.gui:Destroy()
end

local function updateBar(row: Bar, current: number, maximum: number)
	local fraction = math.clamp(current / math.max(1, maximum), 0, 1)
	row.fill.Size = UDim2.fromScale(fraction, 1)
end

-- BillboardGui.MaxDistance measures from the camera lens. Keep the same
-- battlefield radius for health bars and signs as the player changes zoom.
local function updateLabels(origin: Vector3?)
	for _, board in Collection:GetTagged("BattlefieldLabel") do
		if not board:IsA("BillboardGui") then continue end
		local part = board.Adornee or board.Parent
		local range = board:GetAttribute("DisplayRange")
		local visible = origin ~= nil and part ~= nil and part:IsA("BasePart")
			and typeof(range) == "number" and range > 0 and (origin - part.Position).Magnitude <= range
		if board.Enabled ~= visible then board.Enabled = visible end
	end
end

function Controller.Start()
	if started then return end
	started = true
	local viewer = Players.LocalPlayer
	local plates: {[Model]: Plate} = {}
	-- Keep native labels suppressed even if a hidden hero is out of plate range.
	local suppressed: {[Humanoid]: Enum.HumanoidDisplayDistanceType} = {}
	local tracked: {[Player]:Model}={}
	local function release(player:Player)
		local old=tracked[player]
		if old then Appearance.conceal(old,0);tracked[player]=nil end
	end
	Players.PlayerRemoving:Connect(release)
	local function hidden(model: Model): boolean
		return Visibility.presentation(viewer.Character,viewer:GetAttribute("TeamId") :: string?,model)==1
	end
	RunService.PreRender:Connect(function()
		local team=viewer:GetAttribute("TeamId")
		for hp,display in suppressed do
			local m=hp.Parent
			if not m or not m:IsA("Model") or not m:IsDescendantOf(workspace) or not hidden(m) then
				if m then hp.DisplayDistanceType=display end
				suppressed[hp]=nil
			end
		end
		for _,player in Players:GetPlayers() do
			local m=player.Character
			if tracked[player] and tracked[player]~=m then release(player) end
			if not m then continue end
			local alpha=Visibility.presentation(viewer.Character,team :: string?,m)
			if alpha>0 then
				Appearance.conceal(m,alpha)
				tracked[player]=m
			elseif tracked[player] then release(player) end
			if alpha==1 then
				local hp=m:FindFirstChildOfClass("Humanoid")
				local plate=plates[m]
				if plate then remove(plate);plates[m]=nil end
				if hp and not suppressed[hp] then
					suppressed[hp]=hp.DisplayDistanceType
					hp.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
				end
			end
		end
	end)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < .15 then return end
		elapsed = 0
		local seen: {[Model]: boolean} = {}
		-- CameraController anchors Focus to the hero even when aiming ahead.
		local camera = workspace.CurrentCamera
		local origin = if camera then camera.Focus.Position else nil
		local view = CameraRules.view(camera)
		local match = ReplicatedStorage:FindFirstChild("SurvivalState")
		local team = viewer:GetAttribute("TeamId")
		local round = if match then match:GetAttribute("RoundId") else nil
		updateLabels(if match and match:GetAttribute("Phase") == "InProgress" then origin else nil)
		local function visit(model: Instance, kind: string, player: Player?)
			if not origin or not model:IsA("Model") or model:GetAttribute("EntityKind") ~= kind then return end
			local other = model:GetAttribute("TeamId")
			local friendly = other == team
			local owned = player == viewer
			if not other or (friendly and not player) or model:GetAttribute("RoundId") ~= round then return end
			local root = model:FindFirstChild("HumanoidRootPart")
			if not root or not root:IsA("BasePart") then return end
			local range = if kind == "Hero" then 125 elseif kind == "Summon" then 90 else 55
			if (origin - root.Position).Magnitude > range then return end
			-- Keep the same gameplay ranges and allow for raised labels,
			-- large forms and a small margin at the screen edge.
			if not owned and not CameraRules.intersects(view, root.Position, if player then 30 else 16) then return end
			local hp = model:FindFirstChildOfClass("Humanoid")
			if not hp or hp.Health <= 0 or suppressed[hp] or hidden(model) then return end
			seen[model] = true
			local profile = profiles[model:GetAttribute("ForestKind")]
			local leader = profile ~= nil and model:GetAttribute("PackSlot") == 1
			local plate = plates[model]
			if not plate or plate.hp ~= hp or plate.gui.Parent ~= root or plate.leader ~= leader
				or plate.owned ~= owned or (plate.level ~= nil) ~= friendly then
				if plate then remove(plate) end
				plate = make(hp, root, kind, leader, friendly, owned)
				plates[model] = plate
			end
			plate.gui.Adornee = root
			local height = math.max(4, root.Size.Y / 2 + 2)
			if profile then height = if leader then profile.barHeight else .25 end
			if model:GetAttribute("KuramaActive") then height = 18
			elseif ((model:GetAttribute("SusanooForm") or 0) :: number) >= 3 then height = 16 end
			plate.gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
			if plate.level and player then
				local state = player:FindFirstChild("HeroState")
				plate.level.Text = tostring(if state then state:GetAttribute("Level") or 1 else 1)
			elseif leader then
				plate.header.Text = profile.name
			elseif player then
				local hero=Heroes[tostring(model:GetAttribute("HeroId"))]
				plate.header.Text = (if hero then hero.Name:split(" · ")[1] else "Герой") .. " · " .. player.DisplayName
			elseif kind == "Summon" then
				plate.header.Text = if model:GetAttribute("ItachiClone") then model.Name elseif model:GetAttribute("NativeAoda") then "Аода" elseif model:GetAttribute("NativeGamakichi") then "Гамакичи" elseif model:GetAttribute("NativeMeditationClone") then "Медитирующий клон" else "Теневой клон"
			end
			updateBar(plate.health, hp.Health, hp.MaxHealth)
			local mana, maxMana = model:GetAttribute("Mana"), model:GetAttribute("MaxMana")
			local hasMana = typeof(mana) == "number" and typeof(maxMana) == "number" and maxMana > 0
			plate.mana.track.Visible = hasMana
			if hasMana then updateBar(plate.mana, mana :: number, maxMana :: number) end
			if not friendly then
				local width = if leader then 160 elseif player then 156 elseif kind == "Summon" then 125 else 58
				plate.gui.Size = UDim2.fromOffset(width, (if plate.header.Visible then 24 else 5) + (if hasMana then 6 else 0))
			end
		end
		if team and round and match and match:GetAttribute("Phase") == "InProgress" and not viewer:GetAttribute("Spectating") then
			for _, player in Players:GetPlayers() do
				local model = player.Character
				if model then visit(model, "Hero", player) end
			end
			local summons = workspace:FindFirstChild("HeroSummons")
			if summons then for _, model in summons:GetChildren() do visit(model, "Summon", nil) end end
			local wild=workspace:FindFirstChild("JungleCamps")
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
