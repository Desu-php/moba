--!nocheck
-- Run via run-mobile-selector.ps1. The form/menu resolvers, HUD widgets
-- and keyboard dispatch are real. Signals, time, art and server calls are local.
local A={
	SimpleAbilityKit=require("../src/shared/Abilities/SimpleAbilityKit"),
	HeroAbilityProgression=require("../src/shared/Abilities/HeroAbilityProgression"),
	NarutoMenu=require("../src/shared/Abilities/NarutoMenu"),
	NarutoExtraCatalog=require("../src/shared/Abilities/NarutoExtraCatalog"),
	SasukeLightningMenu=require("../src/shared/Abilities/SasukeLightningMenu"),
	SasukeFireMenu=require("../src/shared/Abilities/SasukeFireMenu"),
	SasukeEyesMenu=require("../src/shared/Abilities/SasukeEyesMenu"),
	SasukeDefinitions=require("../src/shared/Abilities/SasukeDefinitions"),
	NagatoDefinitions=require("../src/shared/Abilities/NagatoDefinitions"),
	GuyDefinitions=require("../src/shared/Abilities/GuyDefinitions"),
	ObitoDefinitions=require("../src/shared/Abilities/ObitoDefinitions"),
	NejiDefinitions=require("../src/shared/Abilities/NejiDefinitions"),
	ZabuzaDefinitions=require("../src/shared/Abilities/ZabuzaDefinitions"),
	MadaraDefinitions=require("../src/shared/Abilities/MadaraDefinitions"),
	KakashiDefinitions=require("../src/shared/Abilities/KakashiDefinitions"),
	ItachiDefinitions=require("../src/shared/Abilities/ItachiDefinitions"),
}
local H=require("../src/client/Controllers/HUDLayout")
local Overlay=require("../src/client/Controllers/CombatOverlay")
local layout=require("../src/client/Controllers/TouchLayout")
local iconKey=require("../src/client/Controllers/AbilityIconKey")
local loadout=require("../src/client/Controllers/TouchLoadout")
local function noop() end
local function yes() return true end
local function zero() return 0,0 end
local function ready() return nil,0,0,0 end
local t=300
local os={clock=function() return t end}
local workspace={GetServerTimeNow=os.clock}
local objects,connections,keys=0,0,0
local function signal()
	local list={}
	return {
		Connect=function(_,fn) table.insert(list,fn);connections+=1 end,
		Fire=function(_,...)
			for _,fn in list do fn(...) end
		end,
	}
end
local function xy(x,y) return {X={Offset=x or 0},Y={Offset=y or 0}} end
local UDim2={fromOffset=xy,fromScale=xy,new=function(_,x,_,y) return xy(x,y) end}
local Vector2,UDim,TweenInfo={new=xy},{new=xy},{new=xy}
local function shade() return {Lerp=shade} end
local ColorSequence,Color3={new=shade},{new=shade,fromRGB=shade}
local Enum=setmetatable({PreferredInput={Touch="Touch"},UserInputType={Touch="Touch"}},{__index=function() return {} end})
local methods={}
local mt={__index=methods,__newindex=function(self,k,v)
	if k=="Parent" then table.insert(v.children,self) end
	rawset(self,k,v)
end}
function methods:GetAttribute(k) return self.attr[k] end
function methods:GetAttributeChangedSignal(k)
	self.signals[k]=self.signals[k] or signal()
	return self.signals[k]
end
methods.GetPropertyChangedSignal=methods.GetAttributeChangedSignal
function methods:SetAttribute(k,v)
	if self.attr[k]==v then return end
	self.attr[k]=v
	self:GetAttributeChangedSignal(k):Fire()
end
function methods:FindFirstChild(name)
	for _,v in self.children do if v.Name==name then return v end end
end
function methods:FindFirstChildOfClass(kind)
	for _,v in self.children do if v.ClassName==kind then return v end end
end
function methods:IsA(kind) return self.ClassName==kind end
function methods:GetChildren() return self.children end
function methods:ClearAllChildren() table.clear(self.children) end
function methods:WaitForChild(k) return assert(self:FindFirstChild(k),k) end
local Instance={}
function Instance.new(kind,parent)
	objects+=1
	local obj=setmetatable({Name=kind,ClassName=kind,Visible=true,attr={},signals={},children={},Activated=signal()},mt)
	if parent then obj.Parent=parent end
	return obj
end
local player=Instance.new("Player")
player.Character=Instance.new("Model")
player.CharacterRemoving=signal()
local hp=Instance.new("Humanoid",player.Character)
hp.Health=100
local state=Instance.new("HeroState",player)
local input=Instance.new("Input")
input.InputBegan=signal()
input.IsKeyDown=noop
input.GetFocusedTextBox=noop
input.PreferredInput="Touch"
local run={Heartbeat=signal()}
local services={Players={LocalPlayer=player},GuiService={},RunService=run,UserInputService=input,
	ReplicatedStorage={Shared={Abilities=A}},TweenService={Create=function() return {Play=noop} end}}
local game={GetService=function(_,key) return assert(services[key],key) end,ReplicatedStorage=services.ReplicatedStorage}
local function require(x) return assert(x,"unexpected dependency") end
local current,level="",1
local clicked=0
local function cast() clicked+=1 end
local function unlocked(id) return A.HeroAbilityProgression.unlocked(current,id,level) end
local function touch() return input.PreferredInput=="Touch" end
local bound={}
local function primary(button)
	local options,book=bound[button].resolve()
	if not book then return nil end
	local i=loadout.primary(current,button:GetAttribute("SkillIndex"),options,player.Character:GetAttribute("MadaraForm") or 0,unlocked)
	return if i then options[i].id else nil
end
local round=signal()
local modules={
	Parent={Localization={set=function(target,s) target.Text=s end,source=function(target) return target.Text end}},
	HUDLayout=H,AbilityIconKey=iconKey,CombatOverlay=Overlay,
	AbilityController={IsUnlocked=unlocked,CancelCloneCommand=noop,SelectedAbility=noop,AbilityUnavailable=noop,Cost=zero,
		Cooldown=zero,QuickStatus=ready,TouchStatus=ready,Remaining=zero,CheckCast=yes,Rejection=noop,PreparingQuickCast=noop,
		TryCast=cast,QuickCast=cast,Command=cast},
	AbilityDescriptions={},AbilityTargeting={},AbilityPointerInput={hudClick=yes},
	AbilityTooltip={new=function() return {hovered=noop} end},
	TouchSkills={enabled=touch,busy=noop,cover=primary,bind=function(b,blocked,resolve,desktop)
		bound[b]={blocked=blocked,resolve=resolve,desktop=desktop}
	end},
	RoundController={Watch=function(fn) round:Connect(fn) end,Accepts=yes,Current=zero},
	HUDIcons={update=noop,paint=noop},CooldownOverlay={update=noop},
}
local script={Parent=modules}
modules.MobaHUDView=(function()
-- VIEW_UNDER_TEST
end)()
local view=modules.MobaHUDView
local original=view.bookSkill
view.bookSkill=function(...)
	keys+=1
	return original(...)
end
modules.BookCooldowns=(function()
-- COOLDOWNS_UNDER_TEST
end)()
modules.NagatoBookController=(function()
-- BOOKS_UNDER_TEST
end)()
modules.NarutoMenuController=(function()
-- MENU_UNDER_TEST
end)()
modules.SasukeLightningController=(function()
-- LIGHTNING_UNDER_TEST
end)()
local family=(function()
-- FAMILY_UNDER_TEST
end)()
local panel=Instance.new("Frame")
view.label(panel,"AbilityStatus",xy(),xy(),14).Visible=false
view.label(panel,"ItemTooltip",xy(),xy(),14).Visible=false
family.Start(panel)
print("Family mount",objects,"instances",connections,"connections",keys,"desktop keys")
local baselineKeys=keys
local function frame()
	t+=.2
	run.Heartbeat:Fire(.2)
end
local function selectKit(hero,n,attrs)
	current,level=hero,n
	player:SetAttribute("HeroId",current)
	table.clear(player.Character.attr)
	for k,v in attrs or {} do player.Character:SetAttribute(k,v) end
	local ranks={}
	A.HeroAbilityProgression.apply(ranks,current,level)
	table.clear(state.attr)
	for id,rank in ranks do state:SetAttribute("Rank_"..id,rank) end
	state:SetAttribute("Level",level)
	frame()
end
local roster={
	OrangeNinja={{SageTechniquesReady=true},{KcmActive=true,KcmRank=1},{KcmActive=true,KcmRank=2},
		{KuramaActive=true},{RasenganHeld=true,RasenganVariant="Rasenshuriken"},{KcmActive=true,KcmRank=2,RasenganHeld=true,RasenganVariant="PlanetaryRasengan"}},
	Sasuke={{ChidoriHeld=true},{SusanooForm=1},{SusanooForm=2},{SusanooForm=3},{KirinReadyAt=1,KirinUntil=100000}},
	Kakashi={{KakashiBuried=true},{KakashiEyeActive=true},{KakashiEyeActive=true,KakashiMangekyoActive=true}},
	Obito={{ObitoDimension=true},{ObitoPhase=true}},Nagato={{SoulMode=2},{SoulMode=3}},
	Itachi={{ItachiEye=true},{ItachiMS=true},{ItachiDecoy=true},{ItachiForm=1},{ItachiForm=2}},
	Zabuza={{ZabuzaMist=true},{ZabuzaDemon=true}},Neji={{NejiForward=true},{NejiCast="NejiSpin"}},
	Guy={},Madara={{MadaraForm=1},{MadaraForm=2},{MadaraForm=3},{KyuinUntil=100000},{ReceiverThrowUntil=100000}},
}
for i=1,8 do table.insert(roster.Guy,{GuyGate=i}) end
local cases,roots,leaves,favorites=0,0,0,0
local function check()
	cases+=1
	local seen={}
	for b,binding in bound do
		if not b.Visible then continue end
		local index=b:GetAttribute("SkillIndex")
		assert(not seen[index] and index>=1 and index<=7,b.Name)
		seen[index]=true
		local list,book=binding.resolve()
		assert(#list>0 and #list<=10,current..":"..b.Name)
		roots+=1
		if book then
			local pin=primary(b)
			assert(pin and unlocked(pin),current..":"..b.Name)
			assert(loadout.find(current,list,pin))
			local x,y=layout.mobileSlot(index)
			local scale=layout.metrics(568,320)
			local fan=layout.branch(568,320,568-x*scale,320-y*scale,#list)
			for i,entry in list do
				local leaf=fan.leaves[i]
				assert(layout.hit(fan,leaf.x,leaf.y)==i,entry.id)
				leaves+=1
				for slot=1,2 do
					local key=loadout.assign(current,index,entry.id,slot)
					local saved=loadout.favorite(current,slot)
					loadout.restore(current,{Favorites={[tostring(slot)]=saved}})
					local recovered=loadout.favorite(current,slot)
					assert(recovered.group==index and recovered.id==key and loadout.find(current,list,recovered.id),entry.id)
					favorites+=1
				end
				loadout.reset(current)
			end
		end
	end
	assert(next(seen),current.." at level "..level)
	hp.Health=0
	for b,bind in bound do if b.Visible then assert(bind.blocked(),b.Name) end end
	hp.Health=100
end
local heroes=0
for hero,forms in roster do
	heroes+=1
	for _,n in {1,30} do selectKit(hero,n);check() end
	for _,form in forms do selectKit(hero,30,form);check() end
end
assert(heroes==10)
print("Touch families",heroes,"heroes",cases,"level/form cases",roots,"live slots",leaves,"options",favorites,"shortcut restores")
assert(baselineKeys==0 and keys==0,"touch constructed desktop keys")
for _,key in {"Spectating","StatsOpen","ShopOpen","HeroSelectionOpen","DeveloperConsoleOpen"} do
	player:SetAttribute(key,true)
	for b,bind in bound do if b.Visible then assert(bind.blocked(),key) end end
	player:SetAttribute(key,nil)
end
input.PreferredInput="Desktop"
input:GetPropertyChangedSignal("PreferredInput"):Fire()
local prevObjects,prevConnections
for epoch=1,10 do
	round:Fire()
	for hero in roster do
		selectKit(hero,30)
		for b,binding in bound do
			if not b.Visible then continue end
			local _,book=binding.resolve()
			if not book then continue end
			binding.desktop()
			frame()
			local opened
			for _,child in panel:GetChildren() do
				if child:GetAttribute("Spellbook") and child.Visible then
					assert(not opened,"two books open")
					opened=child
				end
			end
			assert(opened,b.Name)
			local pressed=false
			for _,key in opened:GetChildren() do
				if not key:IsA("TextButton") or not key.Visible then continue end
				local before=clicked
				key.Activated:Fire({UserInputType="MouseButton1"})
				assert(clicked==before+1 and opened.Visible,"duplicate cast or closed book "..key.Name)
				pressed=true
				break
			end
			assert(pressed,"empty keyboard book "..b.Name)
			binding.desktop()
			assert(not opened.Visible,"second press did not close book")
		end
	end
	if prevObjects then assert(objects==prevObjects and connections==prevConnections,"replay accumulated GUI or listeners") end
	prevObjects,prevConnections=objects,connections
end
print("PASS desktop books 10 rounds",clicked,"casts",keys,"keys",objects,"instances",connections,"connections")
