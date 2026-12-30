--!strict
local Views = require(script.Parent.NpcViews)
local clip=require(script.Parent.PoseClipBank)(require(script.Parent.ZabuzaClips))
local swings={"A","B","C","D"}
local peaks={.40,.47,.51,.50}
local function sword(m:Model,draw:boolean,trail:boolean)
 local rig=Views.get(m)
 local folder=rig:FindFirstChild("HeroAppearance")
 local grip=folder and folder:FindFirstChild("Kubikiribocho")
 local weld=grip and grip:FindFirstChild("FormVisualWeld")
 local body=rig:FindFirstChild(if draw then "RightHand" else "UpperTorso")
 if not grip or not weld or not weld:IsA("Weld") or not body or not body:IsA("BasePart") then return end
 if weld.Part0~=body then
  weld.C0=if draw then CFrame.identity else grip:GetAttribute("Rest") :: CFrame
  weld.Part0=body
 end
 local arc=grip:FindFirstChild("Arc")
 if arc and arc:IsA("Trail") then arc.Enabled=trail and body.LocalTransparencyModifier<1 and not m:GetAttribute("KakashiConcealed") end
end
local function sample(m:Model,now:number,key:string,t:number,serial:number?,contact:number?): {[string]:CFrame}?
 local cast=m:GetAttribute("ZabuzaCast")
 local elapsed=math.max(0,now-((m:GetAttribute("ZabuzaCastAt") or now) :: number))
 local attack=not cast and (key:match("^Punch%d$")~=nil or key=="HeavyPunch")
 local hit=math.clamp(contact or .53,.08,.91)
 sword(m,attack and t>.06 and t<.9,attack and math.abs(t-hit)<.19)
 if key=="Stun" then return nil end
 if cast=="ZabuzaPrison" then
  local p=clip("Slam",math.min(.54,elapsed*2.8))
  p.LeftShoulder=CFrame.Angles(1.55,0,-.12)
  p.LeftElbow=CFrame.Angles(.1,0,0)
  p.Waist=CFrame.Angles(-.19,.2,0)
  return p
 elseif cast=="ZabuzaDragon" or cast=="ZabuzaWave" then
  local u=elapsed/(if cast=="ZabuzaDragon" then 2 else .9)
  local dragon=cast=="ZabuzaDragon"
  local p=clip("Channel",math.min(1,u/.72))
  local beat=math.sin(elapsed*(if dragon then 29 else 19))
  p.LeftWrist*=CFrame.Angles(.28*beat,.19,-.16)
  p.RightWrist*=CFrame.Angles(-.28*beat,-.19,.16)
  p.Waist*=CFrame.Angles(-.09,if dragon then .17 else -.32,0)
  -- Overlap the last seal and the release so the wrists never snap to a second clip.
  if u>.57 then
   local x=math.clamp((u-.57)/.28,0,1)
   local aim=clip("Spell",.18+.64*math.clamp((u-.57)/.43,0,1))
   if not dragon then
    aim.LeftShoulder*=CFrame.Angles(.24,0,-.54)
    aim.RightShoulder*=CFrame.Angles(.24,0,.54)
    aim.Waist*=CFrame.Angles(-.26,.25,0)
   end
   for joint,frame in aim do p[joint]=p[joint]:Lerp(frame,x*x*(3-2*x)) end
  end
  return p
 elseif cast=="ZabuzaClones" then return clip("Clones",elapsed/.55)
 elseif cast=="ZabuzaMist" then return clip("Mist",elapsed/.56)
 elseif cast=="ZabuzaVanish" then
  local p=clip("Mist",math.min(1,elapsed/.25),true)
  p.Waist*=CFrame.Angles(-.3*math.sin(math.clamp(elapsed/.25,0,1)*math.pi),0,0)
  return p
 elseif cast=="ZabuzaDemon" then return clip("Slam",elapsed/.58)
 elseif attack then
  local i=1+((serial or 1)-1)%4
  local k=peaks[i]
  local phase=if t<hit then k*t/hit else k+(1-k)*(t-hit)/(1-hit)
  local p=clip(swings[i],phase)
  -- Bring the edge through the server contact point on the two wide sweeps.
  if i==2 or i==3 then
   local weight=math.clamp(1.44-math.abs(phase-k)*4.5,0,1)
   local reach=clip("A",.4)
   for _,joint in {"Waist","RightShoulder","RightElbow","RightWrist"} do
    p[joint]=p[joint]:Lerp(reach[joint],weight)
   end
  end
  return p
 end
 return nil
end
return {sample=sample}
