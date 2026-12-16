--!strict
-- Only client cosmetic copies are articulated. No forces or server weld changes.
local Shared=game.ReplicatedStorage:WaitForChild("Shared")
local Rig=require(Shared.Combat.SusanooRig)
local Poses=require(Shared.Combat.SusanooPoses)
local Spirit=require(script.Parent.ItachiSpirit)
local V={}
type Piece={part:BasePart,joint:string,bind:CFrame}
type Costume={parts:{Piece},form:number,trail:Trail?}
type State={position:Vector3,stride:number,movement:number,facing:Vector3,side:number,forward:number,turn:number,health:number,hitAt:number}
local costumes:{[Instance]:Costume}=setmetatable({},{__mode="k"}) :: any
local states:{[Model]:State}=setmetatable({},{__mode="k"}) :: any
local function prepare(folder:Instance):Costume
 local costume:Costume={parts={},form=0,trail=nil}
 for _,p in folder:GetChildren() do
  if not p:IsA("BasePart") then continue end
  local joint=p:GetAttribute("SusanooJoint");local bind=p:GetAttribute("CosmeticOffset")
  if typeof(joint)~="string" or typeof(bind)~="CFrame" then continue end
  local weld=p:FindFirstChild("FormVisualWeld");if weld then weld:Destroy() end
  p.Anchored=true;costume.form=(p:GetAttribute("SusanooVisualForm") or 0) :: number
  table.insert(costume.parts,{part=p,joint=joint,bind=bind})
  if p.Name=="SusanooSword" or p.Name=="Totsuka" then
   local half=if p.Name=="Totsuka" then p.Size.Y*.49 else nil
   local a=Instance.new("Attachment");a.Position=Vector3.new(0,half or 3.6,0);a.Parent=p
   local b=Instance.new("Attachment");b.Position=Vector3.new(0,if half then -half else -4.4,0);b.Parent=p
   local trail=Instance.new("Trail");trail.Name="SusanooSwordArc";trail.Attachment0=a;trail.Attachment1=b
   trail.Color=if p.Name=="Totsuka" then ColorSequence.new(Color3.fromRGB(255,221,134),Color3.fromRGB(255,55,17)) else ColorSequence.new(Color3.fromRGB(220,169,255),Color3.fromRGB(110,50,180))
   trail.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,.6),NumberSequenceKeypoint.new(1,1)})
   trail.Lifetime=.14;trail.MinLength=.08;trail.FaceCamera=true;trail.LightEmission=.7;trail.Enabled=false;trail.Parent=p;costume.trail=trail
  end
 end
 costumes[folder]=costume;return costume
end
local function number(model:Model,key:string):number
 local value=model:GetAttribute(key);return if typeof(value)=="number" then value else 0
end
function V.Update(model:Model,now:number,dt:number)
 local root=model:FindFirstChild("HumanoidRootPart");local h=model:FindFirstChildOfClass("Humanoid")
 if not root or not root:IsA("BasePart") or not h then return end
 local state=states[model]
 if not state then state={position=root.Position,stride=0,movement=0,facing=root.CFrame.LookVector,side=0,forward=0,turn=0,health=h.Health,hitAt=-math.huge};states[model]=state end
 local delta=(root.Position-state.position)*Vector3.new(1,0,1);state.position=root.Position
 local distance=delta.Magnitude;local speed=if dt>0 and distance<5 then distance/dt else 0
 state.movement+=(math.clamp(speed/18,0,1)-state.movement)*(1-math.exp(-dt*9))
 if distance<5 then state.stride+=distance*.62 end
 local localMove=if distance>.001 and distance<5 then root.CFrame:VectorToObjectSpace(delta.Unit) else Vector3.zero
 local smoothing=1-math.exp(-math.clamp(dt,0,.1)*10)
 state.side+=(localMove.X-state.side)*smoothing;state.forward+=(-localMove.Z-state.forward)*smoothing
 local facing=root.CFrame.LookVector
 local turn=if dt>0 and dt<.2 then math.clamp(math.atan2(state.facing:Cross(facing).Y,state.facing:Dot(facing))/dt/3,-1,1) else 0
 state.turn+=(turn-state.turn)*smoothing;state.facing=facing
 if h.Health<state.health-.1 then state.hitAt=now end;state.health=h.Health
 local at=number(model,"CombatLastAttackAt");local ends=number(model,"CombatAttackEndsAt");local hit=number(model,"CombatAttackHitAt")
 local duration=math.max(.01,ends-at);local phase=(now-at)/duration;local contact=(hit-at)/duration
 local attacking=now>=at and now<ends
 local activeForm=number(model,if model:GetAttribute("HeroId")=="Itachi" then "ItachiForm" else "SusanooForm")
 local cast=tostring(model:GetAttribute("SasukeCastPose"));local castAt=number(model,"SasukeCastPoseAt");local castEnd=number(model,"SasukeCastPoseUntil")
 local castPhase=math.clamp((now-castAt)/math.max(.01,castEnd-castAt),0,1)
 local striking=number(model,"ChidoriStrikeUntil")>now and model:GetAttribute("ChidoriVariant")=="SusanooChidori"
 local holding=model:GetAttribute("ChidoriHeld")==true and model:GetAttribute("ChidoriVariant")=="SusanooChidori"
 local ordinary=activeForm==2
 local itachi=ordinary and model:GetAttribute("HeroId")=="Itachi"
 local pose=if ordinary then Poses.ordinaryIdle(now,state.stride,state.movement,h.FloorMaterial==Enum.Material.Air,state.side,state.forward,state.turn) else Poses.idle(now,state.stride,state.movement,h.FloorMaterial==Enum.Material.Air)
 if not itachi and activeForm>=2 and attacking and not holding and not striking then
  pose=if ordinary then Poses.ordinaryAttack(phase,contact,number(model,"CombatAttackSerial")) else Poses.attack(phase,contact,number(model,"CombatAttackSerial"))
 end
 if striking then pose=Poses.cast("Thrust",math.clamp((number(model,"ChidoriStrikeUntil")-now)/.25,0,1))
 elseif holding then
  pose=Poses.cast("Chidori",math.clamp((now-number(model,"ChidoriReadyAt")+.8)/.6,0,1))
  if attacking then
   local reach=if phase<=contact then math.clamp((phase-contact*.35)/math.max(.01,contact*.65),0,1) else math.clamp(1-(phase-contact)/math.max(.01,1-contact),0,1)
   pose=Poses.blend(pose,Poses.cast("Thrust",1),reach)
  end
 elseif now<castEnd and activeForm>=2 and (cast=="Enton" or cast=="EntonMagatama" or cast=="SusanooTriple" or cast=="IndraArrow") then
  local weight=if castPhase<.7 then math.clamp(castPhase/.25,0,1) else (1-castPhase)/.3
  pose=Poses.blend(pose,Poses.cast("Bow",1),weight)
 end
 local sweeping=false
 local shield,throw=0,0
 local seal=false
 if itachi and not attacking then
  local age=now-number(model,"ItachiCastAt")
  local action=model:GetAttribute("ItachiCast")
  if action=="ItachiSeal" and age>=0 and age<1 then
   seal=true;phase=age;contact=.7
  elseif action=="ItachiYasaka" and age>=0 and age<.72 then
   throw=math.min(1,age/.17,(.72-age)/.43)
  elseif action=="ItachiYata" and age>=0 and age<3 then
   shield=math.min(1,age/.22,(3-age)/.26)
   shield=shield*shield*(3-2*shield)
  end
 end
 if ordinary and not attacking and now>=castEnd then pose=Poses.recoil(pose,math.max(0,1-(now-state.hitAt)/.35)^2) end
 local appear=math.clamp((now-number(model,"SusanooFormAt"))/.9,0,1)
 if appear<1 then pose=Poses.blend(Poses.cast("Appear",appear),pose,appear) end
 local bob=math.sin(now*1.8)*(if ordinary then .07 else .035)+math.abs(math.sin(state.stride))*(if ordinary then .1 else .05)*state.movement
 local frame=root.CFrame*CFrame.new(0,bob-(1-appear)^2*.6,0)
 if itachi and attacking then
  local facing=model:GetAttribute("CombatSwingDirection")
  if typeof(facing)=="Vector3" and facing.Magnitude>.01 then
   local w=math.clamp(math.min(phase/math.max(.01,contact),(1-phase)/math.max(.01,1-contact))*1.8,0,1)
   frame=frame:Lerp(CFrame.lookAlong(frame.Position,facing),w)
  end
 end
 for _,folder in model:GetChildren() do
  if folder.Name~="DisplayedHeroAppearance" and folder.Name~="ItachiAvatar" then continue end
  local costume=costumes[folder] or prepare(folder)
  if costume.form<2 then continue end
  local transforms=Rig.frames(pose,costume.form)
  if itachi then
   sweeping=Spirit.animate(transforms,now,if attacking or seal then phase else 0,contact,number(model,"CombatAttackSerial"),seal,shield,appear,throw)
  end
  for _,piece in costume.parts do
   if piece.part.Parent then
    local offset=(transforms[piece.joint] or CFrame.identity)*piece.bind
    piece.part.CFrame=frame*offset
   end
  end
  if costume.trail then costume.trail.Enabled=sweeping or activeForm>=3 and attacking and not holding and not striking and phase>contact*.55 and phase<contact+.14 end
 end
end
return V
