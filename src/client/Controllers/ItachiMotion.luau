--!strict
-- 60 Hz IET25 samples. One bank for all players and both clone types.
local clip=require(script.Parent.PoseClipBank)(require(script.Parent.ItachiClips))
local strikes={"A","B","C"}
local peaks={.35,.58,.4}
local D=require(game.ReplicatedStorage.Shared.Abilities.ItachiDefinitions)
local Casts=require(game.ReplicatedStorage.Shared.Combat.SasukeCastPoses)
local rot=CFrame.Angles
local function smooth(t:number):number
 t=math.clamp(t,0,1)
 return t*t*(3-2*t)
end
-- Sample the useful arc of each source take. The end of Slam is a fast reset
-- in the reference, so recover into the live locomotion pose instead.
local function gesture(id:string,age:number,duration:number,airborneFan:boolean)
 local u=age/duration
 local entry=smooth(age/math.min(.2,duration*.31))
 local exit=smooth((duration-age)/math.min(.28,duration*.34))
 local w=entry*exit
 local breath=math.sin(age*4.6)
 local p
 if D.Spells[id] and D.Spells[id].line=="ItachiFire" then
  local angles=Casts.sample(id,u,{})
  p={}
  for joint,v in angles do p[joint]=rot(v[1],v[2],v[3]) end
  -- Each take already includes its entry. Keep the last volley on the
  -- release pose through shot 20 instead of fading during the final shots.
  w=1
  if airborneFan then
   local tuck=smooth(age/.13)*smooth((duration-age)/.2)
   p.RightHip=rot(.83*tuck,0,.08*tuck);p.RightKnee=rot(-1.17*tuck,0,0)
   p.LeftHip=rot(-.34*tuck,0,0);p.LeftKnee=rot(-.5*tuck,0,0)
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
 return p,w
end
type Pose = {[string]:CFrame}
local function sample(m:Model,now:number,key:string,t:number,serial:number?,contact:number?,humanoid:Humanoid,attackAt:number):(Pose?,number,boolean)
 if key=="Stun" then return nil,0,false end
 local strike=m:GetAttribute("ItachiStrikeAt") :: number?
 if typeof(strike)=="number" and now>=strike and now-strike<.52 then
  t=(now-strike)/.52;serial=math.floor(strike*10);contact=.23/.52;attackAt=strike
 end
 local start=(m:GetAttribute("ItachiCastAt") or 0) :: number
 local age=now-start
 local duration=(m:GetAttribute("ItachiDuration") or 0) :: number
 if age>=0 and age<duration and (not contact or start>=attackAt) then
  local cast=tostring(m:GetAttribute("ItachiCast"))
  if cast~="ItachiEye" or m:GetAttribute("ItachiEye")==true then
   -- A backwards leap has horizontal speed too. Tuck only while actually
   -- airborne so an obstructed leap can still cast with planted feet.
   local airborneFan=cast=="ItachiJump" and humanoid.FloorMaterial==Enum.Material.Air
   local pose,weight=gesture(cast,age,duration,airborneFan)
   return pose,weight,airborneFan
  end
 end
 if contact and serial then
  local i=1+(serial-1)%3
  local hit=math.clamp(contact,.05,.95)
  local phase=if t<hit then peaks[i]*t/hit else peaks[i]+(1-peaks[i])*(t-hit)/(1-hit)
  return clip(strikes[i],phase),smooth(math.min(t*9,(1-t)*6)),false
 end
 return nil,0,false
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
