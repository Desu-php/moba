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
panel.Size = UDim2.new(.96, 0, 0, 325)
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(740, 325)
limit.Parent = panel
panel.AnchorPoint = Vector2.new(.5, .5)
panel.Position = UDim2.fromScale(.5, .36)
panel.BackgroundColor3 = Color3.fromRGB(18, 24, 32)
panel.BackgroundTransparency = .1
panel.TextColor3 = Color3.fromRGB(231, 239, 251)
panel.Font = Enum.Font.Code
panel.TextSize = 14
panel.TextWrapped = true
panel.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")

local Stats=game:GetService("Stats")
local motion=require(script.Parent.Controllers.NpcMotion)
local fps,frames,start=0,0,os.clock()
local history: {string} = {}
local previous: Vector2? = nil
local received, frameAt, peak = os.clock(), os.clock(), 0
local current = "Ожидание обновлений"
local function draw()
	if not gui.Enabled then return end
	local lines={("F7   %s   v%d   ·   время в мс"):format(tostring(player:GetAttribute("HeroId") or ""),game.PlaceVersion)}
	local function row(key: string, format: string)
		local value=state:GetAttribute(key)
		if typeof(value)=="Vector3" then table.insert(lines,format:format(value.X,value.Y,value.Z)) end
	end
	local ok,ping=pcall(function() return (Stats :: any).Network.ServerStatsItem["Data Ping"]:GetValue() end)
	table.insert(lines,("FPS %.0f   Ping %.0f   Data %s   ↓ %.1f ↑ %.1f Кбит/с   клиент %.0f МБ"):format(fps,player:GetNetworkPing()*1000,if ok and typeof(ping)=="number" then string.format("%.0f",ping) else "—",Stats.DataReceiveKbps,Stats.DataSendKbps,Stats:GetTotalMemoryUsageMb()))
	row("ServerFrame","Сервер · Heartbeat dt %.2f   p95 %.2f   p99 %.2f")
	row("ServerJobs","Работа сервера %.2f   p95 %.2f   p99 %.2f")
	row("ServerCosts","Пики · AI %.2f   бой %.2f   призывы %.2f")
	row("ServerUnits","NPC %.0f   из них клонов %.0f   создано объектов NPC %.0f/с")
	row("ServerMemory","Сервер %.0f МБ   %.0f объектов   пик dt %.1f")
	row("ServerTraffic","Remote %.0f/с   NPC %.0f Б/с   макс. пакет NPC %.0f Б")
	if motion.received>0 then
		table.insert(lines,("NPC · интервал %.0f   возраст %.0f   пакет %d Б   отброшено %d"):format(motion.gap,motion.age,motion.bytes,motion.stale))
	end
	table.insert(lines,"Время    Кадр   Сервер   Отправка   Приём   Пинг")
	table.insert(lines,current)
	table.insert(lines,"Последние паузы · рост интервала приёма может указывать на очередь")
	panel.Text=table.concat(lines,"\n").."\n"..table.concat(history,"\n")
end
Input.InputBegan:Connect(function(key)
	-- Studio also handles function keys. This read-only overlay never consumes the key.
	if key.KeyCode ~= Enum.KeyCode.F7 or Input:GetFocusedTextBox() or game:GetService("GuiService").MenuIsOpen then return end
	gui.Enabled = not gui.Enabled
	draw()
end)
Run.PreRender:Connect(function()
	local now = os.clock()
	frames+=1
	if now-start>=.5 then fps=frames/(now-start);frames=0;start=now end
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
	local seconds = math.max(0, math.floor(workspace:GetServerTimeNow() - ((state:GetAttribute("StartedAt") or 0) :: number)))
	current = string.format("%02d:%02d %7.0f %7.0f %10.0f %7.0f %6.0f", math.floor(seconds/60), seconds%60,
		frame*1000, stamp.Y*1000, sent*1000, gap*1000, player:GetNetworkPing()*1000)
	if frame >= .25 or stamp.Y >= .25 or gap >= interval*2 or sent >= interval*2 then
		table.insert(history, 1, current)
		if #history > 5 then table.remove(history) end
	end
	draw()
end)
