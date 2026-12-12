--!strict
-- Keep only five recent pauses in local memory. Nothing is sent back to the server.
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Run = game:GetService("RunService")
if workspace:GetAttribute("CombatOnlyTest") then return end
local player = Players.LocalPlayer
local state = game.ReplicatedStorage:WaitForChild("SurvivalState")
local interval = require(game.ReplicatedStorage.Shared.Config.GameModeConfig).SnapshotInterval
local gui = Instance.new("ScreenGui")
gui.Name = "MatchTiming"
gui.ResetOnSpawn = false
gui.DisplayOrder = 90
gui.Enabled = false
local panel = Instance.new("TextLabel")
panel.Size = UDim2.new(.96, 0, 0, 180)
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(580, 180)
limit.Parent = panel
panel.AnchorPoint = Vector2.new(.5, .5)
panel.Position = UDim2.fromScale(.5, .36)
panel.BackgroundColor3 = Color3.fromRGB(18, 24, 32)
panel.BackgroundTransparency = .1
panel.TextColor3 = Color3.fromRGB(231, 239, 251)
panel.Font = Enum.Font.Code
panel.TextSize = 15
panel.TextWrapped = true
panel.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")

local history: {string} = {}
local previous: Vector2? = nil
local received, frameAt, peak = os.clock(), os.clock(), 0
local current = "Ожидание обновлений"
local function draw()
	if not gui.Enabled then return end
	panel.Text = ("F7   %s   v%d   ·   все значения в мс\n"):format(tostring(player:GetAttribute("HeroId") or ""), game.PlaceVersion)
		.. "Время    Кадр   Сервер   Отправка   Приём   Пинг\n"
		.. current .. "\nПоследние паузы\n" .. table.concat(history, "\n")
end
Input.InputBegan:Connect(function(key)
	-- Studio also handles function keys. This read-only overlay never consumes the key.
	if key.KeyCode ~= Enum.KeyCode.F7 or Input:GetFocusedTextBox() or game.GuiService.MenuIsOpen then return end
	gui.Enabled = not gui.Enabled
	draw()
end)
Run.PreRender:Connect(function()
	local now = os.clock()
	peak = math.max(peak, now - frameAt)
	frameAt = now
end)
local function reset()
	previous = nil
	table.clear(history)
	current = "Ожидание обновлений"
	draw()
end
state:GetAttributeChangedSignal("RoundId"):Connect(reset)
state:GetAttributeChangedSignal("Phase"):Connect(function()
	if state:GetAttribute("Phase") == "InProgress" then reset() end
end)
state:GetAttributeChangedSignal("MatchTiming"):Connect(function()
	if state:GetAttribute("Phase") ~= "InProgress" then return end
	local stamp = state:GetAttribute("MatchTiming")
	if typeof(stamp) ~= "Vector2" then return end
	local now = os.clock()
	local last, gap = previous, now - received
	local frame = math.max(peak, now - frameAt)
	previous, received, peak = stamp, now, 0
	if not last or stamp.X <= last.X then return end
	local sent = stamp.X - last.X
	local seconds = math.max(0, math.floor(workspace:GetServerTimeNow() - (state:GetAttribute("StartedAt") or 0)))
	current = string.format("%02d:%02d %7.0f %7.0f %10.0f %7.0f %6.0f", math.floor(seconds/60), seconds%60,
		frame*1000, stamp.Y*1000, sent*1000, gap*1000, player:GetNetworkPing()*1000)
	if frame >= .25 or stamp.Y >= .25 or gap >= interval*2 or sent >= interval*2 then
		table.insert(history, 1, current)
		if #history > 5 then table.remove(history) end
	end
	draw()
end)
