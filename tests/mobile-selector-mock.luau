--!nocheck
-- Run with tests/run-mobile-selector.ps1 -LuauDirectory <Luau CLI directory>.
-- Inject the production module so the signal connections and dispatch are
-- exercised unchanged. Geometry, time and the cast/preview sinks are local.
local Layout = require("../src/client/Controllers/TouchLayout")
local now = 0
local os = {clock = function() return now end}
local function noop() end
local mounts,listeners,textUpdates=0,0,0
local function signal()
	local connections = {}
	return {
		Connect = function(_,handler) listeners+=1;table.insert(connections,handler) end,
		Fire = function(_,...)
			for _,handler in connections do handler(...) end
		end,
	}
end
local Vector2 = {}
function Vector2.new(x,y) return setmetatable({X=x,Y=y,Magnitude=math.sqrt(x*x+y*y)},Vector2) end
function Vector2.__sub(a,b) return Vector2.new(a.X-b.X,a.Y-b.Y) end
function Vector2.__add(a,b) return Vector2.new(a.X+b.X,a.Y+b.Y) end
function Vector2.__div(a,n) return Vector2.new(a.X/n,a.Y/n) end
local UDim2 = {new=noop,fromScale=noop,fromOffset=Vector2.new}
local Color3 = {fromRGB=noop}
local Enum = {PreferredInput={Touch="Touch"},UserInputType={Touch="Touch"},
	UserInputState={Cancel="Cancel",End="End"},Font={GothamBold=1}}
local function object()
	local signals, attributes = {}, {}
	local function changed(_,key)
		if not signals[key] then signals[key]=signal() end
		return signals[key]
	end
	return {
		Visible=true,Activated=signal(),InputBegan=signal(),ClearAllChildren=noop,
		GetPropertyChangedSignal=changed,GetAttributeChangedSignal=changed,
		GetAttribute=function(_,key) return attributes[key] end,
		SetAttribute=function(_,key,value) attributes[key]=value end,
	}
end
local player, input, screen = object(), object(), object()
player.CharacterRemoving=signal()
player:SetAttribute("HeroId","Hero")
screen.Enabled=true
screen.AbsolutePosition=Vector2.new(18,-36)
screen.AbsoluteSize=Vector2.new(800,394)
input.TouchMoved, input.TouchEnded, input.WindowFocusReleased=signal(),signal(),signal()
input.PreferredInput="Touch"
local gui={MenuOpened=signal(),GetGuiInset=function() return Vector2.new(0,36) end}
local heartbeat, roundChanged=signal(),signal()
local services={Players={LocalPlayer=player},UserInputService=input,GuiService=gui,RunService={Heartbeat=heartbeat}}
local game={GetService=function(_,key) return assert(services[key],key) end}
local controls, cancel={}, nil
local function widget(parent,name)
	mounts+=1
	local item=object()
	controls[name]=item
	parent[name]=item
	return item
end
local Instance={new=function(class)
	local item=object()
	if class=="TextButton" then cancel=item end
	return item
end}
local calls, preview={}, nil
local changed, stopped, desktop=0,0,0
local sights={}
local unavailable={}
local rejection=nil
local blocked, playing=false,true
local selected=nil
local modules={
	Parent={Localization={set=function(target,source) textUpdates+=1;target.Text=source end}},
	TouchLayout=Layout,
	CombatOverlay=require("../src/client/Controllers/CombatOverlay"),
	TouchLoadout=require("../src/client/Controllers/TouchLoadout"),
	MobaHUDView={frame=widget,label=widget,round=noop,rim=object,fit=noop},
	HUDIcons={draw=noop},
	InputController={
		StopTouchAttack=function() stopped+=1 end,
		ChangeSight=function(direction) table.insert(sights,direction) end,
	},
	AbilityController={
		IsUnlocked=function(id) return not (unavailable[id] and unavailable[id].level) end,
		SelectedAbility=function() return selected end,
		CancelCloneCommand=function() selected=nil end,
		SelectionChanged=function() changed+=1 end,
		TouchStatus=function(id,quick)
			local s=unavailable[quick or id]
			if s then return s.reason,s.left or 0,0,s.level end
			return nil,0,0,nil
		end,
		RejectTouch=function(reason) rejection=reason end,
		ReleaseTouch=function(id,quick,command,delta)
			table.insert(calls,{id=id,quick=quick,command=command,delta=delta})
		end,
	},
	AbilityTargeting={
		IsTargeted=function(id) return id=="Shot" or id=="PlanetaryRasenganAim" or id=="ObitoTravel" end,
		TouchPoint=function(_,delta) return delta or "automatic" end,
		Preview=function(id,point) preview={id=id,point=point} end,
		Clear=function() preview=nil end,
	},
	RoundController={Watch=function(f) roundChanged:Connect(f) end,Accepts=function() return playing end,Current=function() return 3 end},
	ItemThrowInput={selected=noop},
	TrainingLesson=require("../src/client/Controllers/TrainingLesson"),
}
local script={Parent=modules}
local function require(module) return assert(module,"unexpected dependency") end
local function loadBranch()
-- BRANCH_UNDER_TEST
end
modules.TouchBranch=loadBranch()
local function loadSelector()
-- SELECTOR_UNDER_TEST
end
local skills=loadSelector()
local lesson=modules.TrainingLesson
lesson.start(0)
lesson.observe("Move")
lesson.observe("Attack")
skills.mount(screen)
local book, direct=object(), object()
book.AbsoluteSize, direct.AbsoluteSize=Vector2.new(56,56),Vector2.new(56,56)
book.AbsolutePosition, direct.AbsolutePosition=Vector2.new(692,272),Vector2.new(692,272)
local first={id="Charge",name="First",quick="ChargePlan"}
local second={id="Shot",name="Second"}
local third={id="Guard",name="Third"}
local entries={first,second,third}
local function disabled() return blocked end
local function click() desktop+=1 end
skills.bind(book,disabled,function() return entries,true end,click)
skills.bind(direct,disabled,function() return {second},false end,click)

local checks=0
local function check(ok,name)
	assert(ok,name)
	checks+=1
end
local function begin(button)
	local finger={UserInputType="Touch", UserInputState="Begin", Position=Vector2.new(720,300)}
	button.InputBegan:Fire(finger)
	return finger
end
local function move(finger,x,y)
	finger.Position=Vector2.new(x,y)
	input.TouchMoved:Fire(finger)
end
local function toCancel(finger)
	local center=cancel.Position+screen.AbsolutePosition
	move(finger,center.X,center.Y)
end
local function finish(finger,button)
	finger.UserInputState="End"
	input.TouchEnded:Fire(finger)
	button.Activated:Fire(finger)
end
local function tick(seconds)
	now+=seconds or .1
	heartbeat:Fire()
end

local finger=begin(book)
check(skills.busy() and player:GetAttribute("TouchSkillHeld") and stopped==1,"one finger owns selector and suspends attack")
local function leaf(index)
	return controls["Option"..index].Position+screen.AbsolutePosition
end
local function choose(index)
	local p=leaf(index)
	move(finger,p.X,p.Y)
end
check(controls.TouchSelection.Visible and controls.SelectedIcon:GetAttribute("Art")=="Hero:Charge" and controls.Option1.Chosen.Visible,"first usable technique on press")
check(controls.TouchBranch.Visible and controls.Option2.Visible and controls.Option3.Visible,"all siblings visible at once")
check(not controls.Caption and not controls.Name,"techniques use artwork without labels")
move(finger,721,295)
check(#calls==0 and controls.SelectedIcon:GetAttribute("Art")=="Hero:Charge","jitter stays inside dead zone")
finish(finger,book)
finish(finger,book)
check(#calls==1 and calls[1].quick=="ChargePlan" and calls[1].id=="Charge" and desktop==0,"tap commits once")
check(not skills.busy() and not controls.TouchBranch.Visible and not player:GetAttribute("TouchSkillHeld"),"release clears tree")

finger=begin(book)
choose(2)
check(controls.SelectedIcon:GetAttribute("Art")=="Hero:Shot" and preview and preview.point=="automatic","sliding onto a leaf does not turn the shot")
local other=begin(direct)
move(other,450,110)
finish(other,direct)
check(skills.busy() and stopped==2 and #calls==1 and controls.SelectedIcon:GetAttribute("Art")=="Hero:Shot","second touch cannot steal or commit")
choose(1)
check(controls.SelectedIcon:GetAttribute("Art")=="Hero:Charge" and not preview,"switching removes stale preview")
choose(3)
finish(finger,book)
check(#calls==2 and calls[2].id=="Guard" and calls[2].delta==nil,"release directly on any leaf")

finger=begin(book)
choose(2)
tick(.18)
check(controls.AimStick.Visible and not controls.TouchBranch.Visible,"resting on a targeted leaf anchors the stick")
local start=leaf(2)
choose(1)
tick()
check(preview and preview.id=="Shot" and preview.point.X==leaf(1).X-start.X and preview.point.Y==leaf(1).Y-start.Y,"aim across siblings without switching")
finish(finger,book)
check(#calls==3 and calls[3].id=="Shot" and calls[3].delta.X==leaf(1).X-start.X and not preview,"release matches preview")
finger=begin(direct)
move(finger,742,260)
finish(finger,direct)
check(#calls==4 and calls[4].delta.X==22 and calls[4].delta.Y==-40,"direct technique uses full drag from initial press")

finger=begin(book)
choose(2)
toCancel(finger)
check(lesson.nextStep(0)=="Cancel","drag alone cannot confirm tutorial cancellation")
finish(finger,book)
check(lesson.nextStep(0)=="Cast","explicit cancellation completes the aim lesson")
lesson.stop()
check(#calls==4 and not skills.busy(),"cancel zone discards release")
finger=begin(book)
entries={second,third}
finish(finger,book)
check(#calls==4 and changed==1,"changed slot cannot cast a replacement")
entries={{id=first.id,name=first.name,quick="OtherPlan"}}
finger=begin(book)
entries={first,second,third}
finish(finger,book)
check(#calls==4 and changed==2,"same icon cannot commit a different quick cast")

for _,event in {input.WindowFocusReleased,gui.MenuOpened,input:GetPropertyChangedSignal("PreferredInput"),
	player.CharacterRemoving,player:GetAttributeChangedSignal("HeroId"),roundChanged,screen:GetPropertyChangedSignal("AbsoluteSize")} do
	finger=begin(book)
	assert(skills.busy())
	event:Fire()
	finish(finger,book)
	check(not skills.busy() and #calls==4,"interruption suppresses trailing release")
end
finger=begin(book)
finger.UserInputState="Cancel"
tick()
finish(finger,book)
check(not skills.busy() and #calls==4,"system touch cancellation")
finger=begin(book)
blocked=true
finish(finger,book)
blocked=false
check(#calls==4,"modal opening during press")
finger=begin(book)
book.Visible=false
finish(finger,book)
book.Visible=true
check(#calls==4,"hidden slot")
playing=false
begin(book)
playing=true
check(not skills.busy(),"no input outside active round")
selected="ObitoTravel"
begin(book)
tick()
check(not skills.busy() and cancel.Visible,"travel targeting keeps exclusive control")
local px,py=Layout.pendingCancel(screen.AbsoluteSize.X,screen.AbsoluteSize.Y)
check(cancel.Position.X==px and cancel.Position.Y==py,"pending cancel clears the live skill ring")
cancel.Activated:Fire()
check(selected==nil,"cancel button exits manual targeting")
finger=begin(book)
tick(.75)
check(#calls==4 and controls.SelectedIcon:GetAttribute("Art")=="Hero:Charge","stationary long press still waits for release")
finger.Position=leaf(2) -- A fast flick can end before the next TouchMoved.
finish(finger,book)
check(#calls==5 and calls[5].id=="Shot" and calls[5].delta==nil,"release samples final position and uses automatic aim")
entries={{id="PlanetaryRasengan",quick="PlanetaryRasengan",name="Charge"},third}
finger=begin(book)
move(finger,675,260)
tick()
check(preview and preview.id=="PlanetaryRasenganAim","preview the final aimed step, not the charge")
finish(finger,book)
check(#calls==6 and calls[6].quick=="PlanetaryRasengan" and calls[6].delta.X==-45,"preserve aim through quick charge")
entries={second}
finger=begin(book)
move(finger,720,260)
tick()
check(preview and preview.point.Y==-40,"a single unlocked technique accepts a directional drag")
toCancel(finger)
check(not preview,"cancel clears the last target preview")
finish(finger,book)
input.PreferredInput="KeyboardAndMouse"
begin(book)
book.Activated:Fire({UserInputType="MouseButton1"})
check(not skills.busy() and desktop==1 and #calls==6,"desktop path still works")
input.PreferredInput="Touch"
local eye=object()
eye.AbsoluteSize=direct.AbsoluteSize
eye.AbsolutePosition=direct.AbsolutePosition
skills.bind(eye,disabled,function() return {{id="NejiEye",name="Byakugan"}},false end,click)
finger=begin(eye)
move(finger,720,295)
finish(finger,eye)
check(#calls==7 and calls[7].id=="NejiEye" and #sights==0,"tap toggles Byakugan")
for _,dy in {-50,50} do
	finger=begin(eye)
	move(finger,720,300+dy)
	finish(finger,eye)
	check(sights[#sights]==-dy and #calls==7,"vertical swipe selects sight direction without toggling Byakugan")
end
finger=begin(eye)
toCancel(finger)
finish(finger,eye)
check(#sights==2 and #calls==7,"cancel suppresses both actions")
entries={first,second,third}
unavailable.ChargePlan={reason="Level 8",level=8}
unavailable.Guard={left=2.5}
finger=begin(book)
check(controls.Option1.Locked.Tag.Lock.Visible and controls.Option1.Locked.Tag.Requirement.Text=="8"
	and not controls.Option3.Locked.Tag.Lock.Visible and controls.Option3.Locked.Tag.Requirement.Text=="3 с","lock with level or remaining cooldown")
check(controls.Option2.Chosen.Visible and preview and preview.point=="automatic","skip blocked first technique, show aim immediately")
move(finger,746,320)
check(preview.point.X==26 and preview.point.Y==20,"aim default directly without a left lock gesture")
move(finger,720,302)
check(preview.point=="automatic","return to centre restores auto aim")
choose(1)
tick(.4)
check(not preview and not controls.Option1.Chosen.Visible and not controls.Option2.Chosen.Visible and not controls.AimStick.Visible,"locked technique cannot be active")
finish(finger,book)
check(#calls==7 and rejection=="Level 8","release over locked choice cannot cast an alternative")
finger=begin(book)
choose(3)
finish(finger,book)
check(#calls==7 and rejection:find("2.5"),"cooldown rejection")
unavailable.Shot={reason="Low chakra"}
finger=begin(book)
check(not preview and not controls.Option1.Chosen.Visible and not controls.Option2.Chosen.Visible,"all blocked means no active spell")
choose(2)
finish(finger,book)
check(#calls==7 and rejection=="Low chakra","no cast when all locked")
unavailable.Shot=nil
finger=begin(book)
choose(2)
unavailable.Shot={reason="Silenced"}
finish(finger,book)
check(#calls==7 and rejection=="Silenced","availability rechecked at release before next frame")
unavailable={}
entries={first,second,third,first,second,third,first,second,third}
finger=begin(book)
check(controls.Option9.Visible,"largest tree is visible")
choose(8)
local far=leaf(8)
move(finger,far.X+12,far.Y-53)
tick()
finish(finger,book)
check(#calls==8 and calls[8].id=="Shot" and calls[8].delta.X==12 and calls[8].delta.Y==-53,"swipe straight out of outer tier")
entries={first,second,third}
finger=begin(book)
check(not controls.Option9.Visible and not controls.Option4.Visible,"reuse leaves without stale icons")
choose(2)
unavailable.Shot={left=3}
tick()
check(not preview and not controls.Option2.Chosen.Visible,"losing availability clears preview and highlight")
finish(finger,book)
check(#calls==8,"blocked spell is not replaced with a ready one")
unavailable={}
finger=begin(book)
entries={first,{id="Kirin"},third}
tick(.15)
check(controls.Option2.Symbol:GetAttribute("Art")=="Hero:Kirin","charge updates the unselected leaf in place")
choose(2)
entries={first,second,third}
tick(.15)
finish(finger,book)
check(not skills.busy() and #calls==8 and changed==3,"changing the held action cancels rather than casting its replacement")
finger=begin(book)
choose(2)
tick(.2)
choose(1)
unavailable.Shot={reason="Silenced"}
tick(.15)
check(controls.TouchBranch.Visible and not controls.AimStick.Visible,"restore book if selected aim becomes unavailable")
finish(finger,book)
check(#calls==8 and rejection=="Silenced","neighbour under the stick is not selected automatically")
unavailable={}
finger=begin(book)
local before=cancel.Position
choose(2)
tick(.2)
local after=cancel.Position
local reach=(after+screen.AbsolutePosition-leaf(2)).Magnitude
check((before-after).Magnitude>10 and reach>68+Layout.CancelSize/2 and reach<=104.01,"cross follows settled leaf within safe bounds")
toCancel(finger)
tick(.2)
check(not preview and cancel.Position==after,"cancel stays where it was drawn")
finish(finger,book)
check(#calls==8 and not cancel.Visible,"cancel on locked stick never commits")
finger=begin(direct)
local toward=cancel.Position+screen.AbsolutePosition-finger.Position
local edge=finger.Position+toward/(toward.Magnitude/68)
move(finger,edge.X,edge.Y)
check(preview and preview.id=="Shot","full distance aim is safe toward the cross")
toCancel(finger)
move(finger,edge.X,edge.Y)
check(preview and preview.id=="Shot","leaving cancel restores aim")
finish(finger,direct)
check(#calls==9,"release after leaving cancel casts once")
finger=begin(book)
choose(3)
tick(.2)
check(controls.TouchBranch.Visible and not controls.AimStick.Visible,"self cast keeps the other options")
check((cancel.Position+screen.AbsolutePosition-leaf(3)).Magnitude<130,"cancel beside the held self cast")
toCancel(finger)
finish(finger,book)
check(#calls==9,"cancel self cast")
-- A pinned technique is the sole tap action, before and during its cooldown.
player:SetAttribute("HeroId","Madara")
book:SetAttribute("SkillIndex",1)
entries={first,second,third}
modules.TouchLoadout.assign("Madara",1,"Shot",0)
check(skills.cover(book)=="Shot","cover shows pinned technique")
finger=begin(book)
check(preview and preview.id=="Shot" and controls.Option2.Chosen.Visible,"pinned leaf instead of first available")
move(finger,720,232)
finish(finger,book)
check(#calls==10 and calls[10].id=="Shot" and calls[10].delta.Y==-68,"full upward drag from root keeps pin")
unavailable.Shot={left=8}
finger=begin(book)
check(not preview and not controls.Option1.Chosen.Visible and not controls.Option2.Chosen.Visible,"pin stays disabled on cooldown")
finish(finger,book)
check(#calls==10 and rejection:find("8"),"no substitution with a defensive skill")
finger=begin(book)
choose(3)
finish(finger,book)
check(#calls==11 and calls[11].id=="Guard","deliberate swipe still casts ready alternative")
unavailable={}
modules.TouchLoadout.reset("Madara")
book:SetAttribute("SkillIndex",4)
entries={{id="MadaraIllusion"},{id="MadaraSusanoo"},{id="SwordWaves"},{id="SwordCleave"}}
player.Character=object()
finger=begin(book)
check(skills.cover(book)=="MadaraSusanoo","default avatar")
player.Character:SetAttribute("MadaraForm",2)
finish(finger,book)
check(#calls==11 and skills.cover(book)=="SwordWaves","form transition during hold never fires another spell")
finger=begin(book)
finish(finger,book)
check(#calls==12 and calls[12].id=="SwordWaves","waves require a new press")
player.Character:SetAttribute("MadaraForm",3)
finger=begin(book)
finish(finger,book)
check(#calls==13 and calls[13].id=="SwordCleave","perfect form cleave")
-- A slow slide to a distant seal must not stop on an intervening shot.
player:SetAttribute("HeroId","Hero")
book:SetAttribute("SkillIndex",nil)
entries={first,second,third}
finger=begin(book)
choose(2)
local centre=leaf(2)
for j=1,3 do
	now+=.07
	move(finger,centre.X+5*j,centre.Y)
end
choose(3)
finish(finger,book)
check(calls[#calls].id=="Guard","moving across a seal does not lock the stick")
-- Replay actual swipes through the inner arc and gaps. All leaves are
-- directional here, so any accidental stick lock selects the wrong spell.
local swipes=0
for _,size in {{705,338},{750,381},{568,320},{1024,768}} do
	screen.AbsoluteSize=Vector2.new(size[1],size[2])
	local scale=Layout.metrics(size[1],size[2])
	for slot,count in {6,5,1,7,7} do
		if count==1 then continue end
		local x,y=Layout.mobileSlot(slot,5)
		local root=Vector2.new(size[1]-x*scale,size[2]-y*scale)+screen.AbsolutePosition
		book.AbsoluteSize=Vector2.new(56*scale,56*scale)
		book.AbsolutePosition=root-book.AbsoluteSize/2
		entries={}
		for i=1,count do entries[i]={id="Shot",command=tostring(i)} end
		for i=1,count do
			for _,corner in {{0,0},{-26,-26},{26,26},{-26,26},{26,-26}} do
				local origin=root+Vector2.new(corner[1]*scale,corner[2]*scale)
				finger={UserInputType="Touch",UserInputState="Begin",Position=origin}
				book.InputBegan:Fire(finger)
				local prior=#calls
				local target=leaf(i)
				for step=1,18 do
					local point=origin+(target-origin)/(18/step)
					now+=.02
					move(finger,point.X,point.Y)
				end
				finish(finger,book)
				assert(#calls==prior+1 and calls[#calls].command==tostring(i) and not calls[#calls].delta,"swipe misdirected")
				swipes+=1
			end
		end
	end
end
-- A ten-round replay must reuse the same selector tree, subscriptions
-- and labels. Count calls at the localization boundary, not GPU frames.
entries={first,second,third,first,second,third,first,second,third}
local base=book.AbsolutePosition+book.AbsoluteSize/2
local function press()
	local f={UserInputType="Touch",UserInputState="Begin",Position=base}
	book.InputBegan:Fire(f)
	return f
end
local mountCount,subscriptionCount=mounts,listeners
local stableWrites=0
for epoch=1,10 do
	local f=press()
	local writes=textUpdates
	for _=1,30 do tick(.11) end
	stableWrites+=textUpdates-writes
	local count=#calls
	roundChanged:Fire()
	finish(f,book)
	check(#calls==count and not skills.busy(),"round ends an active hold")
	check(mounts==mountCount and listeners==subscriptionCount,"replay added widgets or listeners")
end
print("TouchSkills 10 rounds",stableWrites,"unchanged text updates",mounts-mountCount,"extra widgets",listeners-subscriptionCount,"extra listeners")
check(stableWrites==0,"unchanged book kept redrawing")
local count=#calls
for _,key in {"ShopOpen","StatsOpen","HeroSelectionOpen","DeveloperConsoleOpen","Spectating"} do
	local f=press()
	check(player:GetAttribute("TouchSkillHeld"),"training sees an active gesture")
	player:SetAttribute(key,true)
	player:GetAttributeChangedSignal(key):Fire()
	player:SetAttribute(key,nil)
	finish(f,book)
	check(not skills.busy() and not player:GetAttribute("TouchSkillHeld") and #calls==count,"modal interrupted and reopened before heartbeat")
end
local interrupted=press()
screen.Enabled=false
screen:GetPropertyChangedSignal("Enabled"):Fire()
screen.Enabled=true
finish(interrupted,book)
check(#calls==count,"delayed release reached the restored HUD")
interrupted=press()
interrupted.UserInputState="Cancel"
input.TouchMoved:Fire(interrupted)
finish(interrupted,book)
check(#calls==count,"interrupted touch fired before the next heartbeat")
print("PASS TouchSkills",checks,"checks",swipes,"swipes")
