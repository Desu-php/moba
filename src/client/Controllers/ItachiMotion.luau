--!strict
-- 60 Hz IET25 samples. One bank for all players and both clone types.
local clip=require(script.Parent.PoseClipBank)(require(script.Parent.ItachiClips))
local strikes={"A","B","C"}
local peaks={.35,.58,.4}
local gestures:{[string]:string}={
 ItachiFire="Seal",ItachiPhoenix="Seal",ItachiBlackFire="Seal",ItachiJump="Gold",
 ItachiCrow="Spell",ItachiWater="Three",ItachiTsuki="Tsuki",ItachiUtakata="Gold",
 ItachiSusanoo="Slam",ItachiSeal="Slam",ItachiYasaka="Gold",ItachiYata="Six",
}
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
  blend=math.clamp(math.min(t*9,(1-t)*6),0,1)
 elseif age>=0 and age<duration then
  local phase=age/duration
  if gestures[cast]=="Seal" then phase=math.min(.60,age*.8)+.4*math.clamp((age-duration+.45)/.45,0,1) end
  overlay=clip(gestures[cast] or "Tsuki",phase,moving)
  blend=math.clamp(math.min(age/.09,(duration-age)/.13),0,1)
 end
 if overlay then
  for joint,frame in overlay do pose[joint]=pose[joint]:Lerp(frame,blend) end
 end
 return pose
end
-- Large changes in the source or a server correction can otherwise skip
-- the windup. Limit joint travel by elapsed time, including the recovery.
local angularSpeed=math.rad(840)
local function blend(previous:CFrame,target:CFrame,alpha:number,dt:number):CFrame
 local _,angle=previous:ToObjectSpace(target):ToAxisAngle()
 if angle*alpha>angularSpeed*dt then alpha=angularSpeed*dt/angle end
 return previous:Lerp(target,alpha)
end
return {sample=sample,blend=blend}
