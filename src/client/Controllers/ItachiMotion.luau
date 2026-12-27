--!strict
-- 60 Hz IET25 samples. One bank for all players and both clone types.
local clip=require(script.Parent.PoseClipBank)(require(script.Parent.ItachiClips))
local Motion=require(script.Parent.CastMotion)
local strikes={"A","B","C"}
local peaks={.35,.58,.4}
local D=require(game.ReplicatedStorage.Shared.Abilities.ItachiDefinitions)
local Casts=require(game.ReplicatedStorage.Shared.Combat.SasukeCastPoses)
local rot=CFrame.Angles
local function smooth(t:number):number
 t=math.clamp(t,0,1)
 return t*t*(3-2*t)
end
local function gesture(id:string,age:number,duration:number,airborneFan:boolean)
 local u=age/duration
 -- A long channel needs a short entry even when the target can interrupt it.
 local phase=u
 if id=="ItachiTsuki" or id=="ItachiYata" then
  phase=if age<.3 then .15*age/.3 elseif duration-age<.3 then 1-.15*(duration-age)/.3
   else .15+.7*(age-.3)/(duration-.6)
 end
 local take=Motion.sample("Itachi",id,phase)
 if take then
  if id=="ItachiTsuki" then
   local pulse=math.cos(age*math.pi*2/D.TsukiTick)*smooth(age/.3)*smooth((duration-age)/.3)
   take.Neck*=rot(.095*pulse,0,0)
   take.Waist*=rot(-.035*pulse,0,0)
  end
  return take,1
 end
 local entry=smooth(age/math.min(.2,duration*.31))
 local exit=smooth((duration-age)/math.min(.28,duration*.34))
 local w=entry*exit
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
 else
  -- Retain the original ocular poses for black flame and extinguish.
  local pulse=math.sin(math.pi*u)
  local side=if id=="ItachiFlame" then -1 else 1
  p=clip("Tsuki",smooth(u),false)
  p.Neck=rot(-.24+.11*pulse,-side*.17,side*.13)
  p.Waist*=rot(-.09-.04*pulse,side*.14,0)
  if id=="ItachiFlame" then
   p.RightShoulder=rot(.69,.32,-.36)
   p.RightElbow=rot(1.9,0,0);p.RightWrist=rot(-.18,-.45,.13)
  else
   p.LeftShoulder=rot(1.13,-.31,-.13);p.LeftElbow=rot(.73,0,0)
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
