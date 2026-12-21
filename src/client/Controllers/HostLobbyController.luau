--!strict
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local View = require(script.Parent.MobaHUDView)
local Config = require(RS.Shared.Config.GameModeConfig)
local Lobby = {}

local function caption(parent: Instance, name: string, text: string, x: number, y: number, size: UDim2, fontSize: number, color: Color3)
	local item = View.label(parent, name, size, UDim2.fromOffset(x, y), fontSize)
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.TextColor3 = color
	item.Text = text
	return item
end

local function button(parent: Instance, name: string, width: number, height: number): TextButton
	local item = Instance.new("TextButton")
	item.Name = name
	item.Size = UDim2.fromOffset(width, height)
	item.AnchorPoint = Vector2.new(1, .5)
	item.Position = UDim2.new(1, -8, .5, 0)
	item.BorderSizePixel = 0
	item.Font = Enum.Font.GothamMedium
	item.TextSize = 14
	item.Parent = parent
	return item
end

function Lobby.Start()
	local player = Players.LocalPlayer
	local state = RS:WaitForChild("SurvivalState")
	if not state:GetAttribute("HeroSelectionRequired") then return end
	local remote = state:WaitForChild("HostLobby") :: RemoteEvent
	if remote:GetAttribute("Started") then return end
	local capacity = state:GetAttribute("TeamCapacity") :: number
	local gui = Instance.new("ScreenGui")
	gui.Name = "MatchLobby"
	gui.DisplayOrder = 40
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local bg = View.frame(gui, "Background", UDim2.fromScale(1, 1), UDim2.new())
	bg.BackgroundColor3 = Color3.fromRGB(18, 24, 34)
	bg.Active = true
	local panel = View.frame(bg, "Lobby", UDim2.fromScale(1, 1), UDim2.fromScale(.5, .5))
	panel.AnchorPoint = Vector2.new(.5, .5)
	panel.BackgroundColor3 = Color3.fromRGB(24, 31, 42)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(940, 594)
	limit.Parent = panel
	local muted = Color3.fromRGB(165, 179, 195)
	local title = caption(panel, "Title", "Лобби матча", 16, 10, UDim2.new(1, -128, 0, 40), 27, View.Text)
	title.Font = Enum.Font.GothamBold
	local hostName = caption(panel, "Host", "", 17, 51, UDim2.new(1, -34, 0, 24), 15, muted)
	local count = caption(panel, "Count", "", 0, 17, UDim2.fromOffset(100, 30), 19, View.Gold)
	count.Position = UDim2.new(1, -116, 0, 17)
	count.TextXAlignment = Enum.TextXAlignment.Right
	local modes = View.frame(panel, "Modes", UDim2.new(1, -32, 0, 44), UDim2.fromOffset(16, 84))
	modes.BackgroundTransparency = 1
	local choices: {[string]: TextButton} = {}
	for index, id in {"Classic", "SingleLane"} do
		local choice = button(modes, id, 0, 44)
		choice.AnchorPoint = Vector2.zero
		choice.Size = UDim2.new(.5, -5, 1, 0)
		choice.Position = UDim2.new((index-1)*.5, (index-1)*5, 0, 0)
		choice.Text = if id == "Classic" then "Классический" else "Упрощённый"
		choice.Font = Enum.Font.GothamBold
		choice.Activated:Connect(function()
			if remote:GetAttribute("Host") == player.UserId then remote:FireServer("Mode", id) end
		end)
		choices[id] = choice
	end
	local detail = caption(panel, "ModeDetails", "", 16, 132, UDim2.new(1, -32, 0, 32), 14, muted)
	detail.TextWrapped = true
	detail.TextTruncate = Enum.TextTruncate.None
	local list = Instance.new("ScrollingFrame")
	list.Name = "Teams"
	list.Size = UDim2.new(1, -32, 1, -244)
	list.Position = UDim2.fromOffset(16, 170)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.Parent = panel
	local footer = View.frame(panel, "Footer", UDim2.new(1, -32, 0, 54), UDim2.new(0, 16, 1, -63))
	footer.BackgroundTransparency = 1
	local start = button(footer, "StartMatch", 182, 46)
	start.Position = UDim2.fromScale(1, .5)
	start.BackgroundColor3 = View.Gold
	start.TextColor3 = View.Background
	start.Text = "Начать матч"
	start.Font = Enum.Font.GothamBold
	start.Activated:Connect(function() remote:FireServer("Start") end)
	local waiting = caption(footer, "Waiting", "", 0, 0, UDim2.fromScale(1, 1), 15, muted)

	local columns: {Frame} = {}
	local rows: {{name: TextLabel, control: TextButton, value: any}} = {}
	local rowHeight = 54
	local teamHeight = 40 + capacity * rowHeight
	for side, team in Config.Teams do
		local column = View.frame(list, team.Id, UDim2.new(), UDim2.new())
		column.BackgroundTransparency = 1
		table.insert(columns, column)
		local stripe = View.frame(column, "Accent", UDim2.new(1, 0, 0, 2), UDim2.new())
		stripe.BackgroundColor3 = team.Color
		caption(column, "TeamName", team.DisplayName, 8, 5, UDim2.new(1, -16, 0, 30), 16, team.Color)
		for n = 1, capacity do
			local slot = (side - 1) * capacity + n
			local cell = View.frame(column, "Slot" .. slot, UDim2.new(1, 0, 0, rowHeight - 4), UDim2.fromOffset(0, 40 + (n - 1) * rowHeight))
			cell.BackgroundColor3 = Color3.fromRGB(33, 43, 56)
			local name = caption(cell, "Member", "", 12, 0, UDim2.new(1, -24, 1, 0), 15, View.Text)
			local control = button(cell, "Manage", 92, 40)
			control.BackgroundColor3 = Color3.fromRGB(47, 60, 74)
			local row = { name = name, control = control, value = nil :: any }
			rows[slot] = row
			control.Activated:Connect(function()
				local value = row.value
				if typeof(value) == "number" then
					remote:FireServer("Kick", slot, value)
				else
					remote:FireServer(if value == false then "Open" else "Close", slot)
				end
			end)
		end
	end

	local function layout()
		-- Keep both mode buttons and Start fixed. Only the team list scrolls,
		-- even on a short landscape phone with the Roblox bar above the panel.
		local touch = Input.PreferredInput == Enum.PreferredInput.Touch
		title.TextSize = if touch then 19 else 27
		title.Position = UDim2.fromOffset(16, if touch then 0 else 10)
		hostName.Position = if touch then UDim2.fromOffset(160, 8) else UDim2.fromOffset(17, 51)
		hostName.Size = UDim2.new(1, if touch then -248 else -34, 0, 24)
		count.Position = UDim2.new(1, -116, 0, if touch then 5 else 17)
		modes.Position = UDim2.fromOffset(16, if touch then 40 else 84)
		detail.Position = UDim2.fromOffset(16, if touch then 82 else 132)
		list.Position = UDim2.fromOffset(16, if touch then 114 else 170)
		list.Size = UDim2.new(1, -32, 1, if touch then -174 else -244)
		footer.Position = UDim2.new(0, 16, 1, if touch then -57 else -63)
		for _, row in rows do
			row.control.Size = UDim2.fromOffset(92, if touch then 44 else 40)
			row.name.TextSize = if touch then 13 else 15
		end
		local stacked = panel.AbsoluteSize.X - 32 < (if touch then 488 else 590)
		for side, column in columns do
			column.Size = if stacked then UDim2.new(1, -6, 0, teamHeight) else UDim2.new(.5, -9, 0, teamHeight)
			column.Position = if stacked then UDim2.fromOffset(0, (side - 1) * (teamHeight + 12))
				else UDim2.new((side - 1) * .5, (side - 1) * 6, 0, 0)
		end
		list.CanvasSize = UDim2.fromOffset(0, if stacked then teamHeight * 2 + 12 else teamHeight)
	end

	local function displayName(userId: number): string
		local member = Players:GetPlayerByUserId(userId)
		return if member then member.DisplayName else tostring(userId)
	end
	local function render()
		local host = remote:GetAttribute("Host")
		local owns = host == player.UserId
		hostName.Text = if owns then "Ты — хост" elseif typeof(host) == "number" then "Хост · " .. displayName(host) else ""
		local selected = remote:GetAttribute("Mode")
		for id, choice in choices do
			choice.Interactable = owns
			choice.AutoButtonColor = owns and selected ~= id
			choice.BackgroundColor3 = if selected == id then View.Gold else Color3.fromRGB(47, 60, 74)
			choice.TextColor3 = if selected == id then View.Background else View.Text
		end
		detail.Text = if selected == "SingleLane" then "Долина Завершения  ·  1 линия  ·  по 1 башне  ·  без леса"
			else "3 линии  ·  по 9 башен  ·  лес"
		local occupied = 0
		for slot, row in rows do
			local value = remote:GetAttribute("Slot" .. slot)
			row.value = value
			local control = row.control
			control.Visible = owns and value ~= player.UserId
			row.name.Size = UDim2.new(1, if control.Visible then -120 else -24, 1, 0)
			if typeof(value) == "number" then
				occupied += 1
				row.name.Text = displayName(value) .. (if value == host then "  ·  Хост" elseif value == player.UserId then "  ·  Ты" else "")
				row.name.TextColor3 = View.Text
				control.Text = "Исключить"
				control.TextColor3 = Color3.fromRGB(247, 166, 153)
			else
				row.name.Text = if value == false then "Слот закрыт" else "Свободно"
				row.name.TextColor3 = muted
				control.Text = if value == false then "Открыть" else "Закрыть"
				control.TextColor3 = View.Text
			end
		end
		count.Text = string.format("%d / %d", occupied, #rows)
		start.Visible = owns
		waiting.Text = if owns then "" else "Ожидаем запуска матча хостом"
	end
	local connections = {}
	local function update()
		if remote:GetAttribute("Started") then
			for _, connection in connections do connection:Disconnect() end
			gui:Destroy()
			return
		end
		render()
	end
	table.insert(connections, remote.AttributeChanged:Connect(update))
	table.insert(connections, Players.PlayerAdded:Connect(render))
	table.insert(connections, panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	table.insert(connections, Input:GetPropertyChangedSignal("PreferredInput"):Connect(layout))
	layout()
	update()
end
return Lobby
