--!strict
local Visibility=require(game:GetService("ReplicatedStorage").Shared.Combat.EnemyVisibility)
local Heroes=require(game:GetService("ReplicatedStorage").Shared.Config.HeroConfig).Heroes
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local profiles = require(ReplicatedStorage.Shared.Config.JungleConfig).Profiles
local Controller = {}
local started = false

type Bar = {track: Frame, fill: Frame}
type Plate = {
	gui: BillboardGui, header: TextLabel, health: Bar, mana: Bar,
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

local function make(hp: Humanoid, root: BasePart, kind: string, leader: boolean): Plate
	local gui = Instance.new("BillboardGui")
	gui.Name = "EnemyVitals"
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
	header.Visible = kind ~= "Minion" or leader
	header.Parent = gui
	local top = if header.Visible then 16 else 0
	local health = bar(gui, "HP", Color3.fromRGB(176, 54, 57), top, 8)
	local mana = bar(gui, "MP", Color3.fromRGB(43, 109, 172), top + 9, 5)
	local display = hp.DisplayDistanceType
	hp.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	gui.Archivable = false
	gui.Parent = root
	return {gui = gui, header = header, health = health, mana = mana, hp = hp, display = display}
end

local function remove(plate: Plate)
	if plate.hp.Parent then plate.hp.DisplayDistanceType = plate.display end
	plate.gui:Destroy()
end

local function updateBar(row: Bar, current: number, maximum: number)
	local fraction = math.clamp(current / math.max(1, maximum), 0, 1)
	row.fill.Size = UDim2.fromScale(fraction, 1)
end

function Controller.Start()
	if started then return end
	started = true
	local viewer = Players.LocalPlayer
	local plates: {[Model]: Plate} = {}
	-- Keep native labels suppressed even if a hidden hero is out of plate range.
	local suppressed: {[Humanoid]: Enum.HumanoidDisplayDistanceType} = {}
	local function hidden(model: Model): boolean
		local own=viewer.Character
		return Visibility.hidden(own,model) or (own ~= nil and own:GetAttribute("ObitoRealm") ~= model:GetAttribute("ObitoRealm"))
	end
	RunService.PreRender:Connect(function()
		local team=viewer:GetAttribute("TeamId")
		for hp,display in suppressed do
			local m=hp.Parent
			if not m or not m:IsA("Model") or not m:IsDescendantOf(workspace) or m:GetAttribute("TeamId")==team or not hidden(m) then
				if m then hp.DisplayDistanceType=display end
				suppressed[hp]=nil
			end
		end
		for _,player in Players:GetPlayers() do
			local m=player.Character
			if m and player~=viewer and team and m:GetAttribute("TeamId")~=team and hidden(m) then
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
		local camera = workspace.CurrentCamera
		local match = ReplicatedStorage:FindFirstChild("SurvivalState")
		local team = viewer:GetAttribute("TeamId")
		local round = if match then match:GetAttribute("RoundId") else nil
		local function visit(model: Instance, kind: string, player: Player?)
			if not camera or not model:IsA("Model") or model:GetAttribute("EntityKind") ~= kind then return end
			local other = model:GetAttribute("TeamId")
			if hidden(model) or not other or other == team or model:GetAttribute("RoundId") ~= round then return end
			local root = model:FindFirstChild("HumanoidRootPart")
			local hp = model:FindFirstChildOfClass("Humanoid")
			if not root or not root:IsA("BasePart") or not hp or hp.Health <= 0 or suppressed[hp] then return end
			local range = if kind == "Hero" then 125 elseif kind == "Summon" then 90 else 55
			if (camera.CFrame.Position - root.Position).Magnitude > range then return end
			seen[model] = true
			local profile = profiles[model:GetAttribute("ForestKind")]
			local leader = profile ~= nil and model:GetAttribute("PackSlot") == 1
			local plate = plates[model]
			if not plate or plate.hp ~= hp or plate.gui.Parent ~= root or plate.header.Visible ~= (kind ~= "Minion" or leader) then
				if plate then remove(plate) end
				plate = make(hp, root, kind, leader)
				plates[model] = plate
			end
			plate.gui.Adornee = root
			local height = math.max(4, root.Size.Y / 2 + 2)
			if profile then height = if leader then profile.barHeight else .25 end
			if model:GetAttribute("KuramaActive") then height = 18
			elseif ((model:GetAttribute("SusanooForm") or 0) :: number) >= 3 then height = 16 end
			plate.gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
			if leader then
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
			local width = if leader then 160 elseif player then 156 elseif kind == "Summon" then 125 else 82
			plate.gui.Size = UDim2.fromOffset(width, (if plate.header.Visible then 24 else 8) + (if hasMana then 6 else 0))
		end
		if team and round and match and match:GetAttribute("Phase") == "InProgress" and not viewer:GetAttribute("Spectating") then
			for _, player in Players:GetPlayers() do
				local model = player.Character
				if player ~= viewer and model then visit(model, "Hero", player) end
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
