--!strict
-- Retarget the actual Creator Store R6 keyframe clips to the R15 joints.
local Data=require("../Config/SasukeVisualData")
local Factory=require("../CreatorVisualFactory")
local Attacks=require("./SasukeAttackPoses")
local Combat=require("../Config/CombatConfig")
local Casts=require("./SasukeCastPoses")
local P={}
local mapping:{[string]:string}={Torso="Waist",Head="Neck",["Right Arm"]="RightShoulder",["Left Arm"]="LeftShoulder",["Right Leg"]="RightHip",["Left Leg"]="LeftHip"}
type Pose = {[string]:{number}}
local function sample(model:Model,key:string,now:number,progress:number,base:Pose,held:boolean,ready:number,attackSerial:number?,contact:number?):Pose
 if string.sub(key,1,11)=="SasukeCast:" then return Casts.sample(string.sub(key,12),progress,base) end
 if key=="ChidoriImpact" then return Attacks.sample("Impact",progress,1,.35) end
 if string.find(key,"Punch") then
  local profile=Combat.Profiles[tostring(model:GetAttribute("CombatProfileId"))] or Combat.Profiles.Sasuke
  local serial=attackSerial or (model:GetAttribute("CombatAttackSerial") or 1) :: number
  return Attacks.sample(if held then "Chidori" else "Attack",progress,1+(math.max(1,serial)-1)%4,contact or profile.HitDelay/profile.AttackDuration)
 end
 local clip:any=nil;local time=0
 if held and now<ready then clip=Data.animations[1];time=math.clamp(1-(ready-now)/.8,0,1)*2
 elseif held then clip=Data.animations[2];time=if key=="Run" then now%.6 else .3
 end
 if not clip then return base end
 local first,last=clip.frames[1],clip.frames[#clip.frames]
 for i=1,#clip.frames-1 do if time>=clip.frames[i].time and time<=clip.frames[i+1].time then first=clip.frames[i];last=clip.frames[i+1];break end end
 local alpha=if last.time>first.time then math.clamp((time-first.time)/(last.time-first.time),0,1) else 0
 for part,joint in mapping do
  local a,b=first.poses[part],last.poses[part]
  if a and b and not (held and key=="Idle" and (joint=="LeftHip" or joint=="RightHip")) then
   local basis=if string.find(part,"Left") then CFrame.Angles(0,-math.pi/2,0) elseif string.find(part,"Right") then CFrame.Angles(0,math.pi/2,0) else CFrame.new(0,0,0,-1,0,0,0,0,1,0,1,0)
   local rotation=Factory.Frame(a):Lerp(Factory.Frame(b),alpha).Rotation
   local x,y,z=(basis*rotation*basis:Inverse()):ToEulerAnglesXYZ();base[joint]={x,y,z}
  end
 end
 if held and key=="Idle" then
  -- R15 has separate elbows; keep the source shoulder motion, then present the charge beside the hip.
  base.LeftShoulder={.45,-.15,-.3};base.LeftElbow={.55,0,0}
 end
 return base
end
function P.sample(model:Model,key:string,now:number,progress:number,base:Pose,serial:number?,contact:number?):Pose
 return sample(model,key,now,progress,base,model:GetAttribute("ChidoriHeld")==true,(model:GetAttribute("ChidoriReadyAt") or 0) :: number,serial,contact)
end

local function mirror(pose:Pose):Pose
 local result:Pose={}
 for joint,v in pose do
  local opposite=joint
  if joint:sub(1,4)=="Left" then opposite="Right"..joint:sub(5)
  elseif joint:sub(1,5)=="Right" then opposite="Left"..joint:sub(6) end
  result[opposite]={v[1],-v[2],-v[3],v[4]}
 end
 return result
end

function P.kakashi(model:Model,key:string,now:number,progress:number,base:Pose,contact:number?):Pose
 if key~="Idle" and key~="Run" and key~="ChidoriImpact" and not string.find(key,"Punch") then return base end
 local ready=(model:GetAttribute("RaikiriReadyAt") or 0) :: number
 local held=ready>now or ((model:GetAttribute("RaikiriUntil") or 0) :: number)>now
 if not held and key~="ChidoriImpact" then return base end
 return mirror(sample(model,key,now,progress,mirror(base),held,ready,nil,contact))
end
return P
