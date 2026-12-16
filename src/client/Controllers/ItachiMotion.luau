--!strict
-- 60 Hz IET25 samples. One bank for all players and both clone types.
local clip=require(script.Parent.PoseClipBank)(require(script.Parent.ItachiClips))
local strikes={"A","B","C"}
local peaks={.35,.58,.4}
local D=require(game.ReplicatedStorage.Shared.Abilities.ItachiDefinitions)
local rot=CFrame.Angles
local function smooth(t:number):number
 t=math.clamp(t,0,1)
 return t*t*(3-2*t)
end
-- Sample the useful arc of each source take. The end of Slam is a fast reset
-- in the reference, so recover into the live locomotion pose instead.
local function gesture(id:string,age:number,duration:number,moving:boolean,base:CFrame)
 local u=age/duration
 local entry=smooth(age/math.min(.2,duration*.31))
 local exit=smooth((duration-age)/math.min(.28,duration*.34))
 local w=entry*exit
 local breath=math.sin(age*4.6)
 local p
 if id=="ItachiFire" or id=="ItachiPhoenix" or id=="ItachiBlackFire" then
  local sign=smooth(age/.19)
  local puff=if id=="ItachiPhoenix" then .5+.5*math.cos((age-.2)*math.pi*10) else .15*breath
  local black=if id=="ItachiBlackFire" then smooth((age-2.65)/.35) else 0
  p=clip("Seal",.08+.26*sign+.012*breath,false)
  p.Waist*=rot(-.17-.065*puff-.08*black,0,0)
  p.Neck*=rot(.12+.045*puff,.02*breath,0)
  p.RightShoulder*=rot(.09+.034*puff,0,-.07)
  p.LeftElbow*=rot(.06*breath,0,0)
  w=smooth(age/.15)*smooth((duration-age)/.17)
 elseif id=="ItachiJump" then
  local fire=smooth((age-.04)/.19)
  p=clip("Gold",.17+.41*fire+.22*u,false)
  p.Waist*=rot(.25-.46*fire,.28-.53*fire,.06)
  if not moving then
   p.RightHip=rot(.83,0,.08);p.RightKnee=rot(-1.17,0,0)
   p.LeftHip=rot(-.34,0,0);p.LeftKnee=rot(-.5,0,0)
  end
 elseif id=="ItachiUtakata" or id=="ItachiCrow" or id=="ItachiYasaka" then
  local reach=smooth((u-.12)/.33)
  local throw=id=="ItachiYasaka"
  p=clip("Gold",.09+.48*reach+.22*u,true)
  p.Waist=rot(-.12*reach,.17-.26*reach,0)
  p.Neck=rot(-.04,.09*reach,0)
  p.RightShoulder=rot(.57+reach*(if throw then 1.12 else .89),.13,if id=="ItachiCrow" then .55 else -.08)
  p.RightElbow=rot(1.24-1.12*reach,0,0)
  p.RightWrist=rot(-.16,.12,-.28*reach)
  if not throw then p.LeftShoulder=rot(.19,0,-.15);p.LeftElbow=rot(.42,0,0) end
 elseif id=="ItachiWater" or id=="ItachiPaper" or id=="ItachiMirror" then
  local open=smooth((u-.32)/.48)
  p=clip("Seal",.13+.23*smooth(u/.44)+.09*open,false)
  p.Waist*=rot(if id=="ItachiWater" then -.34 else -.09,.12*open,0)
  if id=="ItachiMirror" then
   p.LeftShoulder=rot(.58+.58*open,-.28,-.34*open)
   p.LeftElbow=rot(1.25-.87*open,0,0)
  elseif id=="ItachiPaper" then p.RightWrist*=rot(.18,-.5*open,0) end
 elseif id=="ItachiSusanoo" or id=="ItachiSeal" or id=="ItachiRibs" or id=="ItachiYata" then
  local guard=id=="ItachiYata"
  local drive=if guard then smooth(age/.24) else smooth((u-.16)/.52)
  p=clip("Slam",.06+.65*drive+.016*breath,true)
  p.Waist=rot(-.1*drive,if guard then .2 else .19-.44*drive,0)
  p.Neck=rot(-.06,if guard then -.2 else -.19+.44*drive,0)
  if guard or id=="ItachiRibs" then
   p.LeftShoulder=rot(1.08,-.15,-.25)
   p.LeftElbow=rot(1.05,.32,.1)
   p.RightShoulder=rot(.38,.21,.15);p.RightElbow=rot(.74,0,0)
  end
 else
  -- Ocular casts lead with the head. Keep the gaze anchored through each pulse.
  local tsuki=id=="ItachiTsuki"
  local pulse=if tsuki then math.cos(age*math.pi*2/D.TsukiTick) else math.sin(math.pi*u)
  local side=if id=="ItachiFlame" or id=="ItachiDark" then -1 else 1
  p=clip("Tsuki",smooth(u),false)
  p.Neck=rot(-.24+.11*pulse,-side*.17,side*.13)
  p.Waist*=rot(-.09-.04*pulse,side*.14,0)
  if id=="ItachiEye" or id=="ItachiFlame" or id=="ItachiLoop" then
   p.RightShoulder=rot(.69,.32,-.36)
   p.RightElbow=rot(1.9,0,0);p.RightWrist=rot(-.18,-.45,.13)
   if id=="ItachiLoop" then p.LeftShoulder=rot(.85,-.2,-.25);p.LeftElbow=rot(1.07,0,0) end
  elseif not tsuki then
   p.LeftShoulder=rot(if id=="ItachiExtinguish" then 1.13 else .52,-.31,-.13)
   p.LeftElbow=rot(if id=="ItachiBind" then 1.63 else .73,0,0)
  end
 end
 -- The locomotion takes carry a 43-degree stance or a running lean.
 -- Counter it at the waist so the hands keep aiming along the combat root.
 if moving or not p.Root then
  p.Waist=base:Inverse()*(p.Root or CFrame.identity)*p.Waist
  p.Root=nil
  p.LeftHip=nil;p.RightHip=nil;p.LeftKnee=nil;p.RightKnee=nil;p.LeftAnkle=nil;p.RightAnkle=nil
 end
 return p,w
end
local function sample(m:Model,now:number,key:string,t:number,serial:number?,contact:number?)
 local moving=key=="Run"
 local root=m:FindFirstChild("HumanoidRootPart")
 if root and root:IsA("BasePart") and contact then moving=(root.AssemblyLinearVelocity*Vector3.new(1,0,1)).Magnitude>1.5 end
 local strike=m:GetAttribute("ItachiStrikeAt")
 if typeof(strike)=="number" and now-strike<.52 then
  t=math.clamp((now-strike)/.52,0,1);serial=math.floor(strike*10);contact=.45
 end
 if key=="Stun" then return nil end
 local pose=if moving then clip("Walk",now%.64/.64) else clip("Ready",now%1.8/1.8)
 local start=(m:GetAttribute("ItachiCastAt") or 0) :: number
 local age=now-start
 local duration=(m:GetAttribute("ItachiDuration") or 0) :: number
 local cast=tostring(m:GetAttribute("ItachiCast"))
 local overlay=nil
 local blend=1
 if contact and serial then
  local i=1+(serial-1)%3
  local hit=math.clamp(contact,.05,.95)
  local phase=if t<hit then peaks[i]*t/hit else peaks[i]+(1-peaks[i])*(t-hit)/(1-hit)
  overlay=clip(strikes[i],phase,moving)
  blend=smooth(math.min(t*9,(1-t)*6))
 elseif age>=0 and age<duration and (cast~="ItachiEye" or m:GetAttribute("ItachiEye")==true) then
  overlay,blend=gesture(cast,age,duration,moving,pose.Root)
 end
 if overlay then
  for joint,frame in overlay do pose[joint]=pose[joint]:Lerp(frame,blend) end
 end
 return pose
end
-- Large changes in the source or a server correction can otherwise skip
-- the windup. Limit joint travel by elapsed time, including the recovery.
local angularSpeed=math.rad(660)
local function blend(previous:CFrame,target:CFrame,alpha:number,dt:number):CFrame
 local _,angle=previous:ToObjectSpace(target):ToAxisAngle()
 if angle*alpha>angularSpeed*dt then alpha=angularSpeed*dt/angle end
 return previous:Lerp(target,alpha)
end
return {sample=sample,blend=blend}
