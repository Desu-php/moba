--!nocheck
-- Injected by run-round-client.ps1. These are the production controllers;
-- doubles supply input identities, player/state replication, clock and UI primitives.
-- Pixel rendering, real gestures and teleports still require an engine/device.
local function noop() end
local function require(module) return assert(module) end
local now=500
local os={clock=function() return now end}
local task={spawn=function(fn,...) fn(...) end,wait=function() error("unexpected wait") end}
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
local UDim2={new=tuple,fromOffset=tuple,fromScale=tuple}
local UDim={new=tuple}
local color={Lerp=noop}
local function tint() return color end
local Color3={fromRGB=tint,new=tint}
local ColorSequence,TweenInfo={new=tuple},{new=tuple}
local function signal()
	local callbacks={}
	return {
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
shared.Config={VillageLobby={Pads={},Origin=vector.zero},Battlefields={Cards={}},HeroConfig={Heroes={}}}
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
player:SetAttribute("RejoinEnds",now+60)
frames.VillageBanners()
assert(returnButton.Visible)
returnButton.Activated:Fire(second)
input.TouchEnded:Fire(second)
assert(#posted==1 and posted[1][1]=="Rejoin" and controls.sample(true)>.8,"second finger stole movement")
input.TouchEnded:Fire(first)
assert(controls.sample(true)==0)
now+=61
frames.VillageBanners()
assert(not returnButton.Visible)
returnButton.Activated:Fire()
assert(#posted==1)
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
local initial
for epoch,mode in {"SingleLane","SingleLane","Arena","SingleLane"} do
	state:SetAttribute("RoundId",epoch)
	state:SetAttribute("Phase","SelectingHeroes")
	state:SetAttribute("DraftEnds",now+25)
	lobby:SetAttribute("Mode",mode)
	player:SetAttribute("HeroChosenRound",nil)
	player:SetAttribute("TeamId","Blue")
	workspace:SetAttribute("TrainingSize",if mode=="Arena" then 4 else 2)
	frame()
	local opponent=draft:WaitForChild("Red")
	assert(opponent:WaitForChild("Ready").Text=="ТРЕНИРОВКА")
	assert(opponent:WaitForChild("Player").Text==(if mode=="Arena" then "Противники · 3 бота" else "Противник · бот"))
	assert(opponent:WaitForChild("Hero").Text==(if mode=="Arena" then "Гай, Неджи, Забуза" else "Гай"))
	local ready=posted[#posted]
	assert(ready[1]=="HeroSelection" and ready[4]=="Ready" and not ready[2] and ready[3]==epoch)
	player:SetAttribute("DraftReadyRound",epoch)
	assert(string.find(draft:WaitForChild("Notice").Text,"25 с",1,true))
	draft:WaitForChild("Roster"):WaitForChild("Neji").Activated:Fire()
	local highlight=posted[#posted]
	assert(highlight[2]=="Neji" and highlight[3]==epoch and highlight[4]=="Highlight")
	now+=20
	frame()
	assert(string.find(draft:WaitForChild("Notice").Text,"Автовыбор",1,true))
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
	local action=({"Replay","ChangeMode","Village","Replay"})[epoch]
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
end
local cancelled=create("Results",state)
cancelled:SetAttribute("RoundId",5)
cancelled:SetAttribute("Count",0)
cancelled:SetAttribute("Winner","")
state:SetAttribute("RoundId",5)
state:SetAttribute("FinishReason","Cancelled")
state:SetAttribute("Phase","Finished")
update(true,now)
panel:WaitForChild("Replay").Activated:Fire()
assert(posted[#posted][2]=="Search" and posted[#posted][3]==5)
assert(mounted==3 and cleaned==3)
print("PASS round client controls: independent touch identities, draft ready/highlight/confirm, 4 viewports, results/actions, cancellation, 3 field mounts/cleanups")
