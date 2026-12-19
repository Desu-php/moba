--!strict
local Visibility=require(game:GetService("ReplicatedStorage").Shared.Combat.EnemyVisibility)
local Collection = game:GetService("CollectionService")
local Input = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config.AbilityConfig)
local Controller = {}

type Marker = {gui: BillboardGui, stars: {TextLabel}}
local function makeMarker(root: BasePart): Marker
	local gui = Instance.new("BillboardGui")
	gui.Name = "StunIndicator"
	gui.Adornee = root
	gui.Size = UDim2.fromOffset(52, 23)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Archivable = false
	local stars: {TextLabel} = {}
	for i = 1, 3 do
		local star = Instance.new("TextLabel")
		star.Name = "Star"..i
		star.AnchorPoint = Vector2.new(.5, .5)
		star.Size = UDim2.fromOffset(18, 18)
		star.BackgroundTransparency = 1
		star.Font = Enum.Font.GothamBold
		star.Text = "★"
		star.TextColor3 = Color3.fromRGB(255, 222, 102)
		star.TextStrokeColor3 = Color3.fromRGB(86, 54, 23)
		star.TextStrokeTransparency = .2
		star.Parent = gui
		table.insert(stars, star)
	end
	gui.Parent = root
	return {gui = gui, stars = stars}
end

local started = false
function Controller.Start()
	if started then return end
	started = true
	local viewer = Players.LocalPlayer
	local tracked: {[Model]: boolean} = {}
	local markers: {[Model]: Marker} = {}
	local function clear(model: Model)
		local marker = markers[model]
		if marker then marker.gui:Destroy(); markers[model] = nil end
	end
	local function add(item: Instance)
		if item:IsA("Model") then tracked[item] = true end
	end
	Collection:GetInstanceAddedSignal("CombatStunned"):Connect(add)
	Collection:GetInstanceRemovedSignal("CombatStunned"):Connect(function(item)
		if item:IsA("Model") then tracked[item] = nil; clear(item) end
	end)
	for _, item in Collection:GetTagged("CombatStunned") do add(item) end

	RunService.PreRender:Connect(function()
		if not next(tracked) then return end
		local now = workspace:GetServerTimeNow()
		local camera = workspace.CurrentCamera
		local origin = if camera then camera.Focus.Position else nil
		local team = viewer:GetAttribute("TeamId")
		local match = ReplicatedStorage:FindFirstChild("SurvivalState")
		for model in tracked do
			local untilAt = model:GetAttribute("CombatStunUntil")
			local root = model:FindFirstChild("HumanoidRootPart")
			local hp = model:FindFirstChildOfClass("Humanoid")
			local enemyTeam = model:GetAttribute("TeamId")
			if not origin or not model:IsDescendantOf(workspace) or model == viewer.Character
				or (team ~= nil and enemyTeam == team) or Visibility.hidden(viewer.Character,model)
				or (match and (match:GetAttribute("Phase") ~= "InProgress" or model:GetAttribute("RoundId") ~= match:GetAttribute("RoundId")))
				or not hp or hp.Health <= 0 or not root or not root:IsA("BasePart")
				or typeof(untilAt) ~= "number" or untilAt <= now
				or (origin - root.Position).Magnitude > Config.Visual.ViewDistance then
				clear(model)
				continue
			end
			local marker = markers[model]
			if not marker or marker.gui.Parent ~= root then
				clear(model)
				marker = makeMarker(root)
				markers[model] = marker
			end
			local head = model:FindFirstChild("Head")
			local crown = if head and head:IsA("BasePart") then head.Position.Y + head.Size.Y/2 - root.Position.Y else root.Size.Y/2
			local height = math.max(crown + 1, 5.6)
			if model:GetAttribute("KuramaActive") then height = math.max(height, 20)
			elseif ((model:GetAttribute("SusanooForm") or 0) :: number) >= 3 then height = math.max(height, 18) end
			marker.gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
			local touch = Input.PreferredInput == Enum.PreferredInput.Touch
			local plate = if touch then root:FindFirstChild("EnemyVitals") else nil
			if plate and plate:IsA("BillboardGui") then
				marker.gui.StudsOffsetWorldSpace = plate.StudsOffsetWorldSpace
				marker.gui.SizeOffset = Vector2.new(0, ((plate.SizeOffset.Y+.5)*plate.Size.Y.Offset+7)/23)
			else
				marker.gui.SizeOffset = Vector2.zero
			end
			for i, star in marker.stars do
				if touch then
					star.Visible = i == 1
					star.Position = UDim2.fromScale(.5,.5)
					star.TextSize = 13
					star.Rotation = 0
					continue
				end
				star.Visible = true
				local angle = now*5 + (i-1)*math.pi*2/3
				local depth = math.sin(angle)
				star.Position = UDim2.fromScale(.5 + .32*math.cos(angle), .5 + .23*depth)
				star.TextSize = 13 + 2*depth
				star.Rotation = 15*math.sin(angle*2)
				star.ZIndex = if depth > 0 then 2 else 1
			end
		end
	end)
end
return Controller
