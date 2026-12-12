--!strict
-- Overlay the shared locomotion and melee clips on every observing client.
local Motion={}
local function r(x:number,y:number?,z:number?):{number}
 return {math.rad(x),math.rad(y or 0),math.rad(z or 0)}
end
function Motion.pose(model:Model,now:number,p:{[string]:{number}},key:string)
 local start=(model:GetAttribute("GuyCastAt") or 0) :: number
 local finish=(model:GetAttribute("GuyBusyUntil") or 0) :: number
 if now>=finish or model:GetAttribute("CombatState")=="Stunned" then
  if key=="Idle" then
   p.Waist=r(-8+2*math.sin(now*3),-24);p.Neck=r(6,24)
   p.RightShoulder=r(45,-9,22);p.RightElbow=r(69)
   p.LeftShoulder=r(60,8,-16);p.LeftElbow=r(38)
   p.LeftHip=r(19,5,-9);p.LeftKnee=r(-22);p.RightHip=r(-6,-12,9)
  end
  return
 end
 local id=model:GetAttribute("GuyCast")
 local t=math.clamp((now-start)/math.max(.01,finish-start),0,1)
 local wave=math.sin(math.pi*t)
 local punch=math.sin((now-start)*32)
 local function fists(phase:number)
  p.Waist=r(-17,24*phase);p.Neck=r(13,-19*phase)
  p.RightShoulder=r(52+51*phase,0,17);p.LeftShoulder=r(52-51*phase,0,-17)
  p.RightElbow=r(49-45*phase);p.LeftElbow=r(49+45*phase)
 end
 if id=="GuySenpu" or id=="GuyJump" then
  local turn=math.clamp((t-.1)/.78,0,1)
  local kick=math.sin(math.pi*turn)
  p.Root=r(0,if id=="GuySenpu" then 360*turn else 0,-22*kick)
  p.Waist=r(-18,12,-14*kick);p.RightShoulder=r(-26,0,61);p.LeftShoulder=r(31,0,-58)
  p.RightHip=r(119*kick,8,22);p.RightKnee=r(-72*(1-kick));p.RightAnkle=r(-21)
  p.LeftHip=r(46*wave);p.LeftKnee=r(-88*wave)
 elseif id=="GuyGate" then
  local release=math.clamp((t-.28)*4,0,1)
  p.Root={0,0,0,-.48*(1-release)}
  p.Waist=r(-37+54*release);p.Neck=r(21-46*release)
  p.LeftHip=r(46-32*release,0,-16);p.RightHip=r(46-32*release,0,16)
  p.LeftKnee=r(-59+41*release);p.RightKnee=p.LeftKnee
  p.RightShoulder=r(62-94*release,24,45*release);p.LeftShoulder=r(62-94*release,-24,-45*release)
  p.RightElbow=r(112-99*release);p.LeftElbow=p.RightElbow
 elseif id=="GuyNingame" then
  p.Waist=r(-61*wave,18);p.RightHip=r(74*wave);p.LeftKnee=r(-99*wave)
  p.RightShoulder=r(55-25*wave,4,8);p.LeftShoulder=r(-39,0,-43)
  p.Root={0,0,0,-.75*wave}
 elseif id=="GuyOmote" or id=="GuyUra" then
  fists(if id=="GuyUra" then punch else .3)
  local flight=math.clamp((t-.2)/.7,0,1)
  p.Root={math.rad(-345*flight),math.rad(360*flight),0,3.6*math.sin(math.pi*flight)}
  p.RightHip=r(112*math.sin(math.pi*math.min(1,t*2.3)));p.LeftHip=r(42);p.LeftKnee=r(-69)
 elseif id=="GuyTiger" then
  local close=math.clamp((t-.17)*5,0,1)
  p.Waist=r(6-32*close)
  p.RightShoulder=r(39+71*close,15,78-96*close);p.LeftShoulder=r(39+71*close,-15,-78+96*close)
  p.RightElbow=r(60-52*close);p.LeftElbow=p.RightElbow
 elseif id=="GuyNight" then
  local release=math.clamp((t-.77)*12,0,1)
  p.Root={0,0,0,-.67+release};p.Waist=r(-49+71*release,17,-18*release)
  p.RightHip=r(70+45*release);p.RightKnee=r(-99+93*release);p.RightAnkle=r(-29)
  p.LeftHip=r(15-52*release);p.LeftKnee=r(-71+50*release)
  p.RightShoulder=r(-42,0,29);p.LeftShoulder=r(59-110*release,0,-33)
 elseif id=="GuyNunchaku" then
  fists(wave);p.RightWrist=r(0,360*t,58*wave)
 else
  fists(if id=="GuyAsa" then punch else math.sin(math.pi*math.min(1,t*1.65)))
 end
end
return Motion
