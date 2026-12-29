--!nocheck
-- run-guide.ps1 inserts the real client modules. The scene, clock,
-- animation and remote are deterministic. Server damage is tested separately.
local function noop() end
local function yes() return true end
local function no() return false end
local function signal()
	return {Connect=function(self,f) self.fire=f end}
end
local now = 10
local os = {clock=function() return now end}
local Enum = {PreferredInput={Touch=1}, Material={Air=1}, HumanoidRigType={R6=1}}
local RaycastParams = {new=function() return {} end}
local OverlapParams = RaycastParams
local Vector3 = {}
function Vector3.new(x,y,z)
	return setmetatable({X=x,Y=y,Z=z,Magnitude=math.sqrt(x*x+y*y+z*z)},Vector3)
end
function Vector3.__mul(a,b)
	if type(b)=="number" then return Vector3.new(a.X*b,a.Y*b,a.Z*b) end
	return Vector3.new(a.X*b.X,a.Y*b.Y,a.Z*b.Z)
end
function Vector3.__index(v,k)
	if k=="Unit" then return v*(1/v.Magnitude) end
	if k=="Dot" then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
end
function Vector3.__add(a,b) return Vector3.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
function Vector3.__sub(a,b) return a+b*(-1) end
function Vector3.__unm(a) return a*(-1) end
local zero, right = Vector3.new(0,0,0), Vector3.new(1,0,0)
Vector3.zero,Vector3.yAxis = zero,Vector3.new(0,1,0)

local function field(self,k) return self[k] end
local function object(class)
	return {Parent=true, IsA=function(_,c) return class==c end, HasTag=no,
		GetAttribute=field, FindFirstChild=field, FindFirstChildOfClass=field,
		WaitForChild=field, GetAttributeChangedSignal=signal}
end
local actors = {}
local function unit(kind,x,team)
	local model,hp,body = object("Model"),object("Humanoid"),object("BasePart")
	model.EntityKind,model.TeamId,model.LifeId = kind,team,1
	model.Humanoid,model.HumanoidRootPart = hp,body
	hp.Parent,hp.Health,hp.MaxHealth,hp.WalkSpeed,hp.HipHeight = model,500,500,17,2
	body.Parent,body.Position,body.Size = model,right*x,Vector3.new(2,2,2)
	table.insert(actors,hp)
	return model
end
local player,own = object("Player"),unit("Hero",0,"Blue")
player.Character,player.TeamId = own,"Blue"
player.CharacterAdded,player.CharacterRemoving = signal(),signal()
local hero,creep = unit("Hero",15,"Red"),unit("Minion",4,"Red")
local root = own.HumanoidRootPart
local workspace = {
	GetServerTimeNow=os.clock, GetDescendants=function() return actors end,
	DescendantAdded=signal(), DescendantRemoving=signal(),
	CurrentCamera={WorldToScreenPoint=function(_,p) return p,true end},
	Blockcast=noop, Raycast=function(_,_,v) return if v.Y<0 then {} else nil end,
	GetPartBoundsInRadius=function(_,origin,radius,params)
		local result = {}
		for _,part in params.IncludeInstances do
			if (part.Position-origin).Magnitude<=radius then table.insert(result,part) end
		end
		return result
	end,
}
local packets,remote,storage = {},object("RemoteEvent"),object("ReplicatedStorage")
function remote:FireServer(...) table.insert(packets,table.pack(...)) end
remote.OnClientEvent=signal()
storage.CombatRemotes=object("Folder")
storage.CombatRemotes.BasicAttack,storage.CombatRemotes.CombatEvent=remote,remote
local config = require("../src/shared/Config/CombatConfig")
storage.Shared = {
	Config={CombatConfig=config, DebugConfig={}, KuramaAvatarConfig=require("../src/shared/Config/KuramaAvatarConfig")},
	Combat={
		EnemyVisibility=require("../src/shared/Combat/EnemyVisibility"),
		AbilityReach=require("../src/shared/Combat/AbilityReach"),
		CombatProtocol=require("../src/shared/Combat/CombatProtocol"),
		BasicAttackRules=require("../src/shared/Combat/BasicAttackRules"),
		MeleeSelection=require("../src/shared/Combat/MeleeSelection"),
		MeleeOrders=require("../src/shared/Combat/MeleeOrders"),
	},
	Game={CloneIdentity=require("../src/shared/Game/CloneIdentity"),StructureRules=require("../src/shared/Game/StructureRules"), FountainZone={Protects=no}},
	Abilities={},
}
local game = {GetService=field, Players={LocalPlayer=player}, UserInputService={PreferredInput=1},
	ReplicatedStorage=storage, RunService={Heartbeat=signal()}}
local modules = {
	NpcViews={get=function(model) return model end},
	KamuiVisibility={hidden=function(target) return target.Hidden end},
	CameraController={CanAim=yes, CanMove=yes, SetTouchDirection=noop},
	AbilityController={SelectedAbility=no, ThrowEquipped=no}, ItemThrowInput={selected=no},
	TrainingLesson=require("../src/client/Controllers/TrainingLesson"),
	AnimationController={Start=noop, Play=noop, Stop=noop}, VFXController={Start=noop, Swing=noop, Hit=noop, Shake=noop},
	RoundController={Watch=noop, Accepts=yes},
}
local script = {Parent=modules}
local function require(v) return v or {} end
modules.AbilityBodyPick=(function()
-- MODULE_AbilityBodyPick
end)()
modules.AbilityTargeting=(function()
-- MODULE_AbilityTargeting
end)()
modules.CombatController=(function()
-- MODULE_CombatController
end)()
local melee=(function()
-- MODULE_MeleeController
end)()
local combat=modules.CombatController
combat.Start()
own.CombatProfileId="OrangeNinja"
local function guide() return melee.Guide(root,config.Profiles[own.CombatProfileId]) end

-- The automatic preview and the movement order must prefer the same enemy.
assert(guide()==hero, "preview hero at 15 over minion at 4")
melee.Begin("Main",false)
assert(guide()==hero and melee.Motion(zero).X==1 and #packets==0, "approach before attacking")
now+=.06
assert(melee.Motion(-right).X==-1, "retreat overrides the approach")
now+=.06
assert(melee.Motion(zero)==zero and #packets==0, "retreat cancels a tap")

-- A released tap no longer owns motion. The predicted and accepted attack
-- must still own the guide, even after damage and before recovery ends.
melee.TogglePin(hero)
player.MeleeButton="Farm"
assert(guide()==creep, "farm preview overrides the pin")
melee.Begin("Farm",false)
player.MeleeButton=nil
local first=packets[1]
assert(#packets==1 and first[4]=="Auto" and first[5]==creep)
assert(combat.SwingTarget()==creep and guide()==creep, "pending farm swing")
local snap={character=own, profileId=own.CombatProfileId, revision=1, mode="Attacking",
	attackSerial=1, step=1, nextAttackAt=now+.64}
local attack={id=1,requestId=first[1],step=1,startedAt=now,hitAt=now+.15,endsAt=now+.42}
local lesson=modules.TrainingLesson
lesson.start(0)
lesson.observe("Move")
assert(lesson.nextStep(0)=="Attack")
now+=.05
remote.OnClientEvent.fire({kind="Started",snapshot=snap,attack=attack})
assert(lesson.nextStep(0)=="Cancel","lesson waits for accepted swing")
lesson.stop()
assert(combat.SwingTarget()==creep and guide()==creep, "accepted farm swing")
now=attack.hitAt
remote.OnClientEvent.fire({kind="Hit",snapshot=snap,attackId=1,step=1,hits={{character=creep,position=right*4}}})
creep.Hidden=true
assert(guide()==nil, "do not light up a bystander when the victim disappears")
creep.Hidden=false
now=attack.endsAt-.001
assert(guide()==creep and melee.Motion(right)==zero, "target and feet stay committed through recovery")
now=attack.endsAt
assert(combat.SwingTarget()==nil and guide()==hero, "return to the main preview on time")

-- Restrict both preview and tap to admissible targets with approach disabled.
now=snap.nextAttackAt-.08
player.MeleeAutoApproach=false
assert(guide()==creep, "ignore a distant automatic target")
melee.TogglePin(hero)
melee.Begin("Main",false)
assert(guide()==hero and melee.Motion(zero)==zero and #packets==1, "no walking or substituting a pinned target")
assert(combat.MeleeNotice()=="Вне дальности")
melee.Cancel(true)
assert(guide()==creep, "explicit cancel clears the pin")
melee.Begin("Main",false)
assert(#packets==2 and packets[2][5]==creep, "no approach sends the nearby minion")
snap=table.clone(snap)
snap.mode,snap.revision="Idle",2
remote.OnClientEvent.fire({kind="Buffered",snapshot=snap,requestId=packets[2][1]})
hero.HumanoidRootPart.Position=right*6
assert(combat.GetDiagnostics().queued and guide()==creep and melee.Motion(right)==right,
	"buffered focus survives a closer hero without planting the attacker early")
remote.OnClientEvent.fire({kind="Rejected",character=own,requestId=packets[2][1]})
now+=.2
assert(guide()==hero and combat.SwingTarget()==nil, "rejection releases focus")
hero.CombatBodyRadius=storage.Shared.Config.KuramaAvatarConfig.BodyRadius
hero.HumanoidRootPart.Position=right*(7.5+hero.CombatBodyRadius)
assert(guide()==hero, "the attack guide reaches the edge of a large body")
hero.CombatBodyRadius=nil
assert(guide()==creep, "leaving the form immediately removes the body's extra reach")
hero.HumanoidRootPart.Position=Vector3.new(7.51,0,0)
assert(guide()==creep)
hero.HumanoidRootPart.Position=Vector3.new(7.5,3.01,0)
assert(guide()==creep)
hero.HumanoidRootPart.Position=Vector3.new(7.5,3,0)
assert(guide()==hero, "admission uses horizontal reach and separate height")
melee.Begin("Main",false)
assert(#packets==3 and packets[3][5]==hero and combat.SwingTarget()==hero, "tap agrees at the exact edge")
melee.Cancel(true)
player.MeleeAutoApproach=true
hero.HumanoidRootPart.Position=right*15
remote.OnClientEvent.fire({kind="Rejected",character=own,requestId=packets[3][1],reason="OutOfReach"})
now+=.2
assert(combat.SwingTarget()==nil and melee.Motion(zero)==zero and guide()==hero and #packets==3,
	"a rejection cannot resume a cancelled order")

-- A short movement can finish before the server observes the first physics
-- sample. Never spend the only retry immediately or switch to a nearer unit.
local function rejectLatest()
	remote.OnClientEvent.fire({kind="Rejected",character=own,requestId=packets[#packets][1],reason="OutOfReach"})
end
local function shortApproach()
	now+=1
	root.Position=zero
	hero.HumanoidRootPart.Position=right*7.9
	local before=#packets
	melee.Begin("Main",false)
	assert(melee.Motion(zero).X>.999 and #packets==before)
	root.Position=right*1
	now+=.06
	melee.Motion(zero)
	assert(#packets==before+1 and packets[#packets][5]==hero)
	now+=.05
	rejectLatest()
	now+=.14
	assert(melee.Motion(zero)==zero and #packets==before+1 and guide()==hero, "wait for position replication")
end
shortApproach()
local previous=#packets
now+=.2
assert(melee.Motion(zero)==zero and #packets==previous,"short step can still be interpolating at 390 ms")
now+=.1
melee.Motion(zero)
assert(#packets==previous+1 and packets[#packets][5]==hero, "recheck precisely the original hero")
rejectLatest()
now+=.5
melee.Motion(zero)
assert(#packets==previous+1 and combat.MeleeNotice()=="Вне дальности", "only one retry")
shortApproach()
previous=#packets
assert(melee.Motion(-right).X==-1)
now+=.4
melee.Motion(zero)
assert(#packets==previous,"turning the stick during the wait cancels the retry")
print("PASS TouchGuide: preview, tap, retreat, farm prediction through recovery, visibility, buffer, reach, single retry, cancel")
