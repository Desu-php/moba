--!strict
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local View = require(script.Parent.MobaHUDView)
local Config = require(RS.Shared.Config.GameModeConfig)
local Battlefields = require(RS.Shared.Config.Battlefields)
local Lobby = {}
local muted = Color3.fromRGB(164, 180, 197)
local slate = Color3.fromRGB(36, 49, 65)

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
	item.Text = ""
	View.round(item, 6)
	item.Parent = parent
	return item
end

-- A single diagonal route or three connected routes between the two bases.
local function laneSeal(parent: TextButton, lanes: number)
	local disc = View.frame(parent, "Seal", UDim2.fromOffset(36, 36), UDim2.new(0, 12, .5, -18))
	disc.BackgroundColor3 = View.Ink
	View.round(disc)
	View.rim(disc, View.Brass, 1)
	local function mark(x: number, y: number, width: number, height: number, angle: number)
		local line = View.frame(disc, "Route", UDim2.fromOffset(width, height), UDim2.fromOffset(x, y))
		line.AnchorPoint = Vector2.new(.5, .5)
		line.BackgroundColor3 = View.Gold
		line.Rotation = angle
	end
	if lanes==0 then
		for i=0,7 do
			local a=math.pi*i/4
			mark(18+math.cos(a)*10,18+math.sin(a)*10,4,4,45)
		end
		mark(18,18,7,7,45)
		return disc
	end
	if lanes == 3 then
		for _, edge in {10, 26} do
			mark(18, edge, 16, 2, 0)
			mark(edge, 18, 2, 16, 0)
		end
	end
	mark(18, 18, 22, 2, -45)
	mark(10, 26, 5, 5, 45)
	mark(26, 10, 5, 5, 45)
	return disc
end

function Lobby.Start()
	local player = Players.LocalPlayer
	local state = RS:WaitForChild("SurvivalState")
	if not state:GetAttribute("HeroSelectionRequired") then return end
	local remote = state:WaitForChild("HostLobby") :: RemoteEvent
	local capacity = state:GetAttribute("TeamCapacity") :: number
	local gui = Instance.new("ScreenGui")
	gui.Name = "MatchLobby"
	gui.DisplayOrder = 40
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	-- Cover the HUD behind the safe area, keeping every button inside it.
	local bg = View.frame(gui, "Background", UDim2.new(1, 320, 1, 320), UDim2.fromOffset(-160, -160))
	bg.BackgroundColor3 = Color3.new(1, 1, 1)
	View.tint(bg, Color3.fromRGB(23, 37, 55), Color3.fromRGB(8, 13, 22))
	bg.Active = true
	local panel = View.frame(gui, "Lobby", UDim2.fromScale(1, 1), UDim2.fromScale(.5, .5))
	panel.AnchorPoint = Vector2.new(.5, .5)
	panel.BackgroundColor3 = View.Ink
	View.round(panel, 10)
	View.rim(panel, View.Brass, 1).Transparency = .55
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(860, 490)
	limit.Parent = panel
	local title = caption(panel, "Title", "Лобби", 16, 0, UDim2.fromOffset(90, 50), 24, View.Text)
	title.Font = Enum.Font.GothamBold
	local hostName = caption(panel, "Host", "", 110, 0, UDim2.new(1, -210, 0, 50), 14, muted)
	local count = caption(panel, "Count", "", 0, 0, UDim2.fromOffset(82, 50), 17, View.Gold)
	count.Position = UDim2.new(1, -98, 0, 0)
	count.TextXAlignment = Enum.TextXAlignment.Right
	local modes = View.frame(panel, "Modes", UDim2.new(), UDim2.new())
	modes.BackgroundTransparency = 1
	local choices: {{button: TextButton, name: TextLabel, detail: TextLabel, seal: Frame, border: UIStroke, check: TextLabel}} = {}
	for index, map in Battlefields.Cards do
		local id = map.Id
		local choice = button(modes, id, 0, 0)
		choice.AnchorPoint = Vector2.zero
		choice.LayoutOrder = index
		local border = View.rim(choice, View.Brass, 1.5)
		local seal = laneSeal(choice, map.Lanes)
		local name = caption(choice, "MapName", map.Name, 0, 0, UDim2.new(), 18, View.Text)
		name.Font = Enum.Font.GothamBold
		View.fit(name, 18)
		local detail = caption(choice, "Details", map.Details, 0, 0, UDim2.new(), 14, muted)
		View.fit(detail, 14)
		local selected = caption(choice, "Selected", "✓", 0, 0, UDim2.fromOffset(20, 22), 17, View.Gold)
		selected.Position = UDim2.new(1, -25, .5, -21)
		choice.Activated:Connect(function()
			if remote:GetAttribute("Host") == player.UserId then remote:FireServer("Mode", id) end
		end)
		table.insert(choices, {button = choice, name = name, detail = detail, seal = seal, border = border, check = selected})
	end
	local list = Instance.new("ScrollingFrame")
	list.Name = "Teams"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.Parent = panel
	local footer = View.frame(panel, "Footer", UDim2.new(1, -32, 0, 46), UDim2.new())
	footer.BackgroundTransparency = 1
	local start = button(footer, "StartMatch", 182, 46)
	start.Position = UDim2.fromScale(1, .5)
	start.BackgroundColor3 = View.Gold
	start.TextColor3 = View.Background
	start.Text = "Начать матч"
	start.Font = Enum.Font.GothamBold
	start.Activated:Connect(function() remote:FireServer("Start") end)
	local waiting = caption(footer, "Waiting", "", 0, 0, UDim2.fromScale(1, 1), 15, muted)
	waiting.TextXAlignment = Enum.TextXAlignment.Center

	local columns: {Frame} = {}
	local rows: {{name: TextLabel, control: TextButton, value: any}} = {}
	local rowHeight = 50
	local teamHeight = 36 + capacity * rowHeight
	for side, team in Config.Teams do
		local column = View.frame(list, team.Id, UDim2.new(), UDim2.new())
		column.BackgroundTransparency = 1
		table.insert(columns, column)
		local stripe = View.frame(column, "Accent", UDim2.new(1, 0, 0, 2), UDim2.new())
		stripe.BackgroundColor3 = team.Color
		caption(column, "TeamName", team.DisplayName, 8, 5, UDim2.new(1, -16, 0, 30), 16, team.Color)
		for n = 1, capacity do
			local slot = (side - 1) * capacity + n
			local cell = View.frame(column, "Slot" .. slot, UDim2.new(1, 0, 0, rowHeight - 4), UDim2.fromOffset(0, 36 + (n - 1) * rowHeight))
			cell.BackgroundColor3 = Color3.fromRGB(26, 37, 53)
			View.round(cell, 6)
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
		-- Keep the mode buttons and Start fixed. Only the team list scrolls,
		-- even on a short landscape phone with the Roblox bar above the panel.
		local touch = Input.PreferredInput == Enum.PreferredInput.Touch
		local compact = panel.AbsoluteSize.Y < 488
		local stacked = panel.AbsoluteSize.X < 560 and panel.AbsoluteSize.Y >= 360
		local showSeal = if stacked then panel.AbsoluteSize.X >= 300 else panel.AbsoluteSize.X >= 790
		local textLeft = if showSeal then 59 else 10
		local header = if compact then 36 else 52
		local cardHeight = if compact then 50 else 64
		local cardsHeight = if stacked then #choices * cardHeight + (#choices-1)*8 else cardHeight
		local top = header + cardsHeight + (if compact then 8 else 14)
		local bottom = if compact then 56 else 66
		title.TextSize = if compact then 19 else 24
		title.Size = UDim2.fromOffset(90, header)
		hostName.Size = UDim2.new(1, -210, 0, header)
		count.Size = UDim2.fromOffset(82, header)
		modes.Position = UDim2.fromOffset(16, header)
		modes.Size = UDim2.new(1, -32, 0, cardsHeight)
		for index, card in choices do
			card.button.Size = if stacked then UDim2.new(1, 0, 0, cardHeight) else UDim2.new(1/#choices, -8, 1, 0)
			card.button.Position = if stacked then UDim2.fromOffset(0, (index-1) * (cardHeight+8))
				else UDim2.new((index-1)/#choices, (index-1)*4, 0, 0)
			card.seal.Visible = showSeal
			card.name.Position = UDim2.new(0, textLeft, .5, -21)
			card.name.Size = UDim2.new(1, -textLeft - 29, 0, 23)
			card.detail.Position = UDim2.new(0, textLeft, .5, 2)
			card.detail.Size = UDim2.new(1, -textLeft - 10, 0, 18)
		end
		list.Position = UDim2.fromOffset(16, top)
		list.Size = UDim2.new(1, -32, 1, -top - bottom)
		footer.Position = UDim2.new(0, 16, 1, -bottom / 2 - 23)
		start.Size = if stacked then UDim2.fromScale(1, 1) else UDim2.fromOffset(182, 46)
		for _, row in rows do
			row.control.Size = UDim2.fromOffset(92, if touch then 44 else 40)
			row.name.TextSize = if touch then 13 else 15
		end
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
		local selected = remote:GetAttribute("Mode") or Battlefields.DefaultMode
		for _, card in choices do
			local current = selected == card.button.Name
			card.button.Interactable = owns and not current
			card.button.AutoButtonColor = owns and not current
			card.button.BackgroundColor3 = if current then Color3.fromRGB(51, 45, 38) else slate
			card.border.Enabled = current
			card.check.Visible = current
			card.name.TextColor3 = if current then View.Gold else View.Text
		end
		local arena=selected=="Arena"
		for side,column in columns do
			local heading=column:FindFirstChild("TeamName") :: TextLabel
			heading.Text=if arena then (if side==1 then "Каждый за себя  ·  30 уровень" else "Побеждает лучший по убийствам") else Config.Teams[side].DisplayName
			heading.TextColor3=if arena then View.Gold else Config.Teams[side].Color
			if not heading:FindFirstChildOfClass("UITextSizeConstraint") then View.fit(heading,16) end
			local accent=column:FindFirstChild("Accent") :: Frame
			accent.BackgroundColor3=heading.TextColor3
		end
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
		start.Interactable=not arena or occupied>=2
		start.Text=if arena and occupied<2 then "Нужно 2 игрока" else "Начать матч"
		start.BackgroundColor3=if start.Interactable then View.Gold else muted
		start.Visible = owns
		waiting.Visible = not owns
		waiting.Text = "Ждём старта матча"
	end
	local connections: {RBXScriptConnection} = {}
	local function update()
		gui.Enabled=remote:GetAttribute("Started")~=true
		if not gui.Enabled then return end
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
