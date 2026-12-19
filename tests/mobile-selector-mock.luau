--!nocheck
-- Run with tests/run-mobile-selector.ps1 -LuauDirectory <Luau CLI directory>.
-- Inject the production module so the signal connections and dispatch are
-- exercised unchanged. Geometry, time and the cast/preview sinks are local.
local Layout = require("../src/client/Controllers/TouchLayout")
local now = 0
local os = {clock = function() return now end}
local function noop() end
local function signal()
	local connections = {}
	return {
		Connect = function(_,handler) table.insert(connections,handler) end,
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
screen.AbsoluteSize=Vector2.new(800,394)
input.TouchMoved, input.TouchEnded, input.WindowFocusReleased=signal(),signal(),signal()
input.PreferredInput="Touch"
local gui={MenuOpened=signal(),GetGuiInset=function() return Vector2.new(0,36) end}
local heartbeat, roundChanged=signal(),signal()
local services={Players={LocalPlayer=player},UserInputService=input,GuiService=gui,RunService={Heartbeat=heartbeat}}
local game={GetService=function(_,key) return assert(services[key],key) end}
local controls, cancel={}, nil
local function widget(_,name)
	local item=object()
	controls[name]=item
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
local blocked, playing=false,true
local selected=nil
local modules={
	TouchLayout=Layout,
	MobaHUDView={frame=widget,label=widget,round=noop,rim=noop,fit=noop},
	HUDIcons={draw=noop},
	InputController={
		StopTouchAttack=function() stopped+=1 end,
		ChangeSight=function(direction) table.insert(sights,direction) end,
	},
	AbilityController={
		SelectedAbility=function() return selected end,
		CancelCloneCommand=function() selected=nil end,
		SelectionChanged=function() changed+=1 end,
		AbilityUnavailable=noop,Remaining=function() return 0 end,Cost=function() return 20 end,
		QuickStatus=function() return nil,0,15 end,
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
}
local script={Parent=modules}
local function require(module) return assert(module,"unexpected dependency") end
local function loadSelector()
-- SELECTOR_UNDER_TEST
end
local skills=loadSelector()
skills.mount(screen)
cancel.AbsoluteSize=cancel.Size
cancel.AbsolutePosition=Vector2.new(553,74)
local book, direct=object(), object()
book.AbsoluteSize, direct.AbsoluteSize=Vector2.new(56,56),Vector2.new(56,56)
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
check(controls.TouchSelection.Visible and controls.Name.Text=="First" and controls.Index.Text=="1/3","first technique selected on press")
check(controls.Up.Text:find("Second") and controls.Down.Text:find("Third"),"adjacent choices")
move(finger,721,295)
check(#calls==0 and controls.Name.Text=="First","finger jitter does not cast or scroll")
finish(finger,book)
finish(finger,book)
check(#calls==1 and calls[1].quick=="ChargePlan" and calls[1].id=="Charge" and desktop==0,"tap commits once without desktop activation")
check(not skills.busy() and not controls.TouchSelection.Visible and not player:GetAttribute("TouchSkillHeld"),"release clears selector")

finger=begin(book)
move(finger,720,270)
tick()
check(controls.Name.Text=="Second" and preview and preview.point=="automatic","up selects next and previews auto-aim")
local other=begin(direct)
move(other,450,110)
finish(other,direct)
check(skills.busy() and stopped==2 and #calls==1 and controls.Name.Text=="Second","second touch cannot steal, scroll or commit")
move(finger,720,300)
check(controls.Name.Text=="First" and not preview,"down returns to previous and removes stale preview")
move(finger,720,330)
finish(finger,book)
check(#calls==2 and calls[2].id=="Guard" and calls[2].delta==nil,"down wraps from first to last")

finger=begin(book)
move(finger,720,270)
move(finger,650,270)
move(finger,620,220)
tick()
check(preview and preview.id=="Shot" and preview.point.X==-30 and preview.point.Y==-50,"left locks technique and starts independent aim")
finish(finger,book)
check(#calls==3 and calls[3].id=="Shot" and calls[3].delta.X==-30 and calls[3].delta.Y==-50 and not preview,"release matches preview outside button")
finger=begin(direct)
move(finger,742,260)
finish(finger,direct)
check(#calls==4 and calls[4].delta.X==22 and calls[4].delta.Y==-40,"direct technique uses full drag from initial press")

finger=begin(book)
move(finger,720,-32)
local before=controls.Name.Text
tick(.2)
check(controls.Name.Text==before,"top edge respects repeat delay")
tick(.4)
check(controls.Name.Text~=before,"holding on edge repeats")
move(finger,579,100)
finish(finger,book)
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
cancel.Activated:Fire()
check(selected==nil,"cancel button exits manual targeting")
finger=begin(book)
tick(.75)
check(#calls==4 and controls.Name.Text=="First","stationary long press still waits for release")
finger.Position=Vector2.new(720,270) -- A fast flick can end before the next TouchMoved.
finish(finger,book)
check(#calls==5 and calls[5].id=="Shot" and calls[5].delta==nil,"release samples final position and uses automatic aim")
entries={{id="PlanetaryRasengan",quick="PlanetaryRasengan",name="Charge"},third}
finger=begin(book)
move(finger,650,300)
move(finger,605,260)
tick()
check(preview and preview.id=="PlanetaryRasenganAim","preview the final aimed step, not the charge")
finish(finger,book)
check(#calls==6 and calls[6].quick=="PlanetaryRasengan" and calls[6].delta.X==-45,"preserve aim through quick charge")
entries={second}
finger=begin(book)
move(finger,720,260)
tick()
check(preview and preview.point.Y==-40,"a single unlocked technique accepts a directional drag")
move(finger,579,100)
check(not preview,"cancel clears the last target preview")
finish(finger,book)
input.PreferredInput="KeyboardAndMouse"
begin(book)
book.Activated:Fire({UserInputType="MouseButton1"})
check(not skills.busy() and desktop==1 and #calls==6,"desktop path still works")
input.PreferredInput="Touch"
local eye=object()
eye.AbsoluteSize=direct.AbsoluteSize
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
move(finger,579,100)
finish(finger,eye)
check(#sights==2 and #calls==7,"cancel suppresses both actions")
print("PASS TouchSkills",checks,"checks")
