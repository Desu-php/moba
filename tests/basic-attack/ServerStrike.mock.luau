--!nocheck
-- Run via run-strike.ps1. Real combat modules with deterministic XZ box
-- overlap, wall, clock and service stubs. Roblox physics is tested separately.
local config = require("../src/shared/Config/CombatConfig")
local rules = require("../src/shared/Combat/BasicAttackRules")
local function noop() end
local function yes() return true end
local function no() return false end
local now = 20
local function signal()
 local s = {}
 function s:Connect(f) self.f=f end
 function s:Fire(...) self.f(...) end
 return s
end
local Enum={Material={Air="Air"}}
local Vector3={}
function Vector3.new(x,y,z)
 return setmetatable({X=x,Y=y,Z=z,Magnitude=math.sqrt(x*x+y*y+z*z)},Vector3)
end
function Vector3.__index(v,k)
 if k=="Unit" then return Vector3.new(v.X/v.Magnitude,v.Y/v.Magnitude,v.Z/v.Magnitude) end
 if k=="Dot" then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
 if k=="Lerp" then return function(a,b,t) return a+(b-a)*t end end
end
function Vector3.__add(a,b) return Vector3.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
function Vector3.__sub(a,b) return Vector3.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
function Vector3.__unm(a) return Vector3.new(-a.X,-a.Y,-a.Z) end
function Vector3.__mul(a,b)
 if type(b)=="number" then return Vector3.new(a.X*b,a.Y*b,a.Z*b) end
 return Vector3.new(a.X*b.X,a.Y*b.Y,a.Z*b.Z)
end
Vector3.zero,Vector3.yAxis=Vector3.new(0,0,0),Vector3.new(0,1,0)
local move=Vector3.new(1,0,0)
local CFrame={}
local RaycastParams={new=function()return {}end}
local function object(class)
 local o={class=class, Parent=true}
 function o:IsA(c) return self.class==c end
 function o:GetAttribute(k) return self[k] end
 function o:FindFirstChild(k) return self[k] end
 o.WaitForChild=o.FindFirstChild
 o.FindFirstChildOfClass=o.FindFirstChild
 return o
end
local actors={}
local function unit(team,kind,x,z)
 local u=object("Model")
 u.TeamId=team
 u.EntityKind=kind
 local body,hp = object("BasePart"),object("Humanoid")
 u.HumanoidRootPart=body
 u.Humanoid=hp
 body.Position=Vector3.new(x,0,z)
 body.Size=Vector3.new(2,2,2)
 body.CFrame=body.Position
 hp.Parent=u
 hp.Health=500
 hp.MoveDirection=move
 hp.FloorMaterial="Grass"
 hp.WalkSpeed=17
 hp.HipHeight=2
 table.insert(actors,hp)
 return u
end
local player=object("Player")
player.TeamId="Blue"
local own=unit("Blue","Hero",0,0)
own.CombatProfileId="OrangeNinja"
player.Character=own
local hero=unit("Red","Hero",10,0)
local creep=unit("Red","Minion",12,0)
local root=own.HumanoidRootPart
local wall=false
local workspace={
 GetServerTimeNow=function()return now end,
 Blockcast=no,
}

local state = require("../src/shared/Combat/CombatState")
local limiter = require("../src/server/Services/RequestLimiter")
local debug={profilebegin=noop,profileend=noop}
local function typeof(v)
 if type(v)=="table" and v.class then return "Instance" end
 if getmetatable(v)==Vector3 then return "Vector3" end
 return type(v)
end
local Instance={new=function(c)
 local o=object(c)
 o.Fire=noop
 return o
end}
local OverlapParams=RaycastParams
Enum.RaycastFilterType={Exclude=1}
Enum.HumanoidStateType={Dead=9}
CFrame.__index=CFrame
function CFrame.lookAlong(p,d)
 return setmetatable({Position=p,LookVector=d},CFrame)
end
function CFrame.new(x,y,z) return CFrame.lookAlong(Vector3.new(x,y,z),move) end
function CFrame:PointToObjectSpace(p)
 local d=p-self.Position
 local look=self.LookVector
 return Vector3.new(d.Z*look.X-d.X*look.Z,d.Y,-d:Dot(look))
end
function CFrame:GetComponents() return self.Position.X,0,0 end
function CFrame.__mul(a,b)
 local side = Vector3.new(-a.LookVector.Z,0,a.LookVector.X)
 return CFrame.lookAlong(a.Position-a.LookVector*b.Position.Z+side*b.Position.X+Vector3.yAxis*b.Position.Y,a.LookVector)
end
function workspace:Raycast(origin,direction)
 if wall then return {Instance={IsDescendantOf=no}} end
 if direction.Y<0 then return {} end
end
workspace.FindFirstChild=noop
function workspace:GetPartBoundsInBox(box,size,overlap)
 local found={}
 for _,hp in actors do
  local b=hp.Parent.HumanoidRootPart
  local point=box:PointToObjectSpace(b.Position)
  if hp.Parent~=own and math.abs(point.Z)<=size.Z*.5+1 and math.abs(point.X)<=size.X*.5+1 then table.insert(found,b) end
 end
 return found
end
for _,hp in actors do
 hp.GetState=noop
 local m=hp.Parent
 m.HasTag=no
 m.IsDescendantOf=yes
 function m:SetAttribute(k,v) self[k]=v end
 function m:GetPivot()return self.HumanoidRootPart.CFrame end
 local b=m.HumanoidRootPart
 b.IsDescendantOf=yes
 b.CFrame=CFrame.lookAlong(b.Position,move)
 b.FindFirstAncestorWhichIsA=noop
 b.Parent=m
end
own.MeleeFocus=Instance.new("ObjectValue")
local rs=object("ReplicatedStorage")
local folder=object("Folder")
rs.CombatRemotes=folder
local packet
local remote=object("RemoteEvent")
remote.OnServerEvent=signal()
function remote:FireClient(_,p) packet=p end
function remote:FireAllClients(p)packet=p end
folder.BasicAttack=remote
folder.CombatEvent=remote
rs.Shared={Config={CombatConfig=config,DebugConfig={}},Combat={BasicAttackRules=rules,CombatState=state,EnemyVisibility={hidden=function(_,target) return target.KakashiConcealed end}},Game={StructureRules={isStructure=no}}}
local players={PlayerRemoving=signal()}
player.Parent=players
local ping=0
player.GetNetworkPing=function()return ping end
local run={Heartbeat=signal()}
local services={Players=players,ReplicatedStorage=rs,RunService=run,Workspace=workspace}
local game={GetService=function(_,key)return services[key] end}
local fighter={player=player,character=own,humanoid=own.Humanoid,root=root,profileId="OrangeNinja",profile=config.Profiles.OrangeNinja,logic=state.new()}
local refs={[own]=fighter}
local fighters={Changed={Event=signal()},Start=noop,GetAll=function()return refs end,
 Get=function(m)return refs[m]end,
 Snapshot=function()return {}end, Publish=noop,
 GetOrCreate=function(m)return refs[m] or {character=m} end,
 Update=function(f,at)state.Update(f.logic,at)end}
local hits={}
local damage={CanDamage=function(_,target)return not target.Hidden and target.TeamId~=own.TeamId end,CanUseBasicAttack=yes,CanAct=yes,NotifyAttackAttempt=noop,IsGuardedBy=no,
 ApplyAttack=function(_,hp,value)table.insert(hits,hp.Parent) return value end}
local sleep={
 CanWakeAlly=function(_,target) return target.TeamId==own.TeamId and target.Sleeping end,
 TryWakeAlly=function(_,target)
  if target.TeamId==own.TeamId and target.Sleeping then target.Sleeping=false;return true end
  return false
 end
}
local modules={RequestLimiter=limiter,FighterStateService=fighters,DamageService=damage,SimulationMetrics={calls=0,combat=0},
 KunaiSlow={multiplier=function()return 1 end},CharacterStatsService={GetForModel=noop},NarutoSleepService=sleep}
local script={Parent=rs.Shared.Combat}
local function require(v) return v or {} end
local function loadProtocol()
-- MODULE_PROTOCOL
end
rs.Shared.Combat.CombatProtocol=loadProtocol()
local function loadQuery()
-- MODULE_QUERY
end
rs.Shared.Combat.MeleeQuery=loadQuery()
script.Parent=modules
local function loadHistory()
-- MODULE_HISTORY
end
modules.MeleeHistory=loadHistory()
local function loadStrike()
-- MODULE_STRIKE
end
modules.MeleeStrike=loadStrike()
local function loadService()
-- MODULE_SERVICE
end
local combat=loadService()
combat.Start()
local serial=0
local function attack(mode,t)
 serial+=1
 return combat.TryAttack(player,serial,own,move,mode or "Auto",t)
end
creep.HumanoidRootPart.Position=move*2
assert(attack("Auto",nil)=="Rejected" and packet.reason=="Malformed")
assert(attack("Auto",hero)=="Rejected" and packet.reason=="OutOfReach","stale contact cannot hit a creep")
assert(fighter.logic.attackSerial==0 and fighter.logic.nextAttackAt==0)
hero.HumanoidRootPart.Position=move*7.5
hero.Hidden=true
assert(attack("Auto",hero)=="Rejected" and packet.reason=="OutOfReach")
hero.Hidden=false
wall=true
assert(attack("Auto",hero)=="Rejected" and packet.reason=="OutOfReach")
wall=false
assert(attack("Auto",hero)=="Started" and packet.kind=="Started")
assert(fighter.swingTarget==hero and math.abs(packet.approachStep.Magnitude - 1.85)<.001)
now=packet.attack.hitAt
run.Heartbeat:Fire()
assert(#hits==0,"untravelled step does not grant damage")
now+=.05
root.Position=move*(3+1.85)
hero.HumanoidRootPart.Position=move*(3+7.5)
run.Heartbeat:Fire()
run.Heartbeat:Fire()
assert(#hits==1 and hits[1]==hero,"one hit on the fleeing target")
now=fighter.logic.nextAttackAt-.05
assert(attack("Auto",hero)=="Buffered")
hero.HumanoidRootPart.Position=move*20
now=fighter.logic.nextAttackAt
run.Heartbeat:Fire()
assert(packet.kind=="Rejected" and packet.reason=="OutOfReach" and fighter.logic.attackSerial==1,"buffer must recheck reach")
creep.HumanoidRootPart.Position=root.Position+move*3
assert(attack("Press",nil)=="Started" and fighter.swingTarget==creep,"desktop targeting unchanged")

local function ready()
 now=fighter.logic.nextAttackAt+.5
 run.Heartbeat:Fire()
 hero.HumanoidRootPart.Position=root.Position+move*4
 creep.HumanoidRootPart.Position=root.Position+move*2
end
local function hit()
 local t=fighter.logic.active.hitAt
 for i=0,5 do now=t+i*.03; run.Heartbeat:Fire() end
end
local side=Vector3.new(0,0,1)
ready()
hero.HumanoidRootPart.Position=root.Position+move*7+side*2
assert(attack("Auto",hero)=="Started" and packet.approachStep:Dot(side) > 0,"step tracks a lateral move during input delay")
ready()
hero.HumanoidRootPart.Position=root.Position-move*4
assert(attack("Auto",hero)=="Rejected","a reversed heading cannot request the step")
ready()
local wakeHits=#hits
hero.TeamId,hero.Sleeping="Blue",false
assert(attack("Auto",hero)=="Rejected","friendly target")
hero.Sleeping=true
assert(attack("Auto",hero)=="Started" and not hero.Sleeping,"wake")
hit()
assert(#hits==wakeHits,"waking a teammate cannot hit the adjacent creep")
hero.TeamId="Red"
for _,mode in {"Auto","Pin"} do
 ready()
 local before=#hits
 assert(attack(mode,hero)=="Started")
 hero.HumanoidRootPart.Position=root.Position+side*4
 hit()
 assert(#hits==before+1 and hits[#hits]==hero and fighter.swingDirection:Dot(side)>.99,"track the chosen target to impact")
end
ready()
local before=#hits
assert(attack("Auto",creep)=="Started","farm")
hit()
assert(#hits==before+1 and hits[#hits]==creep,"the hero cannot steal a farm order")
ready()
assert(attack("Pin",creep)=="Rejected","desktop hero pin excludes minions")
assert(attack("Auto",hero)=="Started")
local due=fighter.logic.nextAttackAt
now=due-.04
assert(attack("Auto",hero)=="Buffered")
local old=fighter.logic.attackSerial
hero.LifeId=1
now=due
run.Heartbeat:Fire()
assert(packet.kind=="Rejected" and fighter.logic.attackSerial==old and fighter.logic.nextAttackAt==due,"life changed during queue")
local cases={
 {"wall",function(b) wall=b end},
 {"death",function(b) hero.Humanoid.Health=if b then 0 else 500 end},
 {"hidden",function(b) hero.KakashiConcealed=b end},
 {"invulnerable",function(b) hero.ForceField=b end},
 {"new life",function(b) hero.LifeId=if b then 99 else 1 end},
 {"new round",function(b) hero.RoundId=if b then 42 else nil end},
 {"range",function(b) hero.HumanoidRootPart.Position=root.Position+move*(if b then 9 else 4) end},
}
for _,case in cases do
 ready()
 local count=#hits
 assert(attack("Auto",hero)=="Started")
 case[2](true)
 hit()
 assert(#hits==count,case[1].." must not redirect to a nearby creep")
 case[2](false)
end
for _,profileId in {"Zabuza","MadaraSusanoo","MadaraPerfectSusanoo","ItachiSusanoo","SasukeSusanoo"} do
 ready()
 fighter.profileId=profileId
 fighter.profile=config.Profiles[profileId]
 hero.HumanoidRootPart.Position=root.Position+move*10
 local count=#hits
 assert(attack("Auto",hero)=="Started" and not packet.approachStep,profileId.." long range")
 hero.HumanoidRootPart.Position=root.Position+side*10
 hit()
 assert(#hits==count+1 and hits[#hits]==hero,profileId.." tracks selected hero and never cleaves a bystander")
end
fighter.profileId="OrangeNinja"
fighter.profile=config.Profiles.OrangeNinja
-- A planted attacker made contact at 5.8. Ordinary running during the
-- windup must not turn this into a missed swing or permit a free dash.
for _,result in {"run","wall","blink","retreat","stealth"} do
 ready()
 local before=#hits
 local origin=root.Position
 local b=hero.HumanoidRootPart
 b.Position=origin+move*5.8
 assert(attack("Auto",hero)=="Started" and not packet.approachStep)
 local start,due=now,packet.attack.hitAt
 while now<due do
  now=math.min(due,now+.02)
  b.Position=origin+move*(5.8+17*(now-start))
  if result=="wall" then wall=true end
  if result=="blink" then b.Position+=move*9 end
  if result=="retreat" then root.Position=origin-move*3 end
  if result=="stealth" then hero.KakashiConcealed=true end
  run.Heartbeat:Fire()
  assert(now>=due or #hits==before,"no damage during windup")
 end
 hit()
 assert(#hits==before+(if result=="run" then 1 else 0),"windup exit: "..result)
 wall,hero.KakashiConcealed,root.Position=false,false,origin
end
-- A real approach reaches the opponent before the windup ends. Keep
-- the confirmed contact while the attacker plants for the last frames.
do
 ready()
 local before=#hits
 local body=hero.HumanoidRootPart
 body.Position=root.Position+move*7.5
 assert(attack("Auto",hero)=="Started" and packet.approachStep)
 local due=packet.attack.hitAt
 root.Position+=packet.approachStep
 now=due-.06
 run.Heartbeat:Fire()
 assert(#hits==before,"approach cannot deal early damage")
 body.Position+=move*(17*.06)
 hit()
 assert(#hits==before+1 and hits[#hits]==hero,"lost contact after the verified approach")
end
-- Movement replication may deliver the final step just after the
-- regular contact window. Never claim it beyond animation recovery.
for _,late in {false,true} do
 ready()
 local before=#hits
 local body=hero.HumanoidRootPart
 body.Position=root.Position+move*8.1
 assert(attack("Auto",hero)=="Started" and packet.approachStep)
 local attackData,offset=packet.attack,packet.approachStep
 now=attackData.hitAt+fighter.profile.ContactWindow
 run.Heartbeat:Fire()
 assert(#hits==before,"no borrowed distance while waiting for the step")
 root.Position+=offset
 now=if late then attackData.endsAt+.01 else now+.02
 run.Heartbeat:Fire()
 assert(#hits==before+(if late then 0 else 1),"late step crossed recovery boundary")
end
-- Both heroes run at 17 studs/s. The server sees a gap of 8.7, outside
-- even the step, while the target seen 180 ms earlier is 5.64 away.
do
 local body=hero.HumanoidRootPart
 hero.LifeId=1
 refs[hero]={character=hero,root=body,humanoid=hero.Humanoid,logic=state.new(),profileId=fighter.profileId,profile=fighter.profile}
 local speed,gap=17,8.7
 local function runFrame()
  now+=.02
  root.Position+=move*(speed*.02)
  body.Position=root.Position+move*gap
  creep.HumanoidRootPart.Position=root.Position+move*2
  run.Heartbeat:Fire()
 end
 local function denied(mode,reason)
  local count,due=fighter.logic.attackSerial,fighter.logic.nextAttackAt
  assert(attack(mode,hero)=="Rejected" and packet.reason=="OutOfReach",reason)
  assert(fighter.logic.attackSerial==count and fighter.logic.nextAttackAt==due,"rejected chase spent cooldown")
 end
 for _,mode in {"Auto","Pin"} do
  ready()
  for _=1,15 do runFrame() end
  denied(mode,"no extra reach without latency")
  local stride=modules.MeleeHistory.stride(hero,body.Position,move,now,speed)
  assert(stride>.8 and stride<=speed*.05,"approach must anticipate a running target")
  assert(modules.MeleeHistory.stride(hero,body.Position,-move,now,speed)==0,"no step for an approaching victim")
  assert(modules.MeleeHistory.stride(hero,body.Position+move*5,move,now,speed)==0,"no step for a blink")
  ping=.18
  local origin=CFrame.lookAlong(root.Position,move)
  assert(modules.MeleeHistory.contact(own,hero,origin,fighter.profile,move,now,ping)==hero.Humanoid,"missing chase history")
  wall=true
  denied(mode,"wall must block a historical target")
  wall=false
  hero.LifeId+=1
  denied(mode,"old samples cannot select a new life")
  for _=1,15 do runFrame() end
  local before=#hits
  assert(attack(mode,hero)=="Started",mode.." rejected visible fleeing hero at 5.64 studs")
  assert(fighter.swingTarget==hero and not packet.approachStep,"historical contact must not grant a movement step")
  local impact=packet.attack.hitAt
  for _=1,20 do
   runFrame()
   if now<impact then assert(#hits==before,"chase bypassed windup") end
  end
  assert(#hits==before+1 and hits[#hits]==hero,mode.." must hit the fleeing hero exactly once")
  -- The admission check cannot commit damage through a new wall or a blink.
  ready()
  for _=1,15 do runFrame() end
  assert(attack(mode,hero)=="Started")
  if mode=="Auto" then wall=true else gap+=12 end
  for _=1,20 do runFrame() end
  assert(#hits==before+1,mode.." must recheck at impact")
  wall,gap=false,8.7
  ping=0
 end
 refs[hero]=nil
end
ready()
local countAtStart=#hits
local beforeSerial=fighter.logic.attackSerial
local first=now
for i=1,2500 do
 now=first+i*.05
 run.Heartbeat:Fire()
 local result=attack("Auto",hero)
 assert(result=="Started" or result=="Buffered" or result=="Rejected")
end
-- Drain the last contact and any one input already inside the server buffer.
for i=1,60 do now+=.025;run.Heartbeat:Fire() end
local swings=fighter.logic.attackSerial-beforeSerial
assert(swings>100 and swings<160 and #hits-countAtStart==swings,"bounded admission and one impact per attack")
print("PASS server melee, pursuit under latency, long weapons, ally wake, lock, turn, farm, pin, buffer, wall, death, hiding, invulnerability, life, round, reach, 2500 inputs",swings,"swings")
