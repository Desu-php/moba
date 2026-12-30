--!strict
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local I18n = require(script.Parent.Parent.Localization)
local Touch = require(script.Parent.TouchMovement)
local Account = require(script.Parent.AccountView)
local Settings = require(script.Parent.AccountSettings)
local View = require(script.Parent.MobaHUDView)
local xy, label = UDim2.fromOffset, Account.label
local gold, muted, jade = View.Gold, Account.muted, Account.jade
local titles = {"Профиль","Мастерство","Задания","Коллекция","Настройки"}
local sealNames = {[0]="Обычная печать",[7]="Ветер",[8]="Лёд",[9]="Пламя"}
local Panel = {}

local function button(parent:Instance, id:string, title:string, x:number, y:number, w:number, h:number):TextButton
	local b = Instance.new("TextButton")
	b.Name, b.Position, b.Size = id,xy(x,y),xy(w,h)
	b.BackgroundColor3, b.TextColor3, b.BorderSizePixel = View.Card,View.Text,0
	b.Font, b.TextScaled = Enum.Font.GothamBold,true
	Instance.new("UITextSizeConstraint",b).MaxTextSize=16
	local padding = Instance.new("UIPadding",b)
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0,5),UDim.new(0,5)
	View.round(b,7)
	I18n.set(b,title)
	b.Parent=parent
	return b
end

-- Built on first use, then reused in the village and in combat. A profile
-- read is not required to switch language or to return to automatic mode.
local function settingsPanel(player:Player)
	local gui=Instance.new("ScreenGui")
	gui.Name,gui.ResetOnSpawn,gui.DisplayOrder,gui.Enabled="AccountSettings",false,60,false
	gui.ScreenInsets,gui.ZIndexBehavior=Enum.ScreenInsets.CoreUISafeInsets,Enum.ZIndexBehavior.Sibling
	local cover=View.frame(gui,"Backdrop",UDim2.fromScale(1,1),xy(0,0))
	cover.Active,cover.BackgroundTransparency,cover.BackgroundColor3=true,.36,View.Ink
	local panel=View.frame(cover,"Settings",xy(0,0),xy(0,0))
	panel.AnchorPoint,panel.Position=Vector2.new(.5,.5),UDim2.fromScale(.5,.5)
	panel.BackgroundColor3=View.Ink
	View.round(panel,12)
	View.rim(panel,View.Brass,1.5)
	label(panel,"Title","Настройки".."   ·   ".."Язык",14,8,0,44,18,gold).Size=UDim2.new(1,-78,0,44)
	local close=button(panel,"Close","×",0,0,44,44)
	close.Position=UDim2.new(1,-53,0,8)
	close.Activated:Connect(Settings.closeLanguage)
	local body=Instance.new("ScrollingFrame")
	body.Name,body.Position,body.Size="Options",xy(10,60),UDim2.new(1,-20,1,-68)
	body.BackgroundTransparency,body.BorderSizePixel=1,0
	body.ScrollingDirection=Enum.ScrollingDirection.Y
	body.ScrollBarImageColor3,body.ScrollBarThickness=View.Brass,4
	body.Parent=panel
	local choices:{[string]:TextButton}={}
	local tutorials:{[string]:TextButton}={}
	local function selection(b:TextButton,active:boolean)
		b.BackgroundColor3=if active then gold else View.Card
		b.TextColor3=if active then View.Ink else View.Text
	end
	local function update()
		local current=player:GetAttribute("Language") or "auto"
		for id,b in choices do selection(b,current==id) end
		for key,b in tutorials do selection(b,player:GetAttribute(key)==true) end
	end
	local function choice(id:string,title:string)
		local b=button(body,"Language_"..id,title,0,0,0,46)
		choices[id]=b
		b.Activated:Connect(function()
			if gui.Enabled then Settings.set("Language",id) end
		end)
	end
	choice("auto","По умолчанию (Roblox)")
	for _,id in I18n.languages do choice(id,I18n.names[id]) end
	local heading=label(body,"Replay","Повторить обучение на следующей тренировке",0,0,0,44,15,gold,true)
	heading.TextWrapped=true
	local replayNames:{[string]:string}={ReplayTutorialSingleLane="Долина Завершения",ReplayTutorialArena="Арена шиноби"}
	for key,name in replayNames do
		local b=button(body,key,name,0,0,0,46)
		b.TextWrapped=true
		tutorials[key]=b
		b.Activated:Connect(function()
			if gui.Enabled and player:GetAttribute("InVillage") then
				Settings.set(key,player:GetAttribute(key)~=true)
			end
		end)
		player:GetAttributeChangedSignal(key):Connect(update)
	end
	local function layout()
		local width=math.max(1,math.min(552,gui.AbsoluteSize.X-16))
		local w=math.max(1,width-26)
		local columns=if w>=430 then 3 elseif w>=248 then 2 else 1
		local step=(w+6)/columns
		choices.auto.Size=xy(w,46)
		for i,id in I18n.languages do
			local b=choices[id]
			b.Position,b.Size=xy((i-1)%columns*step,52+math.floor((i-1)/columns)*52),xy(step-6,46)
		end
		local y=52+math.ceil(#I18n.languages/columns)*52
		local village=player:GetAttribute("InVillage")==true
		heading.Visible=village
		heading.Position,heading.Size=xy(0,y),xy(w,44)
		for key,b in tutorials do
			b.Visible=village
			b.Position,b.Size=xy(if key=="ReplayTutorialArena" then (w+6)*.5 else 0,y+46),xy((w-6)*.5,46)
		end
		if village then y+=100 end
		body.CanvasSize=xy(0,y)
		panel.Size=xy(width,math.max(1,math.min(y+68,gui.AbsoluteSize.Y-16)))
	end
	player:GetAttributeChangedSignal("Language"):Connect(update)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	gui.Parent=player:WaitForChild("PlayerGui")
	return function(visible:boolean)
		gui.Enabled=visible
		if visible then
			body.CanvasPosition=Vector2.zero
			layout()
			update()
		end
	end
end

local function profile(area:ScrollingFrame, data:any, w:number):number
	local player = label(area,"Player","",4,0,w*.33,31,18,View.Text)
	I18n.set(player,"{player}",Players.LocalPlayer.DisplayName)
	local nextRank = if data.nextRank then data.nextRank.."   ·   "..string.format("До следующего ранга: %d опыта",data.toRank) else "Высший ранг"
	local nextLabel=label(area,"NextRank",nextRank,w*.35,0,w*.65,34,15,gold)
	nextLabel.TextXAlignment,nextLabel.TextWrapped=Enum.TextXAlignment.Right,true
	local function statLine(parent:Instance,y:number,name:string,games:string,wins:string,kda:string,tint:Color3)
		label(parent,"Mode",name,6,y,w*.35,25,15,tint)
		label(parent,"Games",games,w*.38,y,w*.16,25,15,tint,true)
		label(parent,"Wins",wins,w*.55,y,w*.15,25,15,tint,true)
		label(parent,"KDA",kda,w*.71,y,w*.28,25,15,tint,true)
	end
	local function score(row:any):string
		return string.format("%d / %d / %d",row.kills,row.deaths,row.assists)
	end
	statLine(area,36,"","Матчи","Победы","У / С / П",muted)
	local y=63
	for _,id in {"SingleLane","Arena"} do
		local stats=data.modes[id]
		local card=View.frame(area,id,xy(w,35),xy(0,y))
		card.BackgroundColor3=View.Card
		View.round(card,6)
		statLine(card,5,if id=="Arena" then "Арена шиноби" else "Долина Завершения",tostring(stats.games),tostring(stats.wins),score(stats),View.Text)
		y+=40
	end
	label(area,"History","История боёв",4,y+5,w-8,29,17,gold)
	y+=38
	if #data.history==0 then
		label(area,"Empty","Пока нет матчей",4,y,w-8,30,15,muted)
		return y+33
	end
	for i,row in data.history do
		local card=View.frame(area,"Match"..i,xy(w,54),xy(0,y))
		card.BackgroundColor3=View.Card
		View.round(card,6)
		local result=if row.draw then "НИЧЬЯ" elseif row.won then "ПОБЕДА" else "ПОРАЖЕНИЕ"
		local tint=if row.draw then muted elseif row.won then jade else Color3.fromRGB(254,149,130)
		label(card,"Outcome",result,8,4,w*.27,21,14,tint)
		label(card,"Mode",if row.mode=="Arena" then "Арена" else "Долина",8,27,w*.27,21,14,muted)
		label(card,"Hero",Account.hero(row.hero),w*.32,4,w*.37,22,16)
		label(card,"Date",os.date("!%d.%m.%y  %H:%M",row.at :: number),w*.32,27,w*.37,21,13,muted)
		label(card,"KDA",score(row),w*.70,10,w*.29,34,16,View.Text,true)
		y+=59
	end
	return y
end

local function mastery(area:ScrollingFrame,data:any,w:number):number
	label(area,"Section","Печати".."   ·   ".."Оформление профиля",4,0,w-8,25,16,gold)
	local y=30
	for _,row in data.heroes do
		local card=View.frame(area,row.hero,xy(w,107),xy(0,y))
		card.BackgroundColor3=View.Card
		View.round(card,7)
		label(card,"Hero",Account.hero(row.hero).."   ·   "..row.level,10,4,w*.45,25,16)
		label(card,"Next",Account.untilReward(row),w*.49,4,w*.51-10,25,14,jade).TextXAlignment=Enum.TextXAlignment.Right
		Account.bar(card,10,31,w-20,row.xp,row.need,jade)
		local index=0
		for _,item in data.seals do
			if item.hero~=row.hero then continue end
			local x=(index+.5)*w/6
			local disc=label(card,"Tier"..item.tier,tostring(item.level),x-16,46,32,32,15,if item.owned then View.Ink else muted,true)
			disc.BackgroundTransparency=0
			disc.BackgroundColor3=if item.owned then gold else View.Ink
			View.round(disc)
			View.rim(disc,if item.owned then gold else muted,1)
			if item.owned then
				label(card,"Earned","✓",x+10,43,15,15,13,jade,true)
			end
			index+=1
		end
		label(card,"NextLevel",Account.untilLevel(row),10,82,w-20,20,13,muted,true)
		y+=114
	end
	return y
end

local function tasks(area:ScrollingFrame,data:any,w:number):(number,TextLabel)
	local y=0
	local clock=label(area,"Clock","",w*.46,0,w*.54,27,14,jade)
	clock.TextXAlignment,clock.TextWrapped=Enum.TextXAlignment.Right,true
	for i,list in {data.daily,data.achievements} do
		label(area,"Section",if i==1 then "Ежедневные задания" else "Достижения",3,y,w*.45,30,16,gold).TextWrapped=true
		y+=33
		for _,row in list do
			local card=View.frame(area,row.id,xy(w,72),xy(0,y))
			card.BackgroundColor3=View.Card
			View.round(card,6)
			local title=label(card,"Title",row.title,9,3,w*.69-10,47,15,View.Text)
			title.TextWrapped=true
			local tint=if row.done then jade else gold
			label(card,"Reward","Жетоны".." +"..row.coins,w*.70,6,w*.30-8,26,14,tint,true)
			Account.bar(card,10,55,w*.69-19,row.value,row.target,tint)
			label(card,"Done",(if row.done then "✓  " else "")..row.value.." / "..row.target,w*.70,34,w*.30-8,22,14,tint,true)
			y+=77
		end
	end
	return y,clock
end

local function collection(area:ScrollingFrame,data:any,w:number,equip:(string)->()):number
	local y,earned,unlocked,maximum=34,0,0,0
	local confirm:TextButton?=nil
	local original=""
	local function row(item:any)
		local card=View.frame(area,item.id,xy(w,58),xy(0,y))
		card.BackgroundColor3=View.Card
		View.round(card,7)
		Account.seal(card,item,item.level,9,8,42)
		local name=if item.hero then Account.hero(item.hero) else sealNames[item.tier]
		label(card,"Name",name,60,6,w*.62-64,46,16,View.Text)
		local selected=data.equipped==item.id
		local canBuy=item.owned or data.coins>=item.price
		local title=if selected then "Выбрано" elseif item.owned then "Экипировать" else string.format("Купить за %d",item.price)
		local action=button(card,"Action",title,w*.62,7,w*.38-8,44)
		action.BackgroundColor3=if selected then jade elseif canBuy then gold else View.Ink
		action.TextColor3=if canBuy then View.Ink else muted
		action.Active=canBuy and not selected and not data.purchasing
		action.AutoButtonColor=action.Active
		action.Activated:Connect(function()
			if not action.Active then return end
			if confirm and confirm~=action then I18n.set(confirm,original) end
			if not item.owned and action~=confirm then
				confirm,original=action,title
				I18n.set(action,string.format("Потратить %d жетонов?",item.price))
				return
			end
			confirm=nil
			equip(item.id)
		end)
		y+=64
	end
	for _,item in data.seals do
		maximum+=1
		if item.owned then earned+=1 end
		if not item.hero then row(item)
		elseif item.owned then unlocked+=1 end
	end
	label(area,"Collection","Оформление профиля",3,0,w*.6,27,17,gold)
	label(area,"Count","Печати".."   "..earned.." / "..maximum,w*.61,0,w*.39,27,15,jade).TextXAlignment=Enum.TextXAlignment.Right
	label(area,"HeroSeals","Мастерство".."   ·   "..unlocked,3,y,w-6,27,17,gold)
	y+=33
	for _,item in data.seals do
		if item.hero and item.owned then row(item) end
	end
	return y
end

function Panel.mount(remote:RemoteEvent)
	local player=Players.LocalPlayer
	local show:((boolean)->())?=nil
	Settings.languagePanel:Connect(function(visible:boolean)
		if not visible and not show then return end
		local display=show or settingsPanel(player)
		show=display
		display(visible)
	end)
	for _,key in {"InVillage","QueueStatus","HeroId"} do
		player:GetAttributeChangedSignal(key):Connect(Settings.closeLanguage)
	end
	local gui=Instance.new("ScreenGui")
	gui.Name,gui.DisplayOrder,gui.ResetOnSpawn="Account",45,false
	gui.ScreenInsets,gui.ZIndexBehavior=Enum.ScreenInsets.CoreUISafeInsets,Enum.ZIndexBehavior.Sibling
	gui.Enabled=false
	local launch=button(gui,"Open","",0,0,125,46)
	launch.AnchorPoint=Vector2.new(1,0)
	launch.Position=UDim2.new(1,-9,0,8)
	launch.TextColor3,launch.BackgroundColor3=gold,View.Ink
	View.rim(launch,View.Brass,1.4)
	local badge=View.frame(launch,"Badge",xy(36,36),xy(0,5))
	badge.BackgroundTransparency=1
	label(launch,"Caption","Профиль",42,5,73,36,15,gold,true)
	local panel=View.frame(gui,"Panel",xy(0,0),xy(0,0))
	panel.BackgroundColor3,panel.Visible,panel.Active=View.Ink,false,true
	View.rim(panel,View.Brass,1.5)
	View.round(panel,12)
	local header=View.frame(panel,"Header",UDim2.new(1,0,0,70),xy(0,0))
	header.BackgroundTransparency=1
	local close=button(panel,"Close","×",0,0,44,44)
	close.Position=UDim2.new(1,-54,0,11)
	local body=Instance.new("ScrollingFrame")
	body.Name,body.BackgroundTransparency,body.BorderSizePixel="Body",1,0
	body.Position,body.Size=xy(11,122),UDim2.new(1,-22,1,-133)
	body.ScrollingDirection=Enum.ScrollingDirection.Y
	body.ScrollBarImageColor3,body.ScrollBarThickness=View.Brass,4
	body.Parent=panel
	local tabs:{TextButton}={}
	for i,title in titles do tabs[i]=button(panel,"Tab"..i,title,0,0,0,44) end
	gui.Parent=player:WaitForChild("PlayerGui")
	local selected,readAt,writeAt=1,0,0
	local receivedAt=0
	local lastBadge=""
	local countdown:TextLabel?=nil
	local timer:thread?=nil
	local function read()
		if os.clock()<readAt then return end
		readAt=os.clock()+2
		remote:FireServer("Read")
	end
	local function equip(id:string)
		if not gui.Enabled or not panel.Visible or selected~=4 or os.clock()<writeAt then return end
		writeAt=os.clock()+1
		remote:FireServer("Equip",id)
	end
	local function tick()
		timer=nil
		local data=Account.snapshot
		if not panel.Visible or data.status~="Ready" then return end
		local left=math.max(0,math.ceil(data.resetAt-workspace:GetServerTimeNow()))
		if countdown then
			I18n.set(countdown,string.format("Обновление через %02d:%02d:%02d",math.floor(left/3600),math.floor(left/60)%60,left%60))
		end
		timer=task.delay(if left==0 then 5 elseif countdown then 1 else left,tick)
		if left==0 then read() end
	end
	local function draw()
		if timer then task.cancel(timer); timer=nil end
		countdown=nil
		header:ClearAllChildren()
		body:ClearAllChildren()
		local data=Account.snapshot
		local equipped=nil
		if data.status=="Ready" then
			for _,item in data.seals do if item.id==data.equipped then equipped=item;break end end
		end
		local badgeId=if equipped then equipped.id.."/"..data.level else "pending"
		if badgeId~=lastBadge then
			lastBadge=badgeId
			badge:ClearAllChildren()
			Account.seal(badge,equipped,data.level,0,0,36)
		end
		if not panel.Visible then return end
		-- Keep the movement stick reachable. Portrait reserves the strip below
		-- the panel and landscape reserves a strip to its left.
		local size=gui.AbsoluteSize
		local camera=workspace.CurrentCamera
		local viewport=if camera then camera.ViewportSize else size
		local space=if Input.PreferredInput==Enum.PreferredInput.Touch then math.ceil(Touch.diameter(viewport.X,viewport.Y)*1.16) else 0
		local left=if size.X-space>=340 then space else 0
		local bottom=if left==0 then space else 0
		local ends=player:GetAttribute("RejoinEnds")
		local top=if typeof(ends)=="number" and ends>workspace:GetServerTimeNow() then 56 else 8
		local width=math.clamp(size.X-left-16,240,628)
		local height=math.clamp(size.Y-bottom-top-8,180,585)
		panel.Size,panel.Position=xy(width,height),xy(size.X-width-8,top)
		local w=width-29
		-- A portrait phone has room for two rows of readable tabs. Keep a
		-- single row in landscape so the scrolling body remains reachable.
		local stacked=width<440 and height>=300
		local inset=if stacked then 50 else 0
		body.Position,body.Size=xy(11,122+inset),UDim2.new(1,-22,1,-133-inset)
		for i,b in tabs do
			local lower=stacked and i>3
			local span=(width-18)/(if lower then 2 elseif stacked then 3 else #titles)
			b.Position,b.Size=xy(11+(if lower then i-4 else i-1)*span,if lower then 119 else 69),xy(span-4,44)
			b.TextWrapped=true
			if i==5 then I18n.set(b,if span<84 then "Язык" else titles[i]) end
			b.BackgroundColor3=if i==selected then gold else View.Card
			b.TextColor3=if i==selected then View.Ink else View.Text
		end
		if data.status~="Ready" then
			local caption=if data.retrying then "Повторяем сохранение…" elseif data.status=="Unavailable" then "Профиль недоступен" else "Загрузка профиля…"
			label(header,"Status",caption,14,12,width-78,44,17,gold).TextWrapped=true
			body.CanvasSize=xy(0,55)
			if data.status=="Unavailable" then button(body,"Retry","Повторить",2,2,w-4,46).Activated:Connect(read) end
			return
		end
		Account.seal(header,equipped,data.level,12,10,46)
		label(header,"Rank",data.rank,68,3,width-199,29,17,gold).TextWrapped=true
		Account.bar(header,68,33,width-199,data.xp,data.need,gold)
		local caption=if data.retrying then "Повторяем сохранение…" elseif data.saving then "Сохранение…" else Account.untilLevel(data)
		label(header,"NextLevel",caption,68,39,width-199,28,13,if data.saving then gold else muted).TextWrapped=true
		label(header,"Currency","Жетоны",width-127,9,65,21,14,muted,true)
		label(header,"Balance",tostring(data.coins),width-127,31,65,24,18,jade,true)
		local length=0
		if selected==1 then length=profile(body,data,w)
		elseif selected==2 then length=mastery(body,data,w)
		elseif selected==3 then length,countdown=tasks(body,data,w)
		else length=collection(body,data,w,equip) end
		body.CanvasSize=xy(0,length)
		tick()
	end
	local function open(visible:boolean)
		launch.Visible,panel.Visible=not visible,visible
		body.CanvasPosition=Vector2.zero
		draw()
		if visible and os.clock()-receivedAt>60 then read() end
	end
	local function sync()
		local status=player:GetAttribute("QueueStatus")
		gui.Enabled=player:GetAttribute("InVillage")==true and (status==nil or status=="Busy")
		local ends=player:GetAttribute("RejoinEnds")
		local rejoin=typeof(ends)=="number" and ends>workspace:GetServerTimeNow()
		launch.Position=UDim2.new(1,-9,0,if rejoin then 56 else 8)
		if not gui.Enabled or rejoin then open(false) end
	end
	for i,b in tabs do
		b.Activated:Connect(function()
			if i==5 then Settings.language();return end
			selected=i
			body.CanvasPosition=Vector2.zero
			draw()
		end)
	end
	launch.Activated:Connect(function() if gui.Enabled then open(true) end end)
	close.Activated:Connect(function() open(false) end)
	for _,key in {"InVillage","QueueStatus","RejoinEnds"} do player:GetAttributeChangedSignal(key):Connect(sync) end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(draw)
	Input:GetPropertyChangedSignal("PreferredInput"):Connect(draw)
	remote.OnClientEvent:Connect(function(snapshot)
		Account.snapshot=snapshot
		if snapshot.status=="Ready" then receivedAt=os.clock() end
		Settings.restore(remote,snapshot.preferences)
		draw()
	end)
	draw()
	sync()
	read()
end

return Panel
