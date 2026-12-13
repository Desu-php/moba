--!strict
-- Neji-E12. Compressed keyframes are decoded once per client, then shared by all rigs.
local Encoding=game:GetService("EncodingService")
local data=require(script.Parent.NejiClips)
local D=require(game.ReplicatedStorage.Shared.Abilities.NejiDefinitions)
local joints={"Root","Waist","Neck","LeftShoulder","LeftElbow","LeftWrist","RightShoulder","RightElbow","RightWrist","LeftHip","LeftKnee","LeftAnkle","RightHip","RightKnee","RightAnkle"}
type Pose={[string]:CFrame}
local tracks:{[string]:{Pose}}={}
local function decode()
 local bytes=Encoding:DecompressBuffer(Encoding:Base64Decode(buffer.fromstring(data.data)),Enum.CompressionAlgorithm.Zstd)
 local function vector(i:number)
  return Vector3.new(buffer.readi16(bytes,i),buffer.readi16(bytes,i+2),buffer.readi16(bytes,i+4)).Unit
 end
 for name,meta in data :: any do
  if name=="data" then continue end
  local frames={}
  local index=meta[1]
  for _=0,meta[2] do
   local p:Pose={}
   for _,joint in joints do
    local x,y=vector(index),vector(index+6)
    p[joint]=CFrame.fromMatrix(Vector3.zero,x,y)
    index+=12
   end
   table.insert(frames,p)
  end
  tracks[name]=frames
 end
end
local function clip(name:string,progress:number,upper:boolean?):Pose
 if not tracks[name] then decode() end
 local frames=tracks[name]
 local t=math.clamp(progress,0,1)*(#frames-1)
 local i=math.min(math.floor(t)+1,#frames-1)
 local p:Pose={}
 for index,j in joints do
  if upper and (index==1 or index>9) then continue end
  p[j]=frames[i][j]:Lerp(frames[i+1][j],t-i+1)
 end
 return p
end
local attacks={"A","B","C"}
local function strike(index:number,t:number,hit:number,moving:boolean?):Pose
 local peak=if index==2 then .47 else .6
 local phase=if t<hit then peak*t/hit else peak+(1-peak)*(t-hit)/(1-hit)
 return clip(attacks[index],phase,moving)
end
local function sample(m:Model,now:number,key:string,t:number,serial:number?,contact:number?):Pose?
 local cast=m:GetAttribute("NejiCast")
 local elapsed=math.max(0,now-((m:GetAttribute("NejiCastAt") or now) :: number))
 if cast=="NejiSpin" then
  -- Spin is a partial turn, not a seamless loop. Cycle the limbs without
  -- rewinding the body, and keep the pivot travelling in the clip's direction.
  local phase=D.spinTurns(elapsed)*math.pi*2
  local p=clip("Spin",.5-.5*math.cos(phase))
  p.Root=CFrame.new(0,-.12-.045*math.cos(phase*2),0)*CFrame.Angles(0,phase,0)
  if elapsed<.14 then
   local start=clip("Ready",0)
   local u=elapsed/.14
   for joint,frame in p do p[joint]=start[joint]:Lerp(frame,u*u*(3-2*u)) end
  end
  return p
 elseif cast=="Neji64" then
  if elapsed<.1 then return clip("Stance",elapsed*5) end
  local cycle=math.min(15.999,(elapsed-.1)/.125)
  return strike(1+math.floor(cycle)%2,cycle%1,.76)
 elseif cast=="Neji128" then
  if elapsed<.2 then return clip("Stance",elapsed*3) end
  local cycle=(elapsed-.2)/.3
  return strike(1+math.floor(cycle)%3,cycle%1,.48)
 elseif cast=="NejiPalm" or cast=="NejiTwin" then
  return clip(tostring(cast),elapsed*(if cast=="NejiPalm" then .84 else 1.97))
 elseif cast=="NejiBurst" then return clip("Stance",elapsed/.7)
 elseif contact and serial then
  local root=m:FindFirstChild("HumanoidRootPart")
  return strike(1+(serial-1)%3,t,contact,root~=nil and root:IsA("BasePart") and root.AssemblyLinearVelocity.Magnitude>2)
 end
 local eyeAt=m:GetAttribute("NejiEyeAt")
 if typeof(eyeAt)=="number" and now-eyeAt<.48 then return clip("Seal",(now-eyeAt)/.48,key=="Run") end
 if key=="Run" then return clip("Walk",now%.64/.64) end
 if key=="Idle" then
  local p=clip("Ready",now%1.667/1.667)
  p.Neck*=CFrame.Angles(.12,0,0)
  p.Waist*=CFrame.Angles(.025*math.sin(now*3),0,0)
  return p
 end
 return nil
end
return {sample=sample}
