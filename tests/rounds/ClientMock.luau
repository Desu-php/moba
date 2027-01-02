--!nocheck
-- Injected by run-round-client.ps1. These are the production controllers;
-- doubles supply input identities, player/state replication, clock and UI primitives.
-- Pixel rendering, real gestures and teleports still require an engine/device.
local function noop() end
local Progress=require("../src/shared/Game/AccountProgress")
local runnerRules=require("../src/shared/Game/TreeRun")
local matchSizes=require("../src/shared/Config/MatchSizes")
local villageRules=require("../src/shared/Game/VillageQueue")
local HeroConfig=require("../src/shared/Config/HeroConfig")
local SelectionRules=require("../src/shared/Game/HeroSelectionRules")
local Preferences=require("../src/shared/Game/AccountPreferences")
local LocalizationText=require("../src/client/LocalizationText")
local Loadout=require("../src/client/Controllers/TouchLoadout")
local lesson=require("../src/client/Controllers/TrainingLesson")
local learning=require("../src/shared/Abilities/HeroAbilityProgression")
local Builds=require("../src/shared/Config/ItemConfig").Builds
local function require(module) return assert(module) end
local now=500
local os={clock=function() return now end,date=os.date}
local task={spawn=function(fn,...) fn(...) end,wait=function() error("unexpected wait") end}
local timer=nil
function task.delay(_,fn) assert(not timer);timer=fn;return fn end
function task.cancel(fn) assert(timer==fn);timer=nil end
local Enum=setmetatable({},{__index=function() return {} end})
Enum.UserInputType={Touch="Touch"}
Enum.UserInputState={End="End",Cancel="Cancel"}
Enum.PreferredInput={Touch="Touch"}
Enum.RenderPriority={Camera={Value=30}}
local function tuple(...) return {...} end
local Vector3={new=vector.create,zero=vector.zero}
local xy={}
function xy.new(x,y) return setmetatable({X=x,Y=y},xy) end
xy.__add=function(a,b) return xy.new(a.X+b.X,a.Y+b.Y) end
xy.__sub=function(a,b) return xy.new(a.X-b.X,a.Y-b.Y) end
xy.__mul=function(a,b) return xy.new(a.X*b,a.Y*b) end
xy.__index=function(a,k) if k=="Magnitude" then return math.sqrt(a.X^2+a.Y^2) end end
local Vector2={new=xy.new,zero=xy.new(0,0)}
local UDim2={new=tuple,fromOffset=function(x,y) return {x,y,X={Offset=x},Y={Offset=y}} end,fromScale=tuple}
local UDim={new=tuple}
local color={Lerp=noop}
local function tint() return color end
local Color3={fromRGB=tint,new=tint}
local ColorSequence,TweenInfo={new=tuple},{new=tuple}
local function signal()
	local callbacks={}
	return {
		listeners=function() return #callbacks end,
		Connect=function(_,fn) table.insert(callbacks,fn) end,
		Fire=function(_,...)
			for _,fn in callbacks do fn(...) end
		end,
	}
end
local live={}
local methods={}
function methods:GetAttribute(k) return self.attributes[k] end
function methods:GetAttributeChangedSignal(k)
	self.signals[k]=self.signals[k] or signal()
	return self.signals[k]
end
methods.GetPropertyChangedSignal=methods.GetAttributeChangedSignal
function methods:SetAttribute(k,value)
	if self.attributes[k]==value then return end
	self.attributes[k]=value
	self:GetAttributeChangedSignal(k):Fire()
end
function methods:GetChildren()
	local children={}
	for item in live do if item.Parent==self then table.insert(children,item) end end
	return children
end
function methods:FindFirstChild(k)
	for item in live do if item.Parent==self and item.Name==k then return item end end
end
function methods:WaitForChild(k) return assert(self:FindFirstChild(k),k) end
function methods:ClearAllChildren()
	for _,child in self:GetChildren() do child:Destroy() end
end
function methods:Destroy()
	self:ClearAllChildren()
	live[self],self.Parent=nil,nil
end
function methods:IsA(key) return self.ClassName==key end
local function create(kind,parent,name)
	local item=setmetatable({
		ClassName=kind,Name=name or kind,Parent=parent,attributes={},signals={},
		Visible=true,Active=true,AbsolutePosition=xy.new(0,0),AbsoluteSize=xy.new(844,390),
		InputBegan=signal(),Activated=signal(),ChildAdded=signal(),OnClientEvent=signal(),
	},{__index=methods})
	live[item]=true
	if kind=="BindableEvent" then
		item.Event=signal()
		function item:Fire(...) self.Event:Fire(...) end
	end
	return item
end
local function count()
	local n=0
	for _ in live do n+=1 end
	return n
end
local Instance={new=create}
local function widget(kind)
	return function(parent,name,size,position)
		local item=create(kind,parent,name)
		item.Size,item.Position=size,position
		return item
	end
end
local View={frame=widget("Frame"),label=widget("TextLabel"),round=noop,rim=tuple,fit=noop,Ink=color}
local script={Parent={MobaHUDView=View,HUDIcons={draw=noop},DraftPortraits={draw=noop},LobbyVillage={build=noop}}}
script.Parent.Parent={Localization={
	names=LocalizationText.names,languages=LocalizationText.languages,
	set=function(target,s,literal) target.Text=if literal then s:gsub("{player}",function() return literal end) else s end,
	source=function(target) return target.Text end,
}}
local player=create("Player")
player.UserId=901
player.DisplayName="First"
local gui=create("PlayerGui",player)
local workspace=create("Workspace")
workspace.GetServerTimeNow=function() return now end
workspace.CurrentCamera={ViewportSize=xy.new(1600,900),CFrame={},FieldOfView=46}
local rs=create("ReplicatedStorage")
local shared=create("Shared",rs)
rs.Shared=shared
shared.Game={RoundProtocol={},TrainingRules={heroes={{name="Гай"},{name="Неджи"},{name="Забуза"}}}}
shared.Game.AccountPreferences=Preferences
shared.Game.HeroSelectionRules=SelectionRules
shared.Abilities={HeroAbilityProgression=learning}
shared.Config={MatchSizes=matchSizes,VillageLobby={Pads={},Origin=vector.zero},Battlefields={Cards={}},HeroConfig=HeroConfig}
local state=create("SurvivalState",rs)
state:SetAttribute("HeroSelectionRequired",true)
local lobby=create("HostLobby",state)
local map=create("Map",workspace)
create("BasePart",create("Ground",map),"Arena")
create("Jungle",map)
create("ShinobiScenery",map)
create("JungleCamps",workspace)
local posted={}
local function endpoint(parent,name)
	local remote=create("RemoteEvent",parent,name)
	function remote:FireServer(...) table.insert(posted,table.pack(name,...)) end
	return remote
end
endpoint(lobby,"Rejoin")
endpoint(lobby,"QuickPlay")
local hero=endpoint(rs,"HeroSelection")
endpoint(state,"ArenaReturn")
local input=create("UserInputService")
input.TouchEnded=signal()
input.PreferredInput="Touch"
local frames={}
local run={
	Heartbeat=signal(),
	BindToRenderStep=function(_,id,_,fn) assert(not frames[id],"duplicate render step") frames[id]=fn end,
	UnbindFromRenderStep=function(_,id) frames[id]=nil end,
}
local game={
	GuiService={GetGuiInset=function() return xy.new(0,58),xy.new(0,0) end},
	ReplicatedStorage=rs,UserInputService=input,RunService=run,
	Players={LocalPlayer=player,GetPlayers=function() return {player} end,GetPlayerByUserId=noop},
	HttpService={JSONDecode=function() return {{id=901,k=2,d=1,a=3,hero="Neji",name="First"}} end},
	TweenService={Create=function() return {Play=noop} end},
}
function game:GetService(id) return assert(self[id],id) end
local rounds=(function()
-- LOAD RoundController
end)()
local touch=(function()
-- LOAD TouchMovement
end)()
script.Parent.TouchMovement=touch
script.Parent.TouchLoadout=Loadout
local settings=(function()
-- LOAD AccountSettings
end)()
script.Parent.AccountSettings=settings
script.Parent.TrainingLesson=lesson
script.Parent.TrainingGuide=(function()
-- LOAD TrainingGuide
end)()
script.Parent.AccountView=(function()
-- LOAD AccountView
end)()
local accountPanel=(function()
-- LOAD AccountPanel
end)()
local village=(function()
-- LOAD HostLobbyController
end)()
local selection=(function()
-- LOAD HeroSelectionController
end)()
local results=(function()
-- LOAD MatchResults
end)()
local mounted,cleaned=0,0
rounds.WatchField(function(field)
	mounted+=1
	table.insert(field.cleanup,function()
		assert(not field.active)
		cleaned+=1
	end)
end)
local controls=touch.mount()
local update=results.mount(state)
local guide=script.Parent.TrainingGuide.mount(state)
local guideGui=gui:WaitForChild("TrainingGuide")
local locks=create("ScreenGui",gui,"MeleePortraits")
guideGui.AbsolutePosition=xy.new(0,50)
local bar=guideGui:WaitForChild("Lesson")
local toggle=bar:WaitForChild("Toggle")
local hint=bar:WaitForChild("Hint")
local exit=bar:WaitForChild("ExitTraining")
player:SetAttribute("InVillage",true)
village.Start()
local stick=gui:WaitForChild("TouchMovement"):WaitForChild("Move")
stick.AbsoluteSize=xy.new(100,100)
controls.sample(true)
local first={UserInputType="Touch",Position=xy.new(80,50)}
local second={UserInputType="Touch",Position=xy.new(490,20),UserInputState="End"}
stick.InputBegan:Fire(first)
assert(controls.sample(true)>.8)
local returnButton=gui:WaitForChild("MatchLobby"):WaitForChild("Rejoin")
lobby:SetAttribute("RewardsPaused",true)
player:SetAttribute("RejoinEnds",now+60)
frames.VillageBanners()
assert(returnButton.Visible)
returnButton.Activated:Fire(second)
input.TouchEnded:Fire(second)
assert(#posted==1 and posted[1][1]=="Rejoin" and controls.sample(true)>.8,"second finger stole movement")
input.TouchEnded:Fire(first)
assert(controls.sample(true)==0)
for _,stateName in {"Cancel","End"} do
	local lost={UserInputType="Touch",Position=first.Position,UserInputState="Begin"}
	stick.InputBegan:Fire(lost)
	assert(controls.sample(true)>.8)
	lost.UserInputState=stateName
	assert(controls.sample(true)==0,"lost touch left the stick engaged")
end
now+=61
frames.VillageBanners()
assert(not returnButton.Visible)
returnButton.Activated:Fire()
assert(#posted==1)
local shortcut=gui:WaitForChild("MatchLobby"):WaitForChild("Battle")
assert(not shortcut.Visible and gui:WaitForChild("MatchLobby"):WaitForChild("Guidance"):WaitForChild("Hint").Text=="Сбой сохранения. Доступны тренировки")
shortcut:WaitForChild("Quick").Activated:Fire()
assert(#posted==1)
lobby:SetAttribute("RewardsPaused",false)
assert(shortcut.Visible)
local function chooseQuick(button,mode)
	shortcut:WaitForChild(button).Activated:Fire()
	local rpc=posted[#posted]
	assert(rpc[1]=="QuickPlay" and rpc[2]=="Quick" and rpc[3]==mode)
	table.remove(posted)
	now+=1
end
chooseQuick("Quick","Any")
for _,modeName in {"Arena","SingleLane"} do
	shortcut:WaitForChild("Filter").Activated:Fire()
	chooseQuick(modeName,modeName)
end
local account=endpoint(rs,"Account")
accountPanel.mount(account)
assert(posted[#posted][2]=="Read")
local accountGui=gui:WaitForChild("Account")
local profile=accountGui:WaitForChild("Panel")
local body=profile:WaitForChild("Body")
local function click(obj)
	obj.Activated:Fire(second)
	input.TouchEnded:Fire(second)
end
local function snapshot(epoch)
	local p=Progress.new()
	local grant=Progress.grant(p,{mode="SingleLane",hero="Neji",won=true,eligible=true,at=now,
		assists=3,damage=700,objectives=2,defense=1,distinct=1})
	local snap=Progress.snapshot(p,now)
	snap.status="Ready"
	snap.modes={SingleLane={games=1,wins=1,kills=2,deaths=1,assists=3},Arena={games=0,wins=0,kills=0,deaths=0,assists=0}}
	snap.history={{hero="Neji",mode="SingleLane",won=true,kills=2,deaths=1,assists=3,at=now}}
	snap.result=Progress.result(grant,epoch)
	return snap
end
account.OnClientEvent:Fire({status="Unavailable"})
click(accountGui:WaitForChild("Open"))
assert(body:FindFirstChild("Retry") and not timer)
-- Changing the language must work while storage is unavailable. The existing
-- account controller replays this edit once when the first valid read arrives.
click(profile:WaitForChild("Tab5"))
local picker=gui:WaitForChild("AccountSettings")
local settingsPanel=picker:WaitForChild("Backdrop"):WaitForChild("Settings")
local options=settingsPanel:WaitForChild("Options")
assert(picker.Enabled and options:WaitForChild("Language_ru").Text==LocalizationText.names.ru)
local pendingLanguage=#posted
click(options:WaitForChild("Language_ar"))
assert(player:GetAttribute("Language")=="ar" and #posted==pendingLanguage)
click(settingsPanel:WaitForChild("Close"))
assert(not picker.Enabled and profile.Visible)
local sample=snapshot(1)
local oldPrefs=Preferences.new()
Preferences.apply(oldPrefs,"Language","","fr")
Preferences.apply(oldPrefs,"MeleeButtonSize","","Small")
Preferences.apply(oldPrefs,"MeleeSwipeScale","",.75)
Preferences.apply(oldPrefs,"FavoriteHero","Madara",true)
Preferences.apply(oldPrefs,"Build","Madara",Builds.Madara[1].Id)
Preferences.apply(oldPrefs,"Pin2","Madara","CellRecovery")
Preferences.apply(oldPrefs,"Pin1","Madara","GreatFireFront")
Preferences.apply(oldPrefs,"Favorites","Nagato",{["2"]={id="KyuinShield",group=2}})
settings.set("MeleeButtonSize","Large")
settings.selectBuild("Madara",Builds.Madara[2].Id)
settings.assign("Madara",1,"DragonFlames",0)
sample.preferences=oldPrefs
account.OnClientEvent:Fire(sample)
assert(posted[pendingLanguage+1][3]=="Language" and posted[pendingLanguage+1][5]=="ar")
assert(player:GetAttribute("Language")=="ar")
assert(player:GetAttribute("MeleeButtonSize")=="Large" and player:GetAttribute("MeleeSwipeScale")==.75)
assert(settings.hero()=="Madara" and settings.build("Madara")==Builds.Madara[2].Id)
assert(Loadout.favorite("Nagato",2).id=="KyuinShield")
local function primary(group,a,b)
	return Loadout.primary("Madara",group,{{id=a},{id=b}},0,function() return true end)
end
assert(primary(1,"GreatFireFront","DragonFlames")==2 and primary(2,"WoodDragon","CellRecovery")==2)
assert(posted[#posted][2]=="Preference" and posted[#posted][3]=="Pin1")
settings.language()
local countBefore=count()
for _=1,10 do
	settings.closeLanguage()
	settings.language()
end
assert(count()==countBefore,"settings reopened with extra GUI instances")
click(options:WaitForChild("Language_auto"))
assert(posted[#posted][3]=="Language" and posted[#posted][5]=="auto")
assert(primary(1,"GreatFireFront","DragonFlames")==2 and settings.hero()=="Madara")
click(options:WaitForChild("ReplayTutorialArena"))
assert(player:GetAttribute("ReplayTutorialArena")==true and not player:GetAttribute("ReplayTutorialSingleLane"))
click(options:WaitForChild("ReplayTutorialArena"))
assert(player:GetAttribute("ReplayTutorialArena")==false)
settings.closeLanguage()
settings.reset("Madara")
account.OnClientEvent:Fire(sample)
assert(primary(1,"GreatFireFront","DragonFlames")==1 and posted[#posted][3]=="Reset")
stick.InputBegan:Fire(first)
for _,size in {xy.new(1600,900),xy.new(1366,768),xy.new(1920,1080),xy.new(2560,1080),
	xy.new(1024,768),xy.new(960,540),xy.new(932,366),xy.new(640,320),xy.new(568,275),
	xy.new(480,232),xy.new(280,430),xy.new(320,480),xy.new(370,780)} do
	input.PreferredInput=if size.X>=1300 then nil else "Touch"
	workspace.CurrentCamera.ViewportSize=size
	accountGui.AbsoluteSize=size
	accountGui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
	picker.AbsoluteSize=size
	picker:GetPropertyChangedSignal("AbsoluteSize"):Fire()
	assert(settingsPanel.Size[1]<=size.X and settingsPanel.Size[2]<=size.Y)
	local cells={}
	for _,child in options:GetChildren() do
		if child:IsA("TextButton") then
			local x,y,w,h=child.Position[1],child.Position[2],child.Size[1],child.Size[2]
			assert(w>=44 and h>=44 and x>=0 and x+w<=settingsPanel.Size[1]-25 and y+h<=options.CanvasSize[2])
			for _,other in cells do
				assert(x+w<=other.x or x>=other.x+other.w or y+h<=other.y or y>=other.y+other.h,child.Name)
			end
			table.insert(cells,{x=x,y=y,w=w,h=h})
		end
	end
	assert(#cells==21)
	local x,y,w,h=profile.Position[1],profile.Position[2],profile.Size[1],profile.Size[2]
	assert(x>=0 and x+w<=size.X and y>=0 and y+h<=size.Y)
	for i=1,5 do
		local tab=profile:WaitForChild("Tab"..i)
		assert(tab.Size[1]>=44 and tab.Size[2]>=44 and tab.Position[1]+tab.Size[1]<=w)
		assert(tab.Position[2]+tab.Size[2]<=body.Position[2] and body.Position[2]+44<=h)
	end
	local d=touch.diameter(size.X,size.Y)*1.15
	assert(not input.PreferredInput or x>=d or y+h<=size.Y-d,"panel over movement stick")
	click(profile:WaitForChild("Tab1"))
	assert(body:WaitForChild("Match1"):WaitForChild("KDA").Text=="2 / 1 / 3")
	click(profile:WaitForChild("Tab2"))
	assert(body:WaitForChild("Neji"):WaitForChild("Tier6").Text=="30")
	click(profile:WaitForChild("Tab3"))
	assert(body:WaitForChild("play"):WaitForChild("Done").Text:find("✓") and timer)
	click(profile:WaitForChild("Tab4"))
	assert(body:FindFirstChild("Neji/1") and not body:FindFirstChild("Neji/5"))
	assert(controls.sample(true)>.8,"account tap stole movement")
end
print("PASS 13 account/settings viewports, 21 targets, portrait and landscape tabs, no overlap")
input.TouchEnded:Fire(first)
local before=#posted
click(body:WaitForChild("Flame"):WaitForChild("Action"))
for _,name in {"Wind","Ice"} do
	local seal=body:WaitForChild(name):WaitForChild("Seal")
	assert(seal:FindFirstChild("Stroke") and not seal:FindFirstChild("Level"))
end
local buy=body:WaitForChild("Wind"):WaitForChild("Action")
click(buy)
assert(#posted==before,"spent currency before confirmation")
click(buy)
assert(#posted==before+1 and posted[#posted][2]=="Equip" and posted[#posted][3]=="Wind")
local delayed=table.clone(sample)
delayed.result=nil
delayed.saving,delayed.purchasing=true,true
account.OnClientEvent:Fire(delayed)
assert(profile:WaitForChild("Header"):WaitForChild("NextLevel").Text=="Сохранение…")
assert(not body:WaitForChild("Wind"):WaitForChild("Action").Active)
delayed.retrying=true
account.OnClientEvent:Fire(delayed)
assert(profile:WaitForChild("Header"):WaitForChild("NextLevel").Text=="Повторяем сохранение…")
assert(script.Parent.AccountView.summary(delayed,nil)=="Повторяем сохранение…")
local max=Progress.new()
max.xp=1000000
for hero in HeroConfig.Heroes do max.mastery[hero]=1000000 end
local top=Progress.snapshot(max,now)
top.status,top.history,top.modes="Ready",{},sample.modes
account.OnClientEvent:Fire(top)
assert(body:FindFirstChild("Neji/30"))
click(profile:WaitForChild("Tab1"))
assert(body:WaitForChild("NextRank").Text=="Высший ранг" and body:FindFirstChild("Empty"))
click(profile:WaitForChild("Tab2"))
assert(body:WaitForChild("Neji"):WaitForChild("Next").Text=="Максимальный уровень")
sample.resetAt=now
now+=3
account.OnClientEvent:Fire(sample)
assert(posted[#posted][2]=="Read","refresh at midnight")
player:SetAttribute("QueueStatus","Searching")
assert(not profile.Visible and not accountGui.Enabled and not timer)
player:SetAttribute("QueueStatus",nil)
assert(accountGui.Enabled and not profile.Visible)
assert(player:GetAttribute("Language")=="auto")
player:SetAttribute("InVillage",nil)
lobby:SetAttribute("Started",true)
state:SetAttribute("RoundId",1)
state:SetAttribute("Phase","SelectingHeroes")
selection.Start()
local draft=gui:WaitForChild("HeroSelection"):WaitForChild("Frame"):WaitForChild("Draft")
local screen=gui:WaitForChild("MatchResults")
local panel=screen:WaitForChild("Shade"):WaitForChild("Results")
local function frame()
	now+=.2
	run.Heartbeat:Fire()
end
local initial,initialListeners
local function liveListeners()
	local n=0
	for item in live do
		for _,evt in item.signals do n+=evt.listeners() end
		for _,evt in item do
			if type(evt)=="table" and type(evt.listeners)=="function" then n+=evt.listeners() end
		end
	end
	return n
end
local modes={"SingleLane","SingleLane","Arena","SingleLane","Arena","Arena","SingleLane","SingleLane","Arena","SingleLane"}
local actions={"Replay","Quick","Village","Search","Replay","Village","Replay","Quick","Village","Search"}
for epoch,mode in modes do
	state:SetAttribute("RoundId",epoch)
	state:SetAttribute("Phase","SelectingHeroes")
	state:SetAttribute("DraftEnds",now+25)
	lobby:SetAttribute("Mode",mode)
	player:SetAttribute("HeroChosenRound",nil)
	player:SetAttribute("TeamId","Blue")
	workspace:SetAttribute("TrainingSize",if mode=="Arena" then 4 else 2)
	frame()
	local opponent=draft:WaitForChild("Red")
	assert(draft:WaitForChild("Confirm").TextScaled and draft:WaitForChild("Hint").TextScaled)
	assert(draft:WaitForChild("Notice").TextScaled and opponent:WaitForChild("Ready").TextScaled)
	assert(draft:WaitForChild("Details"):WaitForChild("Description").TextScaled)
	assert(not opponent:WaitForChild("Player").TextScaled and not opponent:WaitForChild("Hero").TextScaled)
	assert(opponent:WaitForChild("Ready").Text=="ТРЕНИРОВКА")
	assert(opponent:WaitForChild("Player").Text==(if mode=="Arena" then "Противники · 3 бота" else "Противник · бот"))
	assert(opponent:WaitForChild("Hero").Text==(if mode=="Arena" then "Гай, Неджи, Забуза" else "Гай"))
	local ready=posted[#posted]
	assert(ready[1]=="HeroSelection" and ready[4]=="Ready" and not ready[2] and ready[3]==epoch)
	local draftExit=draft:WaitForChild("ExitTraining")
	assert(draftExit.Visible)
	click(draftExit)
	assert(posted[#posted][2]=="ExitTraining" and posted[#posted][3]==epoch)
	if epoch==1 then assert(draft:WaitForChild("Roster"):WaitForChild("Madara"):WaitForChild("Selected").Visible) end
	player:SetAttribute("DraftReadyRound",epoch)
	assert(string.find(draft:WaitForChild("Notice").Text,"25 с",1,true))
	local roster=draft:WaitForChild("Roster")
	local card=roster:WaitForChild("Sasuke")
	local taken=card:WaitForChild("Portrait"):WaitForChild("Taken")
	local confirm=draft:WaitForChild("Confirm")
	assert(not taken.Visible,"stale pick from the previous match")
	state:SetAttribute("DraftPick_Red_Sasuke",epoch)
	frame()
	assert(not taken.Visible and card.Selectable,"an opponent cannot block the portrait")
	click(card)
	assert(posted[#posted][2]=="Sasuke" and posted[#posted][4]=="Highlight")
	state:SetAttribute("DraftPick_Blue_Sasuke",epoch)
	local unchanged=#posted
	click(confirm)
	if mode=="SingleLane" then
		assert(#posted==unchanged,"stale button confirmed an occupied hero before the next frame")
		frame()
		assert(taken.Visible and not card.Selectable and not confirm.Active)
		assert(confirm.Text=="Героя уже выбрал союзник" and draft:WaitForChild("Hint").Text:find("свободного"))
		assert(draft:WaitForChild("Notice").Text:find("В команде герои не повторяются"))
		click(card)
		click(confirm)
		assert(#posted==unchanged,"occupied hero sent a request")
	else
		assert(posted[#posted][4]=="Confirm" and posted[#posted][2]=="Sasuke","Arena mirror blocked")
		hero.OnClientEvent:Fire(false,"retry",epoch)
		frame()
		assert(not taken.Visible and card.Selectable and confirm.Active)
	end
	draft:WaitForChild("Roster"):WaitForChild("Neji").Activated:Fire()
	local highlight=posted[#posted]
	assert(highlight[2]=="Neji" and highlight[3]==epoch and highlight[4]=="Highlight")
	now+=20
	frame()
	assert(string.find(draft:WaitForChild("Notice").Text,"Автовыбор",1,true))
	assert(confirm.Active,"replacement hero must be selectable")
	draft:WaitForChild("Confirm").Activated:Fire()
	assert(posted[#posted][4]=="Confirm" and posted[#posted][3]==epoch)
	hero.OnClientEvent:Fire(false,"OLD",epoch-1)
	player:SetAttribute("HeroChosenRound",epoch)
	state:SetAttribute("MatchMode",mode)
	state:SetAttribute("Phase","InProgress")
	map:SetAttribute("BattlefieldMode",mode)
	map:SetAttribute("BattlefieldReady",true)
	assert(mounted==cleaned)
	if mode=="SingleLane" then
		map:SetAttribute("StageRoundId",epoch)
		assert(mounted==cleaned+1)
	end
	frame()
	assert(not player:GetAttribute("HeroSelectionOpen") and not screen.Enabled)
	player:SetAttribute("TrainingObjective",0)
	guide(true,now)
	assert(guideGui.Enabled)
	local field=lesson.preference(mode)
	if epoch==1 or epoch==3 then
		assert(hint.Visible and toggle.Text=="Пропустить")
		for _,size in {xy.new(1600,900),xy.new(932,366),xy.new(568,275),xy.new(370,780)} do
			guideGui.AbsoluteSize=size
			input.PreferredInput=if size.X>=1000 then "Desktop" else "Touch"
			guide(true,now)
			assert(hint.Text:find(if input.PreferredInput=="Desktop" then "W A S D" else "стик"))
			assert(bar.Size[1]<=size.X and bar.Position[4]+bar.Size[2]<=size.Y)
			assert(toggle.Position[1]+toggle.Size[1]<=exit.Position[1] and exit.Position[1]+exit.Size[1]<=bar.Size[1])
			if size.X==932 then
				player:SetAttribute("MeleeLockBottom",112)
				guide(true,now)
				assert(bar.Position[4]==66,"duplicate top bar inset")
				player:SetAttribute("MeleeLockBottom",nil)
			end
		end
		stick.InputBegan:Fire(first)
		click(toggle)
		guide(true,now)
		assert(not hint.Visible and toggle.Text=="Обучение" and player:GetAttribute(field)=="Skipped")
		-- The previous result-only receipt had no settings. A late profile
		-- restores the endpoint and flushes the queued edit exactly once.
		if epoch==3 then account.OnClientEvent:Fire(sample) end
		assert(posted[#posted][2]=="Preference" and posted[#posted][3]==field and posted[#posted][5]=="Skipped")
		click(toggle)
		guide(true,now)
		assert(hint.Visible and controls.sample(true)>.8,"tutorial tap stole movement")
		for _,action in {"Move","Attack","Cancel","Cast"} do
			lesson.observe(action)
			guide(true,now)
		end
		assert(hint.Text:find(if mode=="Arena" then "артефакт" else "крипов"))
		player:SetAttribute("TrainingObjective",1)
		guide(true,now)
		assert(player:GetAttribute(field)=="Completed" and hint.Text=="Обучение пройдено!")
		assert(posted[#posted][2]=="Preference" and posted[#posted][3]==field and posted[#posted][5]=="Completed")
		click(toggle)
		guide(true,now)
		assert(hint.Visible and lesson.nextStep(1)=="Move")
		click(toggle)
		guide(true,now)
		assert(not hint.Visible and player:GetAttribute(field)=="Completed" and controls.sample(true)>.8)
		input.TouchEnded:Fire(first)
	else
		assert(not hint.Visible and toggle.Text=="Обучение","replay reopened completed tutorial")
		local replay="Replay"..field
		-- Delayed preferences must replay just this training once. A skip
		-- cannot discard the previous completion.
		settings.set(replay,true)
		guide(true,now)
		assert(hint.Visible and player:GetAttribute(replay)==false,"replay did not consume its marker")
		lesson.observe("Move")
		guide(true,now)
		assert(lesson.nextStep(0)=="Attack","replay restarted each tick")
		lesson.observe("Attack")
		lesson.observe("Cancel")
		input.PreferredInput="Touch"
		guide(true,now)
		assert(hint.Text:find("веере"))
		for _,key in {"TouchSkillHeld","MeleeAiming","StatsOpen"} do
			player:SetAttribute(key,true)
			guide(true,now)
			assert(not guideGui.Enabled,"tutorial covers aiming or settings")
			player:SetAttribute(key,nil)
		end
		guide(true,now)
		assert(guideGui.Enabled)
		click(toggle)
		guide(true,now)
		assert(not hint.Visible and player:GetAttribute(field)=="Completed","replay erased completion")
	end
	player:SetAttribute("ShopOpen",true)
	guide(true,now)
	assert(not guideGui.Enabled,"training exit overlaps the shop inventory tab")
	local sent=#posted
	exit.Activated:Fire()
	assert(#posted==sent,"a late exit tap must not leave training from the shop")
	player:SetAttribute("ShopOpen",nil)
	guide(true,now)
	assert(guideGui.Enabled and exit.Visible,"training exit did not return after the shop closed")
	click(exit)
	assert(posted[#posted][2]=="ExitTraining" and posted[#posted][3]==epoch)
	guide(false,now)
	assert(not guideGui.Enabled)
	local entries=create("Results",state)
	local row=create("Folder",entries)
	for key,value in {UserId=901,Name="First",Won=true,Kills=2,Deaths=1,Assists=3,Damage=700,Rank=1,HeroId="Neji",TeamId="Blue"} do row:SetAttribute(key,value) end
	local bot=create("Folder",entries)
	for key,value in {UserId=-1000001,Name="Гай · Бот",Bot=true,Rank=2,TeamId="Red",HeroId="Guy"} do bot:SetAttribute(key,value) end
	for key,value in {Phase="Finished",FinishReason=if mode=="Arena" then "Time" else "Throne",
		Winner="Blue",Standings="stats",ReplayAvailable=true,ReplayVotes=0,ReplayRequired=1,StartedAt=now-90,FinishedAt=now,ResultsEnds=now+25} do
		state:SetAttribute(key,value)
	end
	update(true,now)
	assert(not screen.Enabled,"stale result must not flash")
	entries:SetAttribute("RoundId",epoch)
	entries:SetAttribute("Winner","Blue")
	entries:SetAttribute("Count",2)
	assert(mounted==cleaned)
	-- Studio iPhone 7, stale screen size until first render.
	screen.AbsoluteSize=xy.new(1280,720)
	workspace.CurrentCamera.ViewportSize=xy.new(666,374)
	update(true,now)
	local initialScale=panel:WaitForChild("UIScale").Scale
	assert(initialScale*panel.Size[1]<=666 and initialScale*panel.Size[2]<=316,"mobile results clipped on open")
	workspace.CurrentCamera.ViewportSize=xy.new(1600,900)
	for _,size in {xy.new(1600,900),xy.new(932,366),xy.new(568,275),xy.new(370,780)} do
		screen.AbsoluteSize=size
		update(true,now)
		assert(screen.Enabled and panel:WaitForChild("ResultText").Text=="ПОБЕДА")
		assert(string.find(panel:WaitForChild("Contribution").Text,"2 / 1 / 3",1,true))
		local zoom=panel:WaitForChild("UIScale").Scale
		if mode~="Arena" then assert(panel.Size[2]<=300,"excessive height for 1 vs 1") end
		local line=panel:WaitForChild("Table"):WaitForChild("Row2")
		assert(line:WaitForChild("Cell2").Text=="Гай · Бот","duplicate bot label")
		assert(zoom*panel.Size[1]<=size.X and zoom*panel.Size[2]<=size.Y)
		local right=0
		for _,key in {"Replay","ChangeMode","Village"} do
			local button=panel:WaitForChild(key)
			assert(button.Position[1]>=right and button.Position[2]+button.Size[2]<=panel.Size[2])
			right=button.Position[1]+button.Size[1]
			assert(right<=panel.Size[1])
		end
	end
	if mode=="Arena" then
		assert(panel:WaitForChild("Podium").Visible)
		panel:WaitForChild("Toggle").Activated:Fire()
		assert(panel:WaitForChild("Table").Visible)
	end
	local progress=panel:WaitForChild("Progress")
	assert(not progress.Visible,"training must hide rewards")
	state:SetAttribute("RewardsPaused",true)
	update(true,now)
	assert(not panel:WaitForChild("Quick").Visible and panel:WaitForChild("Replay").Active,"training replay remains available")
	workspace:SetAttribute("TrainingSize",nil)
	update(true,now)
	local countBefore=#posted
	for _,key in {"Replay","Quick","Search"} do
		local hidden=panel:WaitForChild(key)
		assert(not hidden.Visible)
		hidden.Activated:Fire()
	end
	assert(#posted==countBefore and panel:WaitForChild("Village").Visible)
	assert(panel:WaitForChild("Votes").Text=="Сбой сохранения. Доступны тренировки")
	state:SetAttribute("RewardsPaused",false)
	guide(true,now)
	assert(not guideGui.Enabled,"guide outside training")
	account.OnClientEvent:Fire(snapshot(epoch-1))
	update(true,now)
	assert(progress.Visible and not progress.Active and progress.Text=="Сохранение…","stale receipt")
	local ineligible=snapshot(epoch)
	ineligible.result.eligible=false
	account.OnClientEvent:Fire(ineligible)
	update(true,now)
	assert(not progress.Active and progress.Text=="Без наград")
	account.OnClientEvent:Fire(snapshot(epoch))
	for _,size in {xy.new(1600,900),xy.new(932,366),xy.new(568,275),xy.new(370,780)} do
		screen.AbsoluteSize=size
		update(true,now)
		local scale=panel:WaitForChild("UIScale").Scale
		assert(scale*panel.Size[1]<=size.X and scale*panel.Size[2]<=size.Y)
		local rewards=panel:WaitForChild("Rewards")
		assert(progress.Position[2]+progress.Size[2]<=rewards.Position[2])
		assert(rewards.Position[2]+rewards.Size[2]<panel:WaitForChild("Replay").Position[2])
	end
	assert(progress.Active and progress.Text:find("Жетоны") and progress.Text:find("До следующего уровня"))
	progress.Activated:Fire()
	local rewards=panel:WaitForChild("Rewards")
	assert(rewards.Visible and rewards:FindFirstChild("Milestones") and rewards:FindFirstChild("Gain"))
	assert(not panel:WaitForChild("Table").Visible and not panel:WaitForChild("Podium").Visible)
	for _,key in {"Quick","Search","Replay","Village"} do assert(panel:WaitForChild(key).Visible) end
	local action=actions[epoch]
	local before=#posted
	local button=panel:WaitForChild(action)
	button.Activated:Fire()
	assert(#posted==before+1 and posted[#posted][2]==action and posted[#posted][3]==epoch)
	state:SetAttribute("Phase","WaitingForPlayers")
	map:SetAttribute("StageRoundId",nil)
	frame()
	update(false,now)
	button.Activated:Fire()
	assert(not screen.Enabled and #posted==before+1 and #panel:WaitForChild("Table"):GetChildren()==0)
	entries:Destroy()
	initial=initial or count()
	assert(count()==initial,"client instance count grew across rounds")
	-- Advance the controller clock, with no real renderer, network or physics.
	for tick=1,300 do
		frame()
		update(false,now)
		if tick==30 or tick==300 then
			local listeners=liveListeners()
			initialListeners=initialListeners or listeners
			assert(listeners==initialListeners and count()==initial and not timer and mounted==cleaned)
			print("PASS client cleanup",epoch,mode,"seconds",tick/5,"objects",count(),"listeners",listeners)
		end
	end
end
local cancelled=create("Results",state)
cancelled:SetAttribute("RoundId",#modes+1)
cancelled:SetAttribute("Count",0)
cancelled:SetAttribute("Winner","")
state:SetAttribute("RoundId",#modes+1)
state:SetAttribute("FinishReason","Cancelled")
state:SetAttribute("Phase","Finished")
state:SetAttribute("RewardsPaused",true)
state:SetAttribute("StartBlocked",true)
update(true,now)
assert(panel:WaitForChild("Reason").Text=="Старт отменён из-за сбоя сохранения")
assert(not panel:WaitForChild("Replay").Active)
state:SetAttribute("RewardsPaused",false)
state:SetAttribute("StartBlocked",nil)
update(true,now)
panel:WaitForChild("Replay").Activated:Fire()
assert(posted[#posted][2]=="Search" and posted[#posted][3]==#modes+1)
assert(mounted==6 and cleaned==6)
print("PASS round client controls: independent touch identities, tutorial skip/replay/exit, profile, tasks, seals, 4 viewports, draft, receipts, replay, cancellation, 6 field mounts/cleanups")

-- Isolate queue controls from the other mounted screens. Reuse the same
-- attribute, signal, and UI doubles as the results and lobby tests above.
do
	local visitor=create("Player")
	local playerGui=create("PlayerGui",visitor)
	local leave=endpoint(lobby,"Leave")
	shared.Game.TreeRun=runnerRules
	shared.Game.VillageQueue=villageRules
	Color3.fromHex=tint
	script.Parent.TreeRunView={new=function() return noop end}
	local function slot()
		local current={}
		function current:Connect(fn)
			assert(not current.fn)
			current.fn=fn
			return {Disconnect=function() current.fn=nil end}
		end
		return current
	end
	local render,key=slot(),slot()
	local game={
		GetService=game.GetService, ReplicatedStorage=rs, Players={LocalPlayer=visitor}, TeleportService={},
		RunService={RenderStepped=render,IsStudio=function() return true end},
		UserInputService={InputBegan=key,PreferredInput="Touch"},
	}
	local runner=(function()
-- LOAD QueueRunner
	end)()
	visitor:SetAttribute("InVillage",true)
	runner.Start()
	local before=count()
	for cycle=1,10 do
		visitor:SetAttribute("QueueMode","SingleLane")
		visitor:SetAttribute("QueueSize",6)
		visitor:SetAttribute("QueueSince",now)
		visitor:SetAttribute("QueueStatus","Searching")
		local card=playerGui:WaitForChild("QueueRunner"):WaitForChild("Backdrop"):WaitForChild("Run")
		local cancel,retry=card:WaitForChild("Leave"),card:WaitForChild("Retry")
		assert(cancel.Visible and not retry.Visible)
		local toggle=card:WaitForChild("Toggle")
		local forest=card:WaitForChild("Forest")
		local beforeToggle=#posted
		for _,area in {xy.new(280,430),xy.new(480,232),xy.new(568,275),xy.new(844,390),xy.new(1024,768),
			xy.new(1366,768),xy.new(1920,1080),xy.new(2560,1080)} do
			card.Parent.AbsoluteSize=area
			card.Parent:GetPropertyChangedSignal("AbsoluteSize"):Fire()
			local zoom=card:WaitForChild("UIScale").Scale
			assert(zoom*card.Size[1]<=area.X+.01 and zoom*card.Size[2]<=area.Y+.01)
			for _,name in {"Leave","Retry","Wait","Both","Practice","PracticeArena","PracticeValley","Toggle","Alternative","Expand"} do
				local control=card:WaitForChild(name)
				assert(control.Size[2]*zoom>=39.99,name)
				assert(control.Position[1]>=0 and control.Position[2]>=0 and control.Position[1]+control.Size[1]<=960)
				assert(control.Position[2]+control.Size[2]<=card.Size[2])
			end
			local jump=card:WaitForChild("Jump")
			assert(jump.Position[2]+jump.Size[2]<toggle.Position[2])
		end
		toggle.Activated:Fire()
		assert(not forest.Visible and beforeToggle==#posted)
		toggle.Activated:Fire()
		assert(forest.Visible)
		lobby:SetAttribute("WaitingArena4",3)
		now+=16
		render.fn(.3)
		local other=card:WaitForChild("Alternative")
		assert(other.Visible and not forest.Visible and not card:WaitForChild("Practice").Visible)
		other.Activated:Fire()
		assert(posted[#posted][2]=="Alternative" and posted[#posted][3]=="Arena" and posted[#posted][4]==4)
		now+=15
		render.fn(.3)
		card:WaitForChild("Practice").Activated:Fire()
		assert(card:WaitForChild("PracticeArena").Visible and #posted==beforeToggle+1)
		card:WaitForChild("PracticeArena").Activated:Fire()
		assert(posted[#posted][2]=="Practice" and posted[#posted][5]==visitor:GetAttribute("QueueSince"))
		cancel.Activated:Fire()
		assert(posted[#posted][1]==leave.Name and posted[#posted].n==1)
		visitor:SetAttribute("QueueStatus","Departing")
		render.fn(.11)
		assert(not cancel.Visible and not retry.Visible)
		visitor:SetAttribute("QueueRetry",cycle)
		visitor:SetAttribute("QueueStatus","Retry")
		render.fn(.11)
		assert(cancel.Visible and retry.Visible and cancel.Text=="Отменить" and retry.Text=="Повторить")
		assert(retry.Position[1]+retry.Size[1]<cancel.Position[1] and cancel.Position[1]+cancel.Size[1]<=card.Size[1])
		for _,button in {retry,cancel} do
			button.Activated:Fire()
			assert(posted[#posted][2]==(if button==retry then "Retry" else "Cancel") and posted[#posted][3]==cycle)
		end
		visitor:SetAttribute("QueueStatus",nil)
		assert(not key.fn and not render.fn and count()==before)
	end
	print("PASS queue controls, distinct retry/cancel, prompt token and ten render/input cleanups and quick alternatives")
end
