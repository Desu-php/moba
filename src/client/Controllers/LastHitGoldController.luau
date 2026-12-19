--!strict
local Storage = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Rounds = require(script.Parent.RoundController)
local Controller = {}

function Controller.Start()
	local state = Storage:WaitForChild("SurvivalState")
	local event = state:WaitForChild("LastHitGold") :: RemoteEvent
	local effects = Instance.new("Folder")
	effects.Name = "LocalLastHitGold"
	effects.Parent = workspace
	Rounds.Watch(function() effects:ClearAllChildren() end)
	event.OnClientEvent:Connect(function(position: Vector3, amount: number, roundId: number)
		if not Rounds.Accepts(roundId) then return end
		-- The creep can despawn while the number is still on screen.
		local anchor = Instance.new("Part")
		anchor.Anchored = true
		anchor.Transparency = 1
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.CanQuery = false
		anchor.Size = Vector3.one
		anchor.Position = position
		anchor.Parent = effects
		local board = Instance.new("BillboardGui")
		local touch = Input.PreferredInput == Enum.PreferredInput.Touch
		board.Size = if touch then UDim2.fromOffset(62, 20) else UDim2.fromOffset(108, 40)
		if touch then board.SizeOffset = Vector2.new(.32,.6) end
		board.StudsOffsetWorldSpace = Vector3.yAxis * 4
		board.AlwaysOnTop = true
		board.Parent = anchor
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = if touch then 14 else 27
		label.TextColor3 = Color3.fromRGB(255, 213, 70)
		label.TextStrokeColor3 = Color3.fromRGB(68, 38, 13)
		label.TextStrokeTransparency = 0.15
		label.Text = "+" .. tostring(amount)
		label.Parent = board
		TweenService:Create(board, TweenInfo.new(1), {StudsOffsetWorldSpace = Vector3.yAxis * 7}):Play()
		TweenService:Create(label, TweenInfo.new(0.35, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 0.65),
			{TextTransparency = 1, TextStrokeTransparency = 1}):Play()
		Debris:AddItem(anchor, 1.1)
	end)
end

return Controller
