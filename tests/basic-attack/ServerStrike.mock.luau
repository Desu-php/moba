--!nocheck
-- Run via run-strike.ps1. Real combat modules with deterministic XZ box
-- overlap, wall, clock and service stubs. Roblox physics is tested separately.
local config = require("../src/shared/Config/CombatConfig")
local rules = require("../src/shared/Combat/BasicAttackRules")
local avatar = require("../src/shared/Config/KuramaAvatarConfig")
local palms = require("../src/shared/Abilities/NejiDefinitions").Spells.Neji64
local units = require("../src/shared/Abilities/WorldUnits")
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
local wallAt=nil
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
 if wall or (wallAt and origin.X+direction.X>=wallAt) then return {Instance={IsDescendantOf=no}} end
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
rs.Shared={Config={CombatConfig=config,DebugConfig={}},Combat={BasicAttackRules=rules,CombatState=state,EnemyVisibility={hidden=function(_,target) return target.KakashiConcealed end}},Game={ArenaRules=require("../src/shared/Game/ArenaRules"),CloneIdentity=require("../src/shared/Game/CloneIdentity"),StructureRules={isStructure=function(kind)return kind=="Tower" or kind=="Base" end}}}
rs.Shared.Combat.AbilityReach=require("../src/shared/Combat/AbilityReach")
rs.Shared.Config.KuramaAvatarConfig=avatar
local players={PlayerRemoving=signal()}
player.Parent=players
local ping=0
player.GetNetworkPing=function()return ping end
local run={Heartbeat=signal()}
local services={Players=players,ReplicatedStorage=rs,RunService=run,Workspace=workspace}
local game={ReplicatedStorage=rs,GetService=function(_,key)return services[key] end}
local fighter={player=player,character=own,humanoid=own.Humanoid,root=root,profileId="OrangeNinja",profile=config.Profiles.OrangeNinja,logic=state.new()}
local refs={[own]=fighter}
local fighters={Changed={Event=signal()},Start=noop,GetAll=function()return refs end,
 Get=function(m)return refs[m]end,
 GetWalkSpeed=function(m)return m.NominalSpeed or m.Humanoid.WalkSpeed end,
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
 AbilityTargetService={Visible=function(_,_,a,b)return workspace:Raycast(a,b-a)==nil end},
 CombatLifeService={Register=noop},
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
local function loadNpc()
-- MODULE_NPC
end
local npc=loadNpc()
local function loadService()
-- MODULE_SERVICE
end
local combat=loadService()
combat.Start()
-- Exercise the real form selection and query sizing, with a cached costume
-- and a minimal physical rig in place of Roblox's welded parts.
do
 local function loadBody()
  local Instance={new=function(kind)
   assert(kind=="Folder")
   return {FindFirstChild=yes}
  end}
-- MODULE_BODY
 end
 local bodies=loadBody()
 function bodies.combat(frame,size)
  local m=object("Model")
  m.SetAttribute=hero.SetAttribute
  m.BodyQuery={CFrame=frame,Size=size}
  return m
 end
 hero.HeroVisualForm="Kurama"
 for _,copy in {bodies.create(hero,"Kurama"),bodies.create(hero)} do
  local size=copy.BodyQuery.Size
  assert(rs.Shared.Combat.AbilityReach.radius(copy)==avatar.BodyRadius,"shadow and meditation clones inherit Kurama reach")
  assert(size.X==avatar.BodySize.X and size.Y==avatar.BodySize.Y and size.Z==avatar.BodySize.Z,"Kurama copy uses the same torso")
 end
 hero.HeroVisualForm=nil
 assert(rs.Shared.Combat.AbilityReach.radius(bodies.create(hero))==0,"ordinary clones have no giant radius")
 print("PASS server clone combat bodies: explicit form, inherited form and normal spawn")
end
-- Neji's grab has a strict cast range even though it shares the server's
-- melee history. Only the current combat radius moves the admission edge.
do
 local range=units.toStuds(palms.range)
 local edge=range+avatar.BodyRadius
 local body=hero.HumanoidRootPart
 local initial=body.Position
 local function canGrab(at)
  return modules.MeleeStrike.inCastRange(fighter,hero,at or now,range)
 end
 body.Position=move*range
 assert(canGrab(),"ordinary target at the cast edge")
 body.Position=move*(range+.01)
 assert(not canGrab(),"no basic attack tolerance on a grab")
 hero:SetAttribute("CombatBodyRadius",avatar.BodyRadius)
 body.Position=Vector3.new(edge*.6,0,edge*.8)
 assert(canGrab(),"Kurama flank at the exact horizontal edge")
 body.Position=move*(edge+.01)
 assert(not canGrab(),"Kurama grants its radius once")
 body.Position=move*edge+Vector3.yAxis*(rules.MaxRise+.01)
 assert(not canGrab(),"large bodies cannot bypass the height limit")
 body.Position=move*edge
 wall=true
 assert(not canGrab(),"a wall blocks a grab at the edge")
 wall=false
 assert(canGrab(),"the same cast succeeds after removing the wall")
 hero:SetAttribute("CombatBodyRadius",nil)
 assert(not canGrab(),"leaving Kurama immediately restores ordinary reach")
 hero:SetAttribute("CombatBodyRadius",avatar.BodyRadius)
 -- The target walked out of reach after the position seen by a delayed client.
 local history=modules.MeleeHistory
 history.record(hero,body,now-.18)
 body.Position+=move*2
 assert(not canGrab(),"an old sample is outside the zero-ping view")
 ping=.12
 assert(canGrab(),"latency may recover a visible sample on Kurama's edge")
 wallAt=edge+1
 assert(not canGrab(),"the current ray must still be clear after rewind")
 wallAt=nil
 assert(not canGrab(now+history.MaxAge),"stale giant positions expire")
 hero:SetAttribute("CombatBodyRadius",nil)
 assert(not canGrab(),"rewind cannot restore a form that ended")
 ping=0
 body.Position=initial
 print("PASS server grab: ordinary and Kurama boundaries, height, wall, view delay and form exit")
end
local serial=0
local function attack(mode,t)
 serial+=1
 return combat.TryAttack(player,serial,own,move,mode or "Auto",t)
end
assert(rules.runAllowance(17,.6)==17*.6+rules.StartTolerance)
for _,bad in {0/0,-1,math.huge} do
 assert(rules.runAllowance(bad,.6)==rules.StartTolerance and rules.runAllowance(17,bad)==rules.StartTolerance)
end
creep.HumanoidRootPart.Position=move*2
assert(attack("Auto",nil)=="Rejected" and packet.reason=="Malformed")
assert(attack("Auto",hero)=="Rejected" and packet.reason=="OutOfReach","a hero beyond start reach cannot be locked")
assert(fighter.logic.attackSerial==0 and fighter.logic.nextAttackAt==0)
hero.HumanoidRootPart.Position=move*7.5
hero.Hidden=true
assert(attack("Auto",hero)=="Rejected" and packet.reason=="OutOfReach")
hero.Hidden=false
wall=true
assert(attack("Auto",hero)=="Rejected" and packet.reason=="OutOfReach")
wall=false
assert(attack("Auto",hero)=="Started" and packet.kind=="Started" and packet.approachStep==nil)
assert(fighter.swingTarget==hero,"the swing locks the named hero")
-- Start exactly on the admission boundary. The attacker stays planted
-- and the runner is already outside the old leash by the impact.
local due=packet.attack.hitAt
now=due-.01
run.Heartbeat:Fire()
assert(#hits==0,"no damage before impact")
hero.HumanoidRootPart.Position=move*(7.5+17*(due-packet.attack.startedAt))
assert(hero.HumanoidRootPart.Position.X>6+rules.Leash)
now=due
run.Heartbeat:Fire()
run.Heartbeat:Fire()
assert(#hits==1 and hits[1]==hero,"one hit on the fleeing target")
now=fighter.logic.nextAttackAt-.05
assert(attack("Auto",hero)=="Buffered")
hero.HumanoidRootPart.Position=move*30
now=fighter.logic.nextAttackAt
run.Heartbeat:Fire()
assert(packet.kind=="Rejected" and packet.reason=="OutOfReach" and fighter.logic.attackSerial==1,"buffer must recheck reach")
creep.HumanoidRootPart.Position=root.Position+move*3
assert(attack("Press",nil)=="Started" and fighter.swingTarget==creep,"free aim locks the unit in its sector")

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
-- A free click has no named target. The first body selected in the server's
-- sector at admission is still the only one eligible after it leaves the box.
for _,profileId in {"OrangeNinja","SasukeSusanoo"} do
 ready()
 fighter.profileId=profileId
 fighter.profile=config.Profiles[profileId]
 local count=#hits
 local p=fighter.profile
 local range=if profileId=="OrangeNinja" then 5.8 else 16.5
 creep.HumanoidRootPart.Position=root.Position+move*40
 hero.HumanoidRootPart.Position=root.Position+move*range
 assert(attack("Press",nil)=="Started" and fighter.swingTarget==hero,"first free swing selects its own target")
 local swing=fighter.logic.active
 creep.HumanoidRootPart.Position=root.Position+move*2
 hero.HumanoidRootPart.Position+=move*(17*(swing.hitAt-swing.startedAt))
 assert((hero.HumanoidRootPart.Position-root.Position).Magnitude>p.MaxTargetDistance)
 hit()
 assert(#hits==count+1 and hits[#hits]==hero,"a late bystander cannot steal a free swing")
end
fighter.profileId="OrangeNinja"
fighter.profile=config.Profiles.OrangeNinja
ready()
hero.HumanoidRootPart.Position=root.Position+move*6+side*3
assert(attack("Auto",hero)=="Started" and fighter.swingDirection:Dot(side) > .4,"the swing turns to a target moved aside")
ready()
hero.HumanoidRootPart.Position=root.Position-move*4
assert(attack("Auto",hero)=="Started" and fighter.swingDirection:Dot(move) < -.99,"a lock behind the attacker turns it around")
hit()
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
creep.EntityKind="Tower"
assert(attack("Auto",creep)=="Started")
creep.HumanoidRootPart.Position=root.Position+move*7
hit()
assert(#hits==before+1,"a structure still requires physical contact")
creep.EntityKind="Minion"
ready()
assert(attack("Pin",creep)=="Rejected","desktop hero pin excludes minions")
creep.EntityKind="Summon"
creep.SummonOwner=42
assert(attack("Pin",creep)=="Rejected","ordinary summons are not hero copies")
for _,flag in {"NativeNarutoClone","HeroClone","NativeMeditationClone"} do
 creep[flag]=true
 local before=#hits
 assert(attack("Pin",creep)=="Started","hero-only pin accepts "..flag)
 hit()
 assert(#hits==before+1 and hits[#hits]==creep,"only the selected copy takes damage")
 creep[flag]=nil
 ready()
end
creep.SummonOwner=nil
creep.EntityKind="Minion"
assert(attack("Auto",hero)=="Started")
local due=fighter.logic.nextAttackAt
now=due-.04
assert(attack("Auto",hero)=="Buffered")
local old=fighter.logic.attackSerial
hero.LifeId=1
now=due
run.Heartbeat:Fire()
assert(packet.kind=="Rejected" and fighter.logic.attackSerial==old and fighter.logic.nextAttackAt==due,"life changed during queue")
local leash=fighter.profile.MaxTargetDistance+rules.Leash
local cases={
 {"wall",function(b) wall=b end},
 {"death",function(b) hero.Humanoid.Health=if b then 0 else 500 end},
 {"hidden",function(b) hero.KakashiConcealed=b end},
 {"invulnerable",function(b) hero.ForceField=b end},
 {"new life",function(b) hero.LifeId=if b then 99 else 1 end},
 {"new round",function(b) hero.RoundId=if b then 42 else nil end},
 {"realm",function(b) hero.ObitoRealm=if b then 1 else nil end},
 {"leash",function(b) hero.HumanoidRootPart.Position=root.Position+move*(if b then leash+.5 else 4) end},
}
for _,case in cases do
 ready()
 local count=#hits
 assert(attack("Auto",hero)=="Started")
 case[2](true)
 hit()
 assert(#hits==count,case[1].." must not redirect to a nearby creep")
 assert(packet.kind=="Hit" and packet.missed==true and #packet.hits==0,case[1].." reports failed contact")
 case[2](false)
end
for _,profileId in {"Zabuza","MadaraSusanoo","MadaraPerfectSusanoo","ItachiSusanoo","SasukeSusanoo"} do
 ready()
 fighter.profileId=profileId
 fighter.profile=config.Profiles[profileId]
 hero.HumanoidRootPart.Position=root.Position+move*10
 local count=#hits
 assert(attack("Auto",hero)=="Started",profileId.." long range")
 hero.HumanoidRootPart.Position=root.Position+side*10
 hit()
 assert(#hits==count+1 and hits[#hits]==hero,profileId.." tracks selected hero and never cleaves a bystander")
end
fighter.profileId="OrangeNinja"
fighter.profile=config.Profiles.OrangeNinja
-- Contact at 5.8 with an ordinary runner. Running through the windup cannot
-- escape the lock. A wall, a blink, a retreat past the leash or stealth can.
for _,result in {"run","wall","blink","retreat","stealth"} do
 ready()
 local before=#hits
 local origin=root.Position
 local b=hero.HumanoidRootPart
 b.Position=origin+move*5.8
 assert(attack("Auto",hero)=="Started")
 local start,due=now,packet.attack.hitAt
 while now<due do
  now=math.min(due,now+.02)
  b.Position=origin+move*(5.8+17*(now-start))
  if result=="wall" then wall=true end
  if result=="blink" then b.Position+=move*9 end
  if result=="retreat" then root.Position=origin-move*3;root.AssemblyLinearVelocity=move*17 end
  if result=="stealth" then hero.KakashiConcealed=true end
  run.Heartbeat:Fire()
  assert(now>=due or #hits==before,"no damage during windup")
 end
 hit()
 assert(#hits==before+(if result=="run" then 1 else 0),"windup exit: "..result)
 assert(packet.kind=="Hit" and (packet.missed==true)==(result~="run"),"explicit outcome: "..result)
 wall,hero.KakashiConcealed,root.Position,root.AssemblyLinearVelocity=false,false,origin,nil
end
-- The long windup lets a normal runner clear the weapon, the fixed leash
-- and even the entire history ring. Only that runner can still be hit.
do
 local body=hero.HumanoidRootPart
 local history=modules.MeleeHistory
 fighter.profileId="MadaraPerfectSusanoo"
 fighter.profile=config.Profiles[fighter.profileId]
 local reach=fighter.profile.MaxTargetDistance
 for _,scenario in {"runner","stopped","accelerated","dash","blink","late wall"} do
  ready()
  local count=#hits
  local initial=root.Position+move*(reach+rules.StartTolerance)
  body.Position=initial
  hero.Humanoid.WalkSpeed=17
  hero.NominalSpeed=17
  history.record(hero,body,now)
  assert(attack("Auto",hero)=="Started")
  local swing=fighter.logic.active
  local dt=swing.hitAt-swing.startedAt
  assert(dt>history.MaxAge)
  for i=1,30 do
   now=swing.startedAt+i*dt/30
   local distance=17*(now-swing.startedAt)
   if scenario=="blink" then distance=if i>=28 then 8 else 0 end
   if scenario=="dash" then distance*=2 end
   if scenario=="accelerated" then distance*=1.5;hero.Humanoid.WalkSpeed=25.5 end
   if scenario=="stopped" and i==30 then hero.Humanoid.WalkSpeed=0 end
   if scenario=="late wall" and i==30 then wallAt=initial.X+distance-.1 end
   body.Position=initial+move*distance
   history.record(hero,body,now)
   run.Heartbeat:Fire()
   if i<30 then assert(#hits==count,"no early swept damage") end
  end
  hit()
  local lands=scenario=="runner" or scenario=="stopped" or scenario=="accelerated"
  assert(#hits==count+(if lands then 1 else 0),"planted long swing: "..scenario)
  wallAt,hero.NominalSpeed,hero.Humanoid.WalkSpeed=nil,nil,17
 end
 fighter.profileId="OrangeNinja"
 fighter.profile=config.Profiles.OrangeNinja
end
-- Both heroes approach the swing at 17 studs/s with a server gap of 10.5, beyond start
-- reach. The attacker's screen shows the target where it was up to its
-- latency plus the interpolation delay earlier; the server rewinds that far.
do
 local body=hero.HumanoidRootPart
 hero.LifeId=1
 refs[hero]={character=hero,root=body,humanoid=hero.Humanoid,logic=state.new(),profileId=fighter.profileId,profile=fighter.profile}
 local speed,gap=17,10.5
 local function runFrame(planted)
  now+=.02
  if planted then gap+=speed*.02 else root.Position+=move*(speed*.02) end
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
  for _=1,20 do runFrame() end
  denied(mode,"interpolation alone does not cover this gap")
  ping=.18
  wall=true
  denied(mode,"wall must block a historical target")
  wall=false
  hero.LifeId+=1
  denied(mode,"old samples cannot select a new life")
  for _=1,20 do runFrame() end
  local before=#hits
  assert(attack(mode,hero)=="Started",mode.." rejected a fleeing hero shown in reach")
  assert(fighter.swingTarget==hero)
  local impact=packet.attack.hitAt
  local origin=root.Position
  for _=1,20 do
   runFrame(true)
   if now<impact then assert(#hits==before,"chase bypassed windup") end
  end
  assert(root.Position==origin)
  assert(#hits==before+1 and hits[#hits]==hero,mode.." must hit the fleeing hero exactly once")
  -- The admission cannot commit damage through a new wall or a blink.
  gap=10.5
  ready()
  for _=1,20 do runFrame() end
  assert(attack(mode,hero)=="Started")
  if mode=="Auto" then wall=true else gap+=12 end
  for _=1,20 do runFrame(true) end
  assert(#hits==before+1,mode.." must recheck at impact")
  wall,gap=false,10.5
  ping=0
 end
 refs[hero]=nil
end
-- The server's copy of a running attacker trails its client. A lead along its
-- velocity, capped at walk speed over the view delay, covers that and no more.
do
 local edge=fighter.profile.MaxTargetDistance+rules.StartTolerance
 local function place(gap,velocity)
  ready()
  root.AssemblyLinearVelocity=velocity
  hero.HumanoidRootPart.Position=root.Position+move*gap
  for _=1,10 do now+=.02;run.Heartbeat:Fire() end
 end
 place(edge+1.5,nil)
 assert(attack("Auto",hero)=="Rejected","a standing attacker gets no lead")
 place(edge+1.5,move*17)
 assert(attack("Auto",hero)=="Started","the trailing server copy of a running attacker")
 hit()
 place(edge+17*config.ViewDelay+.3,move*25.5)
 assert(attack("Auto",hero)=="Rejected","the lead is capped by walk speed")
 -- The request can precede the last approach snapshot. Keep its id,
 -- don't play a new swing, and never spend a cooldown on the wait.
 place(edge+17*config.ViewDelay+.3,move*17)
 local previousSerial, previousReady=fighter.logic.attackSerial,fighter.logic.nextAttackAt
 assert(attack("Auto",hero)=="Buffered")
 assert(not fighter.logic.active and fighter.logic.nextAttackAt==previousReady)
 now+=config.ViewDelay*.75;run.Heartbeat:Fire()
 assert(packet.reason=="OutOfReach" and fighter.logic.attackSerial==previousSerial,"a stale approach still fails")
 place(edge+17*config.ViewDelay+.3,move*17)
 assert(attack("Auto",hero)=="Buffered")
 local initialPosition=root.Position
 root.Position+=move*2.5
 root.AssemblyLinearVelocity=Vector3.zero
 now+=config.ViewDelay*.75;run.Heartbeat:Fire()
 assert(packet.kind=="Started" and packet.attack.requestId==serial and fighter.logic.attackSerial==previousSerial+1)
 hit()
 root.Position=initialPosition
 root.AssemblyLinearVelocity=nil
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
-- Drive the autonomous scheduler against the very same target lock, including
-- a summon with no player and no FighterStateService entry.
do
 local source=creep
 source.TeamId="Blue"
 local body=source.HumanoidRootPart
 body.Position=Vector3.zero
 body.CFrame=CFrame.lookAlong(body.Position,-move)
 body.AssemblyLinearVelocity=move*12+Vector3.yAxis*3
 source.Humanoid.Move=noop
 local function attackUnit(target,options)
  return npc.begin(source,target,now,.4,5,8,nil,options or {duration=.7})
 end
 local function position(gap)
  hero.HumanoidRootPart.Position=move*gap
  hero.HumanoidRootPart.CFrame=CFrame.lookAlong(move*gap,move)
 end
 for _,kind in {"Minion","Summon"} do
  source.EntityKind=kind
  now+=1
  position(5.1)
  assert(not attackUnit(hero),"AI starts only in actual reach")
  position(5)
  local n=#hits
  assert(attackUnit(hero) and not attackUnit(hero) and npc.count()==1)
  assert(body.CFrame.LookVector.X>.99 and body.AssemblyLinearVelocity.X==0 and body.AssemblyLinearVelocity.Y==3)
  npc.update(now+.39)
  assert(#hits==n)
  position(11)
  npc.update(now+.401)
  npc.update(now+.5)
  assert(#hits==n+1 and hits[#hits]==hero and npc.busy(source) and not attackUnit(hero),"runner, one contact, entire recovery")
  npc.update(now+.701)
  assert(npc.count()==0 and not attackUnit(hero),"recheck range on next swing")
  now+=1
  position(4)
  assert(attackUnit(hero) and npc.cancel(source) and not npc.cancel(source))
  for _,which in {"wall","blink","dead","stun","realm","life","expired","frame stall"} do
   now+=1
   position(4)
   local before=#hits
   local life,realm=hero.LifeId,hero.ObitoRealm
   assert(attackUnit(hero,{duration=.7,valid=function()return which~="expired" end}))
   if which=="wall" then wall=true
   elseif which=="blink" then position(26)
   elseif which=="dead" then hero.Humanoid.Health=0
   elseif which=="stun" then source.CombatState="Stunned"
   elseif which=="realm" then hero.ObitoRealm="Elsewhere"
   elseif which=="life" then hero.LifeId="Respawn" end
   if which~="frame stall" then npc.update(now+.41) end
   npc.update(now+.8)
   assert(#hits==before and npc.count()==0,kind.." failed "..which)
   wall=false
   hero.Humanoid.Health=500
   source.CombatState=nil
   hero.LifeId,hero.ObitoRealm=life,realm
  end
 end
 source.EntityKind="Tower"
 assert(not attackUnit(hero),"buildings retain a separate attack")
 print("PASS shared hero, minion and summon contact, recovery, invalidation, stall, building exclusion")
end
print("PASS server melee: planted swings, free aim, running targets, long windups, blink, dash, rewind under latency, ally wake, turn, farm, pin, buffer, wall, death, hiding, invulnerability, realm, life, round, 2500 inputs",swings,"swings")
