--!strict
local clip=require(script.Parent.PoseClipBank)(require(script.Parent.ZabuzaClips))
local swings={"A","B","C","D"}
local peaks={.40,.47,.51,.50}
local function sword(m:Model,draw:boolean,trail:boolean)
 local folder=m:FindFirstChild("HeroAppearance")
 local grip=folder and folder:FindFirstChild("Kubikiribocho")
 local weld=grip and grip:FindFirstChild("FormVisualWeld")
 local body=m:FindFirstChild(if draw then "RightHand" else "UpperTorso")
 if not grip or not weld or not weld:IsA("Weld") or not body or not body:IsA("BasePart") then return end
 if weld.Part0~=body then
  weld.C0=if draw then CFrame.identity else grip:GetAttribute("Rest") :: CFrame
  weld.Part0=body
 end
 local arc=grip:FindFirstChild("Arc")
 if arc and arc:IsA("Trail") then arc.Enabled=trail and not m:GetAttribute("KakashiConcealed") end
end
local function sample(m:Model,now:number,key:string,t:number,serial:number?,contact:number?)
 local cast=m:GetAttribute("ZabuzaCast")
 local elapsed=math.max(0,now-((m:GetAttribute("ZabuzaCastAt") or now) :: number))
 local attack=not cast and (key:match("^Punch%d$")~=nil or key=="HeavyPunch")
 local hit=math.clamp(contact or .53,.08,.91)
 sword(m,attack and t>.06 and t<.9,attack and math.abs(t-hit)<.19)
 if cast=="ZabuzaPrison" then
  local p=clip("Slam",math.min(.54,elapsed*2.8))
  p.LeftShoulder=CFrame.Angles(1.55,0,-.12)
  p.LeftElbow=CFrame.Angles(.1,0,0)
  p.Waist=CFrame.Angles(-.19,.2,0)
  return p
 elseif cast=="ZabuzaDragon" or cast=="ZabuzaWave" then
  local u=elapsed/(if cast=="ZabuzaDragon" then 2 else .9)
  if u<.7 then
   local p=clip("Channel",u/.7)
   local beat=math.sin(elapsed*24)
   p.LeftWrist*=CFrame.Angles(.28*beat,.19,-.16)
   p.RightWrist*=CFrame.Angles(-.28*beat,-.19,.16)
   return p
  end
  return clip("Spell",.25+1.7*(u-.7))
 elseif cast=="ZabuzaClones" then return clip("Clones",elapsed/.55)
 elseif cast=="ZabuzaMist" then return clip("Mist",elapsed/.56)
 elseif cast=="ZabuzaVanish" then return clip("Run",elapsed/.25)
 elseif cast=="ZabuzaDemon" then return clip("Slam",elapsed/.58)
 elseif attack then
  local i=1+((serial or 1)-1)%4
  local k=peaks[i]
  local phase=if t<hit then k*t/hit else k+(1-k)*(t-hit)/(1-hit)
  local p=clip(swings[i],phase,m:GetAttribute("SummonMoving")==true)
  -- Bring the edge through the server contact point on the two wide sweeps.
  if i==2 or i==3 then
   local weight=math.clamp(1.44-math.abs(phase-k)*4.5,0,1)
   local reach=clip("A",.4)
   for _,joint in {"Waist","RightShoulder","RightElbow","RightWrist"} do
    p[joint]=p[joint]:Lerp(reach[joint],weight)
   end
  end
  return p
 elseif key=="Run" then return clip("Run",now%.633/.633)
 elseif key=="Idle" then return clip("Idle",now%1.2/1.2) end
 return nil
end
return {sample=sample}
