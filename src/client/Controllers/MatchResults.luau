--!strict
local I18n = require(script.Parent.Parent.Localization)
-- One results screen per client. The server owns the frozen roster, final
-- outcome, eligible voters and deadline, including after individual exits.
local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local Tween = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local View = require(script.Parent.MobaHUDView)
local Account = require(script.Parent.AccountView)
local Heroes = require(game.ReplicatedStorage.Shared.Config.HeroConfig).Heroes
local Portraits = require(script.Parent.DraftPortraits)
local me = Players.LocalPlayer
local gold = View.Gold
local muted = Color3.fromRGB(163,186,205)
local green = Color3.fromRGB(135,229,180)
local red = Color3.fromRGB(254,149,130)
local blue = Color3.fromRGB(127,192,255)
local xy = UDim2.fromOffset
local UI = {observe=function(_key:string,_value:any?,_epoch:any?) end}

local function text(parent:Instance,id:string,x:number,y:number,w:number,h:number,size:number,color:Color3):TextLabel
	local label = View.label(parent,id,xy(w,h),xy(x,y),size)
	label.TextColor3,label.Font = color,Enum.Font.GothamBold
	View.fit(label,size)
	return label
end

-- Keep the existing Arena podium and eight distinctions alongside the common scoreboard.
local function podium(parent:Frame,row:any,rank:number,compact:boolean)
 local w=if compact then 174 else 154
 local x=if compact then ({183,2,364})[rank] else ({192,26,358})[rank]
 local y=if compact then ({1,6,10})[rank] else ({0,22,34})[rank]
 local height=if compact then 82 else 181
 local color=({gold,muted,Color3.fromRGB(202,141,99)})[rank]
 local col=View.frame(parent,"Rank"..rank,xy(w,height-y),UDim2.fromOffset(x,y))
 col.BackgroundColor3=View.Card
 View.round(col,9);View.rim(col,color,1)
 local size=if compact then 54 else 94
 local portrait=View.frame(col,"Portrait",xy(size,size),if compact then xy(5,9) else xy(30,4))
 portrait.BackgroundTransparency=1;portrait.ClipsDescendants=true
 local p=Players:GetPlayerByUserId(row.id)
 local m=p and p.Character
 if m and m:FindFirstChild("UpperTorso") and m:FindFirstChild("Head") and m:FindFirstChild("HumanoidRootPart") then
  local viewport=Instance.new("ViewportFrame",portrait)
  viewport.Size=UDim2.fromScale(1,1);viewport.BackgroundTransparency=1
  viewport.Ambient=Color3.fromRGB(215,214,213)
  local camera=Instance.new("Camera",viewport)
  camera.CFrame=CFrame.lookAt(Vector3.new(0,1,-7),Vector3.new(0,.75,0))
  camera.FieldOfView=40
  viewport.CurrentCamera=camera
  local pivot=(m:FindFirstChild("HumanoidRootPart") :: BasePart).CFrame
  local pose=CFrame.Angles(0,({.1,-.4,.4})[rank],0)
  local arm=if rank==3 then "Left" else "Right"
  local shoulder=m:FindFirstChild(arm.."UpperArm") :: BasePart?
  local joint=if shoulder then pivot:PointToObjectSpace(shoulder.Position)+Vector3.yAxis*.42 else Vector3.zero
  for _,src in m:GetDescendants() do
   if src:IsA("BasePart") and src.Archivable and src.Transparency<1 and (src.Position-pivot.Position).Magnitude<6 then
    local copy=src:Clone()
    for _,child in copy:GetChildren() do
     if not child:IsA("DataModelMesh") and not child:IsA("Decal") and not child:IsA("SurfaceAppearance") then child:Destroy() end
    end
    copy.Anchored=true;copy.LocalTransparencyModifier=0
    local localCF=pivot:ToObjectSpace(src.CFrame)
    if src.Name:sub(1,#arm)==arm and (src.Name:find("Arm") or src.Name:find("Hand")) then
     localCF=CFrame.new(joint)*CFrame.Angles(({2.65,1.25,.7})[rank],0,if rank==3 then -.65 else .45)*CFrame.new(-joint)*localCF
    end
    copy.CFrame=pose*localCF;copy.Parent=viewport
   end
  end
 else
  Portraits.draw(portrait,row.hero)
 end
 local labelX=if compact then 63 else 5
 I18n.set(text(col,"Name",labelX,if compact then 13 else 101,w-labelX-5,22,16,color), rank.."  "..(if row.bot then row.name else "{player}"), row.name)
 text(col,"Score",labelX,if compact then 39 else 123,w-labelX-5,20,14,View.Text).Text=row.k.."  /  "..row.d.."  /  "..row.a
 col.Position=UDim2.fromOffset(x,y+38)
 Tween:Create(col,TweenInfo.new(.45,Enum.EasingStyle.Back,Enum.EasingDirection.Out,0,false,.1*(3-rank)),{Position=UDim2.fromOffset(x,y)}):Play()
end
local function awards(winners:Frame,list:{any},compact:boolean)
  for i=1,math.min(3,#list) do
   if not list[i].departed then podium(winners,list[i],i,compact) end
  end
  for i,pair in {{"Бог шиноби","k"},{"Разрушитель","damage"},{"Неудержимый","best"},{"Охотник","hunts"},{"Несокрушимый","absorbed"},{"Коллекционер","collected"},{"Хранитель легенды","guardTime"},{"Охотник за сокровищами","treasure"}} do
   local best=nil
   for _,row in list do if (row[pair[2]] or 0) > 0 and (not best or row[pair[2]] > best[pair[2]]) then best=row end end
   local label=text(winners,"Award",5+270*((i-1)%2),(if compact then 88 else 186)+31*math.floor((i-1)/2),260,30,14,if best then View.Text else muted)
   I18n.set(label, pair[1].."  ·  "..(if best then (if best.bot then best.name else "{player}").."  "..(if pair[2]=="guardTime" then string.format("%.1f с",best.guardTime) else tostring(math.floor(best[pair[2]]))) else "—"), if best then best.name else nil)
  end
 end


local function scroll(parent:Frame,name:string):ScrollingFrame
	local area = Instance.new("ScrollingFrame")
	area.Name,area.ScrollingDirection = name,Enum.ScrollingDirection.Y
	area.BackgroundTransparency,area.BorderSizePixel = 1,0
	area.ScrollBarThickness,area.ScrollBarImageColor3 = 4,View.Brass
	area.Parent = parent
	return area
end

local function number(obj:Instance,key:string):number
	local value = obj:GetAttribute(key)
	return if typeof(value)=="number" then math.floor(value) else 0
end

local function stats(row:Instance):string
	return string.format("%d / %d / %d",number(row,"Kills"),number(row,"Deaths"),number(row,"Assists"))
end

local function drawRows(board:ScrollingFrame, rows:{Instance}, width:number, narrow:boolean, arena:boolean)
	board:ClearAllChildren()
	local columns: {number} = if narrow then {.1,.34,.28,.28} else {.08,.25,.18,.17,.14,.08,.10}
	local headers = {if arena then "№" else "Сторона","Игрок","Герой","У / С / П","Урон","Ур.","Золото"}
	if narrow then headers={"№","Игрок","У / С / П","Урон"} end
	local function row(index:number, cells:{string}, tint:Color3, own:boolean, playerName:string?)
		local strip = View.frame(board,"Row"..index,xy(width-6,28),xy(0,index*30))
		strip.BackgroundColor3 = if own then View.Ink:Lerp(gold,.23) else View.Card
		strip.BackgroundTransparency = if index%2==0 and not own then .45 else 0
		local at = 0
		for i,portion in columns do
			local w = (width-6)*portion
			local label = text(strip,"Cell"..i,at+3,3,w-6,22,if index==0 then 13 else 16,
				if own then gold elseif i==1 or index==0 then tint else View.Text)
			I18n.set(label, cells[i], if i==2 then playerName else nil)
			if i==2 then label.TextXAlignment=Enum.TextXAlignment.Left end
			at+=w
		end
	end
	row(0,headers,muted,false)
	for i,entry in rows do
		local own = number(entry,"UserId")==me.UserId
		local team = entry:GetAttribute("TeamId")
		local tint = if arena then gold elseif team=="Blue" then blue else red
		local hero = Heroes[tostring(entry:GetAttribute("HeroId"))]
		local display = tostring(entry:GetAttribute("Name") or "—")
		local name = if entry:GetAttribute("Bot") then display else "{player}"
		if entry:GetAttribute("Departed") then name ..= " · вышел" end
		local tag = if arena then tostring(entry:GetAttribute("Rank") or i)
			elseif narrow then "◆" elseif team=="Blue" then "Альянс" else "Акацуки"
		local damage = tostring(number(entry,"Damage"))
		row(i,if narrow then {tag,name,stats(entry),damage} else {
			tag,name,if hero then string.split(hero.Name," · ")[1] else "—",stats(entry),damage,
			tostring(number(entry,"Level")),if arena then "—" else tostring(number(entry,"Gold"))
		},tint,own,display)
	end
	board.CanvasSize=xy(0,(#rows+1)*30)
end

function UI.mount(state:Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name,gui.DisplayOrder,gui.ResetOnSpawn,gui.Enabled = "MatchResults",35,false,false
	gui.ScreenInsets,gui.ZIndexBehavior = Enum.ScreenInsets.CoreUISafeInsets,Enum.ZIndexBehavior.Sibling
	gui.Parent = me:WaitForChild("PlayerGui")
	local shade = View.frame(gui,"Shade",UDim2.fromScale(1,1),UDim2.new())
	shade.Active,shade.BackgroundColor3,shade.BackgroundTransparency = true,View.Ink,.26
	local panel = View.frame(shade,"Results",xy(720,520),UDim2.fromScale(.5,.5))
	panel.AnchorPoint,panel.BackgroundColor3 = Vector2.new(.5,.5),View.Ink
	View.round(panel,12)
	local trim = View.rim(panel,gold,1.5)
	local zoom = Instance.new("UIScale",panel)
	local title = text(panel,"ResultText",16,8,235,32,26,gold)
	title.TextXAlignment=Enum.TextXAlignment.Left
	local timer = text(panel,"Countdown",0,9,184,30,16,muted)
	timer.TextXAlignment=Enum.TextXAlignment.Right
	local detail = text(panel,"Detail",16,41,0,20,15,muted)
	detail.TextXAlignment=Enum.TextXAlignment.Left
	local summary = text(panel,"Contribution",16,65,0,28,17,gold)
	summary.TextXAlignment=Enum.TextXAlignment.Left
	local board = scroll(panel,"Table")
	local podiumView = scroll(panel,"Podium")
	local rewards = scroll(panel,"Rewards")
	local winners = View.frame(podiumView,"Winners",xy(540,312),UDim2.fromScale(.5,0))
	winners.AnchorPoint,winners.BackgroundTransparency = Vector2.new(.5,0),1
	local resize = Instance.new("UIScale",winners)
	local message = text(panel,"Reason",16,97,0,80,20,View.Text)
	message.TextWrapped = true
	local footer = text(panel,"Votes",16,0,0,25,15,muted)
	local function button(name:string,caption:string):TextButton
		local b = Instance.new("TextButton")
		I18n.set(b, caption)
		b.Name,b.Font,b.TextScaled = name,Enum.Font.GothamBold,true
		b.TextColor3,b.BackgroundColor3,b.BorderSizePixel = View.Text,View.Card,0
		Instance.new("UITextSizeConstraint",b).MaxTextSize=17
		local padding = Instance.new("UIPadding",b)
		padding.PaddingLeft,padding.PaddingRight=UDim.new(0,6),UDim.new(0,6)
		View.round(b,7)
		b.Parent=panel
		return b
	end
	local toggle = button("Toggle","Таблица")
	local progress = button("Progress","Прогресс")
	local replay = button("Replay","Ещё матч")
	local mode = button("ChangeMode","Сменить режим")
	local quick = button("Quick","Быстрый бой")
	local again = button("Search","Тот же поиск")
	quick.BackgroundColor3,quick.TextColor3=gold,View.Ink
	local village = button("Village","В деревню")
	local shown:number? = nil
	local showPodium = false
	local expanded = false
	local receiptData:any = nil
	local receiptWidth = 0
	local nextAction = 0
	local function send(action:string)
		if not shown or state:GetAttribute("Phase")~="Finished" or state:GetAttribute("RoundId")~=shown
			or me:GetAttribute("InVillage") or os.clock()<nextAction then return end
		local remote=state:FindFirstChild("ArenaReturn")
		if remote and remote:IsA("RemoteEvent") then
			nextAction=os.clock()+.25
			remote:FireServer(action,shown)
		end
	end
	replay.Activated:Connect(function()
		if not replay.Active then return end
		local reason = state:GetAttribute("FinishReason")
		send(if reason=="Cancelled" or reason=="Empty" then (if workspace:GetAttribute("TrainingSize") then "Quick" else "Search") else "Replay")
	end)
	mode.Activated:Connect(function() if mode.Visible then send("ChangeMode") end end)
	quick.Activated:Connect(function() if quick.Visible then send("Quick") end end)
	again.Activated:Connect(function() if again.Visible then send("Search") end end)
	village.Activated:Connect(function() send("Village") end)
	local function switch()
		rewards.Visible = expanded and progress.Visible
		podiumView.Visible = toggle.Visible and showPodium and not rewards.Visible
		board.Visible = not podiumView.Visible and not message.Visible and not rewards.Visible
		I18n.set(toggle, if showPodium and not rewards.Visible then "Таблица" else "Пьедестал")
	end
	toggle.Activated:Connect(function()
		showPodium,expanded=expanded or not showPodium,false
		switch()
	end)
	progress.Activated:Connect(function()
		if not shown or not progress.Active then return end
		expanded=not expanded
		rewards.CanvasPosition=Vector2.zero
		switch()
	end)
	local lastBoard = ""
	local lastStandings = ""
	return function(active:boolean, now:number)
		local epoch = state:GetAttribute("RoundId")
		if shown and (not active or shown~=epoch) then
			board:ClearAllChildren()
			winners:ClearAllChildren()
			rewards:ClearAllChildren()
			receiptData,expanded=nil,false
			lastBoard,lastStandings="",""
			shown=nil
		end
		if not active or typeof(epoch)~="number" then gui.Enabled=false;return end
		local results = state:FindFirstChild("Results")
		if not results or results:GetAttribute("RoundId")~=epoch or not state:GetAttribute("ResultsEnds")
			or not state:GetAttribute("FinishReason") then gui.Enabled=false;return end
		local rows = results:GetChildren()
		if #rows~=results:GetAttribute("Count") then gui.Enabled=false;return end
		local arena = state:GetAttribute("MatchMode")=="Arena"
		local reason = state:GetAttribute("FinishReason")
		local cancelled = reason=="Cancelled" or reason=="Empty"
		local training = workspace:GetAttribute("TrainingSize")~=nil
		local paused = state:GetAttribute("RewardsPaused")==true
		local showProgress = not cancelled and not training and (arena or state:GetAttribute("MatchMode")=="SingleLane")
		local extra = if showProgress then 48 else 0
		if not shown then
			shown,showPodium,nextAction=epoch,arena and not cancelled,0
			board.CanvasPosition,podiumView.CanvasPosition=Vector2.zero,Vector2.zero
		end
		-- A disabled ScreenGui can still report the desktop dimensions on the
		-- first mobile frame. Fit the actual viewport before revealing controls.
		local size=gui.AbsoluteSize
		local camera=workspace.CurrentCamera
		if camera then
			local top,bottom=GuiService:GetGuiInset()
			local viewport=camera.ViewportSize
			size=Vector2.new(math.min(size.X,viewport.X-top.X-bottom.X),
				math.min(size.Y,viewport.Y-top.Y-bottom.Y))
		end
		local narrow = size.X<540
		local width = if narrow then 386 else 724
		zoom.Scale=math.max(.15,math.min(1,(size.X-16)/width,(size.Y-12)/(282+extra)))
		local fullHeight=if cancelled then 316 elseif arena then 528 else math.max(if showProgress then 404 else 298,198+(#rows+1)*30)
		local height=math.clamp(math.floor((size.Y-12)/zoom.Scale),282+extra,fullHeight+extra)
		panel.Size=xy(width,height)
		local body=width-32
		title.Size=xy(body*.55,32)
		timer.Position,timer.Size=xy(16+body*.55,9),xy(body*.45,30)
		detail.Size=xy(body,20)
		toggle.Visible=arena and not cancelled
		toggle.Position,toggle.Size=xy(width-121,60),xy(105,38)
		summary.Size=xy(if toggle.Visible then body-118 else body,28)
		progress.Visible=showProgress
		if showProgress then
			local data=Account.snapshot
			local receipt=Account.result(data,epoch)
			progress.Position,progress.Size=xy(16,100),xy(body,42)
			progress.Active=receipt~=nil and receipt.eligible==true
			progress.AutoButtonColor,progress.Selectable=progress.Active,progress.Active
			progress.TextColor3=if progress.Active then green else muted
			local suffix=if not progress.Active then "" elseif expanded then "   ▲" else "   ▼"
			I18n.set(progress,Account.summary(data,receipt)..suffix)
			if not progress.Active then expanded=false
			elseif receiptData~=data or receiptWidth~=body then
				receiptData,receiptWidth=data,body
				Account.receipt(rewards,body,data,receipt)
			end
		end
		board.Position,board.Size=xy(16,100+extra),xy(body,height-196-extra)
		podiumView.Position,podiumView.Size=board.Position,board.Size
		rewards.Position,rewards.Size=board.Position,board.Size
		resize.Scale=math.min(1,(body-8)/540)
		local compact=height-196-extra < 185*resize.Scale
		local contentHeight=if compact then 214 else 312
		winners.Size=xy(540,contentHeight)
		podiumView.CanvasSize=xy(0,math.ceil(contentHeight*resize.Scale))
		message.Size=board.Size
		again.Visible=not paused and not cancelled and not training
		quick.Visible=not paused and not (cancelled and training)
		replay.Visible=not paused or (training and not cancelled)
		mode.Visible=training or cancelled
		local actions: {TextButton}={}
		for _,option in {replay,quick,again,mode,village} do
			if option.Visible then table.insert(actions,option) end
		end
		local buttonWidth=(body-8*(#actions-1))/#actions
		for i,b in actions do
			b.Size,b.Position=xy(buttonWidth,50),xy(16+(i-1)*(buttonWidth+8),height-62)
		end
		footer.Position,footer.Size=xy(16,height-93),xy(body,26)
		local own:Instance?=nil
		for _,entry in rows do
			if number(entry,"UserId")==me.UserId then own=entry;break end
		end
		local winner=results:GetAttribute("Winner")
		local won=if own and own:GetAttribute("Won")~=nil then own:GetAttribute("Won")==true else winner~=nil and winner~="" and winner==me:GetAttribute("TeamId")
		local draw=not winner or winner==""
		local tint=if cancelled or draw then gold elseif won then green else red
		trim.Color,title.TextColor3=tint,tint
		I18n.set(title, if reason=="Cancelled" then "СТАРТ ОТМЕНЁН" elseif reason=="Empty" then "БОЙ НЕ СОСТОЯЛСЯ"
			elseif draw then "НИЧЬЯ" elseif won then "ПОБЕДА" else "ПОРАЖЕНИЕ")
		local seconds=math.max(0,math.ceil(((state:GetAttribute("ResultsEnds") :: number?) or now)-now))
		I18n.set(timer, "В Коноху через "..seconds.." с")
		local elapsed=math.max(0,math.floor(((state:GetAttribute("FinishedAt") :: number?) or 0)-((state:GetAttribute("StartedAt") :: number?) or 0)))
		local outcome=if reason=="Forfeit" then "Соперники вышли" elseif arena then "Время вышло" else "Трон разрушен"
		local modeName=if arena then "Арена шиноби" else "Долина Завершения"
		if training then modeName="Тренировка   ·   "..modeName.."   ·   ".."Без наград" end
		I18n.set(detail, if cancelled then "Результат не засчитан"
			else string.format("%s   ·   %02d:%02d   ·   %s",modeName,math.floor(elapsed/60),elapsed%60,outcome))
		I18n.set(summary, if cancelled then "Без наград" elseif own then
			(if arena and own:GetAttribute("Rank") then "#"..tostring(own:GetAttribute("Rank")).."   ·   " else "")..
			"Твой вклад   "..stats(own).."   ·   "..number(own,"Damage").." урона"..
			(if not arena and not narrow then "   ·   Добито крипов  "..number(own,"MinionKills") else "")
			else "Итоги матча")
		message.Visible=cancelled
		I18n.set(message, if state:GetAttribute("StartBlocked") then "Старт отменён из-за сбоя сохранения"
			elseif paused then "Результат не засчитан"
			elseif reason=="Empty" then "Соперники не вернулись. Найти новый матч?" else "Не все игроки готовы. Продолжить поиск с теми же настройками?")
		local canReplay = state:GetAttribute("ReplayAvailable")==true
		local voted = me:GetAttribute("ReplayVoted")==true
		replay.Active=replay.Visible and (cancelled or (canReplay and not voted))
		replay.Selectable,replay.AutoButtonColor=replay.Active,replay.Active
		I18n.set(replay, if cancelled then (if training then "Быстрый бой" else "Продолжить поиск") elseif voted and canReplay then "Готов" else "Реванш")
		replay.BackgroundColor3=if replay.Active then View.Brass elseif voted and canReplay then green else View.Card
		replay.TextColor3=if replay.Active or voted and canReplay then View.Ink else muted
		I18n.set(footer, if paused then "Сбой сохранения. Доступны тренировки"
			elseif cancelled then "Можно сменить режим или вернуться в деревню"
			elseif canReplay then string.format("Реванш   ·   Готовы %d из %d",number(state,"ReplayVotes"),number(state,"ReplayRequired"))
			else "Состав изменился. Реванш недоступен")
		local key=width.."/"..#rows.."/"..tostring(arena)
		if key~=lastBoard and not cancelled then
			table.sort(rows,function(a:Instance,b:Instance)
				if not arena and a:GetAttribute("TeamId")~=b:GetAttribute("TeamId") then
					return tostring(a:GetAttribute("TeamId"))<tostring(b:GetAttribute("TeamId"))
				end
				local first,second=number(a,"Rank"),number(b,"Rank")
				if first~=second then return first<second end
				return number(a,"UserId")<number(b,"UserId")
			end)
			drawRows(board,rows,body,narrow,arena)
			lastBoard=key
		end
		if toggle.Visible then
			local raw = state:GetAttribute("Standings")
			if typeof(raw)=="string" and raw..contentHeight~=lastStandings then
				lastStandings=raw..contentHeight
				winners:ClearAllChildren()
				awards(winners,Http:JSONDecode(raw),compact)
			end
		end
		switch()
		if not gui.Enabled then UI.observe("Results",nil,epoch) end
		gui.Enabled=true
	end
end
return UI
