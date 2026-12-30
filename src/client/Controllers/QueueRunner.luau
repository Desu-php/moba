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
local Sizes = require(RS.Shared.Config.MatchSizes)
local Timing = Sizes.Search

-- Recommend only a different, populated pool. A flexible player might be
-- counted in one of their own allowed pools, never offer that as a switch.
local function alternative(lobby: Instance, mode: any, size: number): (string?, number, number)
	local best,capacity,count=nil :: string?,0,0
	for _,name in {"Arena","SingleLane"} do
		for _,n in Sizes.Options[name] do
			if mode=="Any" or (mode==name and (size==0 or size==n)) then continue end
			local value=lobby:GetAttribute("Waiting"..name..n)
			if typeof(value)=="number" and value>0 and value<n and (capacity==0 or n-value<capacity-count
				or (n-value==capacity-count and value>count)) then
				best,capacity,count=name,n,value
			end
		end
	end
	return best,capacity,count
end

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
local function open(leave: RemoteEvent, gui: ScreenGui, lobby: Instance): () -> ()
	local hidden,offered,confirm,expand=false,0,false,false
	local stamp:number?=nil
	local pick:string?=nil
	local seats=0
	local background=panel(gui,"Backdrop",0,0,1,1,"0D1326")
	background.Size=UDim2.fromScale(1,1)
	local card=panel(background,"Run",0,0,960,576,"151F36")
	card.AnchorPoint,card.Position=Vector2.new(.5,.5),UDim2.fromScale(.5,.5)
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local title=label(card,12,9,524,36,25,"FFF4D7")
	local info=label(card,12,43,524,31,19,"8AEACA")
	for _,line in {title,info} do
		local cap=Instance.new("UITextSizeConstraint")
		cap.MaxTextSize,cap.Parent=line.TextSize,line
		line.TextScaled=true
	end
	local timer=label(card,548,15,157,54,30,"FFF4D7")
	local leaveButton=button(card,"Leave",742,5,208,74)
	local retryButton=button(card,"Retry",555,5,177,74)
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
	local sceneScale=Instance.new("UIScale",scene)
	local draw=View.new(scene)
	local score=label(card,20,100,216,40,22,"FFE082")
	score.TextScaled=true
	Instance.new("UITextSizeConstraint",score).MaxTextSize=22
	score.BackgroundTransparency,score.BackgroundColor3=.15,rgb("181C35")
	Instance.new("UICorner",score).CornerRadius=UDim.new(0,8)
	local hint=label(card,12,519,680,51,21,"FFF2CC")
	hint.TextScaled=true
	Instance.new("UITextSizeConstraint",hint).MaxTextSize=21
	local jumpArea=button(card,"Jump",0,84,960,432)
	local function choice(name:string, caption:string, x:number,y:number,w:number,h:number,base:string)
		local b=button(card,name,x,y,w,h)
		b.BackgroundTransparency,b.BackgroundColor3,b.BorderSizePixel=0,rgb(base),0
		b.TextColor3,b.Font,b.TextScaled=rgb("FFF3D5"),Enum.Font.GothamBold,true
		Instance.new("UITextSizeConstraint",b).MaxTextSize=24
		local padding=Instance.new("UIPadding",b)
		padding.PaddingLeft,padding.PaddingRight=UDim.new(0,10),UDim.new(0,10)
		Instance.new("UICorner",b).CornerRadius=UDim.new(0,12)
		b.Visible=false
		I18n.set(b,caption)
		return b
	end
	local toggle=choice("Toggle","Скрыть игру",704,520,246,52,"344663")
	local other=choice("Alternative","Сменить формат",114,166,732,80,"17695E")
	local all=choice("Expand","Расширить поиск",114,262,355,84,"375483")
	local bots=choice("Practice","Тренировка с ботами",491,262,355,84,"375483")
	local waitButton=choice("Wait","Продолжить поиск",114,362,732,84,"273B57")
	local team=choice("PracticeValley","Долина Завершения",114,262,355,84,"17695E")
	local solo=choice("PracticeArena","Арена шиноби",491,262,355,84,"17695E")
	local accept=choice("Both","Все форматы и обе стороны",114,262,732,84,"17695E")
	local note=label(card,75,96,810,62,26,"FFDA8A")
	note.TextScaled=true
	Instance.new("UITextSizeConstraint",note).MaxTextSize=26
	local group=label(card,14,493,676,70,24,"8AEACA")
	group.TextScaled=true
	Instance.new("UITextSizeConstraint",group).MaxTextSize=24
	-- The forest has a fixed world aspect ratio. Fit it into the space
	-- between the controls, reserving touch height before scaling scenery.
	local function resize()
		local area=background.AbsoluteSize
		local zoom=math.max(.1,math.min(area.X/960,area.Y/608,1.45))
		local h=math.clamp(math.floor(area.Y/zoom),608,1120)
		local finger=math.ceil(40/zoom)
		local rail=math.max(86,finger+6)
		local space=h-2*rail
		card.Size,scale.Scale=xy(960,h),zoom
		leaveButton.Position,leaveButton.Size=xy(742,3),xy(208,rail-6)
		retryButton.Position,retryButton.Size=xy(555,3),xy(177,rail-6)
		title.Position,title.Size=xy(12,4),xy(524,rail*.48)
		info.Position,info.Size=xy(12,rail*.5),xy(524,rail*.46)
		timer.Position=xy(548,(rail-54)/2)
		local ratio=math.min(2,space/216)
		local left,top=(960-ratio*480)/2,(h-ratio*216)/2
		sceneScale.Scale=ratio
		scene.Position,score.Position=xy(left,top),xy(left+10,top+10)
		jumpArea.Position,jumpArea.Size=xy(0,rail),xy(960,space)
		toggle.Position,toggle.Size=xy(704,h-rail+3),xy(246,rail-6)
		hint.Position,hint.Size=xy(10,h-rail+4),xy(680,rail-8)
		group.Position,group.Size=hint.Position,hint.Size
		local heading=math.min(space*.15,88)
		local row=(space-heading)/3
		note.Position,note.Size=xy(40,rail),xy(880,heading)
		local function place(b:TextButton, index:number)
			local height=math.min(row-4,math.max(84,finger))
			b.Size=xy(b.Size.X.Offset,height)
			b.Position=xy(b.Position.X.Offset,rail+heading+row*(index-.5)-height/2)
		end
		place(other,1)
		for _,b in {all,bots,solo,team,accept} do place(b,2) end
		place(waitButton,3)
	end
	resize()
	background:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	jumpArea.Selectable=false
	local state=Game.new()
	local elapsed, lastRefresh=0,-1
	local function jump()
		if not hidden then Game.jump(state) end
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
		local since=player:GetAttribute("QueueSince") :: number?
		if since~=stamp then stamp,hidden,offered,confirm,expand=since,false,0,false,false end
		local seconds=math.max(0, math.floor(workspace:GetServerTimeNow()-(since or workspace:GetServerTimeNow())))
		local total=(player:GetAttribute("PartyTotal") :: number?) or 1
		local ready=(player:GetAttribute("PartyReady") :: number?) or 0
		local single=total==1 and player:GetAttribute("PartyTotal")==nil
		local searching=status=="Searching"
		local canSwitch=searching and seconds>=Timing.Choices
		local amount=0
		pick,seats=nil,0
		if single and searching and seconds>=Timing.Alternatives then
			pick,seats,amount=alternative(lobby,mode,size)
		end
		local stage=if canSwitch then 2 elseif pick then 1 else 0
		if offered<stage then offered,hidden=stage,true end
		if not single then confirm=false end
		if not searching then confirm,expand=false,false end
		local choosing=hidden and searching
		local options=choosing and not confirm and not expand
		scene.Visible,score.Visible,hint.Visible,jumpArea.Visible=not hidden,not hidden,not hidden,not hidden
		toggle.Visible=searching
		I18n.set(toggle,if hidden then "Мини-игра" else "Скрыть игру")
		other.Visible=options and pick~=nil
		if other.Visible then
			local name=if pick=="SingleLane" then string.format("Долина · %d×%d",seats/2,seats/2) else "Арена".." · "..seats
			I18n.set(other,"Сменить формат".."   "..name.."   "..amount.."/"..seats..
				(if pick=="SingleLane" then "   ·   ".."Свободная сторона" else ""))
		end
		all.Visible=options and canSwitch and mode~="Any"
		bots.Visible=options and canSwitch and single
		all.Position=xy(if bots.Visible then 114 else 302,all.Position.Y.Offset)
		bots.Position=xy(if all.Visible then 491 else 302,bots.Position.Y.Offset)
		waitButton.Visible=choosing and (canSwitch or pick~=nil)
		team.Visible,solo.Visible=choosing and confirm,choosing and confirm
		accept.Visible=choosing and expand
		note.Visible=hidden
		group.Visible=hidden and total>1
		if total>1 then I18n.set(group,string.format("Пати · %d/%d",ready,total)) end
		I18n.set(note,if confirm then "Отменить поиск и начать тренировку без наград?" elseif expand then "Расширить поиск"
			elseif not searching then tostring(player:GetAttribute("QueueMessage") or "Подключение…")
			elseif player:GetAttribute("QueueMessage") then tostring(player:GetAttribute("QueueMessage"))
			else string.format("Найдено игроков · %d",count))
		leaveButton.Visible=Queue.canLeave(status)
		retryButton.Visible=status=="Retry"
		timer.Visible=not retryButton.Visible
		prompt=player:GetAttribute("QueueRetry") :: number?
		I18n.set(leaveButton, if retryButton.Visible then "Отменить" else "Покинуть")
		local minimum=math.max(2,math.ceil(total/2)*2)
		local format = if size==0 then
			(if total>8 or (mode=="SingleLane" and total>5) then "Выберите формат с большим числом мест"
			elseif mode=="Any" and total<=5 then "Любой режим".."  ·  "..minimum.."–10"
			elseif mode=="SingleLane" then "Долина".."  ·  "..(if total<5 then total.."×"..total.."–5×5" else "5×5")
			else "Арена".."  ·  "..(if minimum<8 then minimum.."–8" else "8"))
			elseif mode=="SingleLane" then string.format("Долина Завершения  ·  %d×%d",size/2,size/2)
			elseif mode=="Arena" then "Арена шиноби  ·  "..size..(if size<=4 then " игрока" else " игроков") else "Площадь Конохи"
		local side = player:GetAttribute("QueueSide")
		if mode=="SingleLane" and size>0 and not training and side then
			format = string.format("Долина · %d×%d · %s",size/2,size/2,if side=="Blue" then "Альянс" else "Акацуки")
		end
		if total>1 and searching then format..="   "..string.format("Пати · %d/%d",ready,total) end
		I18n.set(title, format)
		timer.Text=string.format("%02d:%02d",math.floor(seconds/60),seconds%60)
		I18n.set(info, if status=="Departing" then (if training then "Подготовка тренировки" else (if mode and size>0 then "Матч найден".." · ".."Подключение…" else "Переход на сервер…"))
			elseif status=="Gathering" then "Подключение к матчу  ·  "..count.."/"..(if training then 1 else size)
			elseif player:GetAttribute("QueueMessage") then tostring(player:GetAttribute("QueueMessage"))
			elseif size==0 then string.format("Найдено игроков · %d",count)
			else "Поиск игроков  ·  "..count.."/"..size)
		best=math.max(best,state.score)
		I18n.set(score, string.format("%03d   /   Рекорд %03d",state.score,best))
		local action=if Input.PreferredInput==Enum.PreferredInput.Touch then "Коснись леса" elseif Input.PreferredInput==Enum.PreferredInput.Gamepad then "Нажми A" else "Пробел или клик"
		I18n.set(hint, if state.failed then action.."  ·  Ещё попытка" else action.."  ·  Перепрыгивай с дерева на дерево и избегай сюрикенов")
	end
	local function request(action: string, name: string?, n: number)
		local remote=lobby:FindFirstChild("QuickPlay")
		if name and remote and remote:IsA("RemoteEvent") and player:GetAttribute("QueueStatus")=="Searching" then
			remote:FireServer(action,name,n,stamp)
		end
	end
	toggle.Activated:Connect(function() hidden,confirm,expand=not hidden,false,false;refresh() end)
	other.Activated:Connect(function() if other.Visible then request("Alternative",pick,seats) end end)
	bots.Activated:Connect(function() if bots.Visible then confirm=true;refresh() end end)
	all.Activated:Connect(function() if all.Visible then expand=true;refresh() end end)
	accept.Activated:Connect(function() if accept.Visible then request("Expand","Any",0) end end)
	solo.Activated:Connect(function() if solo.Visible then request("Practice","Arena",0) end end)
	team.Activated:Connect(function() if team.Visible then request("Practice","SingleLane",0) end end)
	waitButton.Activated:Connect(function()
		if not confirm and not expand then hidden=false end
		confirm,expand=false,false
		refresh()
	end)
	refresh()
	draw(state,0)
	local previousStatus=player:GetAttribute("QueueStatus")
	local loop=Run.RenderStepped:Connect(function(dt)
		elapsed+=dt
		if not hidden then
			Game.step(state,dt)
			draw(state,elapsed)
		end
		if elapsed-lastRefresh>=Timing.Refresh or player:GetAttribute("QueueStatus")~=previousStatus then
			lastRefresh,previousStatus=elapsed,player:GetAttribute("QueueStatus")
			refresh()
		end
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
	local lobby=folder:WaitForChild("HostLobby")
	local leave=lobby:WaitForChild("Leave") :: RemoteEvent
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
			close=open(leave,gui,lobby)
		end
	end
	player:GetAttributeChangedSignal("InVillage"):Connect(sync)
	player:GetAttributeChangedSignal("QueueStatus"):Connect(sync)
	sync()
end
return Runner
