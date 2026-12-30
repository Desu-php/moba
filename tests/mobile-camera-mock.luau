--!nocheck
-- Exercise the real acquisition/release paths; projection and obstruction
-- are tested separately. Fake vectors/CFrames only support the calls here.
local Config=require("../src/shared/Config/CameraConfig")
local Rules=require("../src/shared/Combat/CombatCameraRules")
local function noop() end
local time=0
local os={clock=function() return time end}
local V={}
V.__index=V
function V.new(x,y,z)
	z=z or 0
	return setmetatable({X=x,Y=y,Z=z,Magnitude=math.sqrt(x*x+y*y+z*z)},V)
end
V.zero,V.yAxis=V.new(0,0,0),V.new(0,1,0)
V.__add=function(a,b) return V.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
V.__sub=function(a,b) return V.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
V.__mul=function(a,b) return V.new(a.X*b,a.Y*b,a.Z*b) end
function V:Lerp(other,k) return self+(other-self)*k end
local Vector2,Vector3=V,V
local CFrame={}
CFrame.__index=CFrame
CFrame.__mul=function(a) return a end
function CFrame.new(v)
	return setmetatable({Position=v,UpVector=V.yAxis,LookVector=V.new(0,0,-1)},CFrame)
end
CFrame.lookAlong,CFrame.Angles=CFrame.new,CFrame.new
function CFrame:VectorToWorldSpace(v) return v end
local Enum=setmetatable({UserInputType={Touch="Touch"},UserInputState={End="End",Cancel="Cancel"},
	PreferredInput={Touch="Touch"},RenderPriority={Camera={Value=20}}},{__index=function() return {} end})
local UDim2,Color3={fromOffset=noop},{fromRGB=noop}
local function signal()
	local list={}
	return {Connect=function(_,fn) table.insert(list,fn) end,
		Fire=function(_,...) for _,fn in list do fn(...) end end}
end
local Instance={new=function()
	local event=signal()
	return {Event=event,Fire=function(_,...) event:Fire(...) end}
end}
local preferred=signal()
local input={InputBegan=signal(),InputChanged=signal(),InputEnded=signal(),WindowFocusReleased=signal(),WindowFocused=signal(),
	PreferredInput="Touch",GetFocusedTextBox=noop,GetPropertyChangedSignal=function() return preferred end}
local gui={MenuOpened=signal()}
local attrs={}
local function get(_,key) return attrs[key] end
local body={Health=100,CameraOffset=V.zero}
local root={Position=V.zero,IsA=function(_,name) return name=="BasePart" end}
local actor={FindFirstChild=function() return root end,FindFirstChildOfClass=function() return body end,GetAttribute=get}
local player={Character=actor,GetAttribute=get,WaitForChild=noop,CharacterRemoving=signal()}
local modals={}
function player:GetAttributeChangedSignal(key)
	modals[key]=modals[key] or signal()
	return modals[key]
end
local workspace={GetServerTimeNow=os.clock,CurrentCamera={ViewportSize=V.new(568,320)},FindFirstChild=noop}
local render
local round=signal()
local shared={Config={CameraConfig=Config,VillageLobby={}},Combat={CombatCameraRules=Rules,ObitoKamuiLanding={clamp=function(point) return point end}}}
local rs={WaitForChild=function() return shared end,FindFirstChild=function() return {GetAttribute=function() return "InProgress" end} end}
local services={Players={LocalPlayer=player},UserInputService=input,GuiService=gui,ReplicatedStorage=rs,
	SoundService={GetListener=noop,SetListener=noop},RunService={BindToRenderStep=function(_,_,_,fn) render=fn end}}
local game={GetService=function(_,key) return assert(services[key],key) end,ReplicatedStorage=rs}
local over=false
local script={Parent={CombatOverlay=require("../src/client/Controllers/CombatOverlay"),GuyMotion={ura={camera=noop}},
	AbilityPointerInput={worldClick=function(processed) return not processed and not over end,overHUD=function() return over end},
	RoundController={Watch=function(fn) round:Connect(fn) end}}}
local function require(module) return assert(module) end
local camera=(function()
-- CAMERA_UNDER_TEST
end)()
camera.Start()
local taps,travel=0,0
camera.WorldTap.Event:Connect(function() taps+=1 end)
camera.TravelTap.Event:Connect(function() travel+=1 end)
local function frame()
	time+=1/30
	render(1/30)
end
frame()
assert(camera.CanAim())
local function touch()
	return {UserInputType="Touch",Position=V.new(260,135),UserInputState="Begin"}
end
local function press()
	local f=touch()
	input.InputBegan:Fire(f,false)
	return f
end
local function finish(f)
	f.UserInputState="End"
	input.InputEnded:Fire(f)
end
for epoch=1,10 do
	local before=taps
	local f=press()
	finish(touch())
	assert(taps==before,"foreign release")
	finish(f)
	assert(taps==before+1)
	f=press()
	camera.ConsumeTouch(f)
	finish(f)
	f=touch()
	camera.ConsumeTouch(f)
	input.InputBegan:Fire(f,false)
	finish(f)
	assert(taps==before+1,"consumed target redirected a tower")
	for _,key in {"TouchSkillHeld","SelectingItem","SelectingCloneTarget","MeleeButton","StatsOpen","ShopOpen","Spectating"} do
		attrs[key]=true
		f=press()
		attrs[key]=nil
		finish(f)
	end
	for _,key in {"StatsOpen","ShopOpen","Spectating","HeroSelectionOpen","DeveloperConsoleOpen"} do
		f=press()
		attrs[key]=true
		assert(not camera.CanMove() and not camera.CanAim(),key)
		attrs[key]=nil
		modals[key]:Fire() -- Deferred callbacks may see the already-closed modal.
		finish(f)
	end
	f=press()
	f.UserInputState="Cancel"
	frame()
	finish(f)
	f=press()
	input.WindowFocusReleased:Fire()
	assert(not camera.CanAim())
	input.WindowFocused:Fire()
	finish(f)
	f=press()
	gui.MenuOpened:Fire()
	finish(f)
	f=press()
	preferred:Fire()
	finish(f)
	f=press()
	time+=1
	finish(f)
	f=press()
	f.Position=V.new(212,132)
	input.InputChanged:Fire(f)
	f.Position=V.new(260,135)
	finish(f)
	f=press()
	over=true
	finish(f)
	over=false
	assert(taps==before+1,"drag, modal, focus or long press redirected")
	f=press()
	round:Fire()
	finish(f)
	assert(taps==before+1)
	attrs.ObitoDimension=true
	camera.BeginTravel(V.zero)
	frame()
	f=press()
	f.Position=V.new(290,135)
	input.InputChanged:Fire(f)
	f.Position=V.new(260,135)
	finish(f)
	assert(travel==epoch-1,"pan confirmed travel")
	finish(press())
	assert(taps==before+1 and travel==epoch,"travel and tower both handled the tap")
	camera.EndTravel()
	attrs.ObitoDimension=nil
	frame()
end
print("PASS camera, 10 rounds",taps,"world taps",travel,"travel taps, no duplicate delivery")
