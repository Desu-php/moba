--!strict
local I18n = require(script.Parent.Parent.Localization)
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local Teleport = game:GetService("TeleportService")
local RS = game:GetService("ReplicatedStorage")
local Game = require(RS.Shared.Game.TreeRun)
local Queue = require(RS.Shared.Game.VillageQueue)
local View = require(script.Parent.TreeRunView)
local player = Players.LocalPlayer
local xy = UDim2.fromOffset
local rgb = Color3.fromHex
local Runner = {}

local function panel(parent: Instance,name: string,x: number,y: number,w: number,h: number,c: string): Frame
	local f = Instance.new("Frame")
	f.Name,f.Position,f.Size = name,xy(x,y),xy(w,h)
	f.BackgroundColor3,f.BorderSizePixel = rgb(c),0
	f.Parent = parent
	return f
end

local function label(parent: Instance, x: number,y: number,w: number,h: number,font: number,c: string): TextLabel
	local l = Instance.new("TextLabel")
	l.Text,l.TextColor3,l.TextSize = "",rgb(c),font
	l.Font = Enum.Font.GothamBold
	l.BackgroundTransparency = 1
	l.Position,l.Size,l.Parent = xy(x,y),xy(w,h),parent
	return l
end

local function button(parent: Instance,name: string,x: number,y: number,w: number,h: number): TextButton
	local b=Instance.new("TextButton")
	b.Name,b.Text,b.BackgroundTransparency = name,"",1
	b.Position,b.Size,b.Parent = xy(x,y),xy(w,h),parent
	return b
end

local best = 0
local function open(leave: RemoteEvent, gui: ScreenGui): () -> ()
	local background=panel(gui,"Backdrop",0,0,1,1,"0D1326")
	background.Size=UDim2.fromScale(1,1)
	local card=panel(background,"Run",0,0,960,576,"151F36")
	card.AnchorPoint,card.Position=Vector2.new(.5,.5),UDim2.fromScale(.5,.5)
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local function resize()
		local area = background.AbsoluteSize
		scale.Scale = math.max(.1,math.min(area.X/960,area.Y/576))
	end
	resize()
	background:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	local title=label(card,0,9,555,36,25,"FFF4D7")
	local info=label(card,0,43,555,31,19,"8AEACA")
	for _,line in {title,info} do
		local cap=Instance.new("UITextSizeConstraint")
		cap.MaxTextSize,cap.Parent=line.TextSize,line
		line.TextScaled=true
	end
	local timer=label(card,548,15,150,54,30,"FFF4D7")
	local leaveButton=button(card,"Leave",742,9,208,66)
	local retryButton=button(card,"Retry",564,9,168,66)
	for _, control in {leaveButton,retryButton} do
		control.BackgroundTransparency=0
		control.BackgroundColor3=rgb(if control==retryButton then "17695E" else "A8373E")
		control.TextColor3,control.Font,control.TextScaled=rgb("FFF3D5"),Enum.Font.GothamBold,true
		local cap=Instance.new("UITextSizeConstraint")
		cap.MaxTextSize,cap.Parent=23,control
		Instance.new("UICorner",control).CornerRadius=UDim.new(0,12)
	end
	I18n.set(retryButton, "Повторить")
	local prompt: number? = nil
	local scene=panel(card,"Forest",0,84,480,216,"3A4270")
	Instance.new("UIScale",scene).Scale=2
	local draw=View.new(scene)
	local score=label(card,20,100,216,40,22,"FFE082")
	score.BackgroundTransparency,score.BackgroundColor3=.15,rgb("181C35")
	Instance.new("UICorner",score).CornerRadius=UDim.new(0,8)
	local hint=label(card,10,518,940,54,21,"FFF2CC")
	local jumpArea=button(card,"Jump",0,84,960,492)
	jumpArea.Selectable=false
	local state=Game.new()
	local elapsed, lastRefresh=0,-1
	local function jump()
		Game.jump(state)
	end
	jumpArea.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then jump() end
	end)
	local function cancel()
		if not leaveButton.Visible then return end
		if retryButton.Visible then leave:FireServer("Cancel",prompt) else leave:FireServer() end
	end
	leaveButton.Activated:Connect(cancel)
	retryButton.Activated:Connect(function()
		if retryButton.Visible then leave:FireServer("Retry",prompt) end
	end)
	local key=Input.InputBegan:Connect(function(input,processed)
		if processed or Input:GetFocusedTextBox() then return end
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then jump()
		elseif input.KeyCode == Enum.KeyCode.ButtonB then cancel() end
	end)
	local function refresh()
		local mode = player:GetAttribute("QueueMode")
		local count = (player:GetAttribute("QueueCount") :: number?) or 1
		local size = (player:GetAttribute("QueueSize") :: number?) or 2
		local status = player:GetAttribute("QueueStatus")
		local training = player:GetAttribute("QueueTraining")
		local seconds=math.max(0, math.floor(workspace:GetServerTimeNow()-((player:GetAttribute("QueueSince") :: number?) or workspace:GetServerTimeNow())))
		leaveButton.Visible=Queue.canLeave(status)
		retryButton.Visible=status=="Retry"
		timer.Visible=not retryButton.Visible
		prompt=player:GetAttribute("QueueRetry") :: number?
		I18n.set(leaveButton, if retryButton.Visible then "Отменить" else "Покинуть")
		local format = if mode=="SingleLane" then string.format("Долина Завершения  ·  %d×%d",size/2,size/2)
			elseif mode=="Arena" then "Арена шиноби  ·  "..size..(if size<=4 then " игрока" else " игроков") else "Площадь Конохи"
		local side = player:GetAttribute("QueueSide")
		if mode=="SingleLane" and not training and side then
			format = string.format("Долина · %d×%d · %s",size/2,size/2,if side=="Blue" then "Альянс" else "Акацуки")
		end
		I18n.set(title, format)
		timer.Text=string.format("%02d:%02d",math.floor(seconds/60),seconds%60)
		I18n.set(info, if status=="Departing" then (if training then "Подготовка тренировки" else "Переход на сервер…")
			elseif status=="Gathering" then "Подключение к матчу  ·  "..count.."/"..(if training then 1 else size)
			elseif player:GetAttribute("QueueMessage") then tostring(player:GetAttribute("QueueMessage"))
			else "Поиск игроков  ·  "..count.."/"..size)
		best=math.max(best,state.score)
		I18n.set(score, string.format("%03d   /   Рекорд %03d",state.score,best))
		local action=if Input.PreferredInput==Enum.PreferredInput.Touch then "Коснись леса" elseif Input.PreferredInput==Enum.PreferredInput.Gamepad then "Нажми A" else "Пробел или клик"
		I18n.set(hint, if state.failed then action.."  ·  Ещё попытка" else action.."  ·  Перепрыгивай с дерева на дерево и избегай сюрикенов")
	end
	refresh()
	draw(state,0)
	local loop=Run.RenderStepped:Connect(function(dt)
		elapsed+=dt
		Game.step(state,dt)
		draw(state,elapsed)
		if elapsed-lastRefresh>=.1 then lastRefresh=elapsed; refresh() end
	end)
	return function()
		loop:Disconnect()
		key:Disconnect()
		gui:Destroy()
	end
end

function Runner.Start()
	local folder=RS:WaitForChild("SurvivalState")
	if not folder:GetAttribute("HeroSelectionRequired") then return end
	local leave=folder:WaitForChild("HostLobby"):WaitForChild("Leave") :: RemoteEvent
	local playerGui=player:WaitForChild("PlayerGui")
	local close: (() -> ())? = nil
	if not Run:IsStudio() then
		-- Teleport screens cannot execute game scripts. Keep the same artwork
		-- in transit with no inert controls or stale queue count.
		local loading = Instance.new("ScreenGui")
		loading.Name,loading.ScreenInsets = "LoadingForest",Enum.ScreenInsets.None
		local sky=panel(loading,"Dusk",0,0,0,0,"131C35")
		sky.Size=UDim2.fromScale(1,1)
		local image=panel(sky,"Trees",0,0,480,216,"162540")
		image.AnchorPoint,image.Position=Vector2.new(.5,.5),UDim2.fromScale(.5,.5)
		local resize=Instance.new("UIScale",image)
		local camera=workspace.CurrentCamera
		if camera then resize.Scale=math.max(camera.ViewportSize.X/480,camera.ViewportSize.Y/216) end
		View.new(image)(Game.new(),0)
		local message=label(sky,0,0,0,0,22,"FFF4DB")
		message.AnchorPoint,message.Position=Vector2.new(.5,.5),UDim2.fromScale(.5,.82)
		message.Size,message.BackgroundTransparency,message.BackgroundColor3=UDim2.new(1,0,0,60),.15,rgb("121B30")
		I18n.set(message, "Переход на сервер…")
		-- Current SetTeleportGui accepts Instance, including a ScreenGui.
		-- The offline engine definitions still narrow the argument to GuiObject.
		local install = Teleport.SetTeleportGui :: (TeleportService, Instance) -> ()
		install(Teleport,loading)
	end
	local function sync()
		local status=player:GetAttribute("QueueStatus")
		if not player:GetAttribute("InVillage") or not status or status=="Busy" then
			if close then close();close=nil end
		elseif not close then
			local gui=Instance.new("ScreenGui")
			gui.Name,gui.ResetOnSpawn,gui.DisplayOrder="QueueRunner",false,55
			gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets
			gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
			gui.Parent=playerGui
			close=open(leave,gui)
		end
	end
	player:GetAttributeChangedSignal("InVillage"):Connect(sync)
	player:GetAttributeChangedSignal("QueueStatus"):Connect(sync)
	sync()
end
return Runner
