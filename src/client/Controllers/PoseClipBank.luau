--!strict
-- Decode a packed R15 clip bank once. Interpolate each joint on the render client.
local Encoding=game:GetService("EncodingService")
type Pose={[string]:CFrame}
return function(data:any)
local joints={"Root","Waist","Neck","LeftShoulder","LeftElbow","LeftWrist","RightShoulder","RightElbow","RightWrist","LeftHip","LeftKnee","LeftAnkle","RightHip","RightKnee","RightAnkle"}
local tracks:{[string]:{Pose}}={}
local packed:buffer?=nil
local remaining=0
for name in data :: any do if name~="data" then remaining+=1 end end
local function decode(name:string)
 local bytes=packed or Encoding:DecompressBuffer(Encoding:Base64Decode(buffer.fromstring(data.data)),Enum.CompressionAlgorithm.Zstd)
 packed=bytes
 local function vector(i:number)
  return Vector3.new(buffer.readi16(bytes,i),buffer.readi16(bytes,i+2),buffer.readi16(bytes,i+4)).Unit
 end
 local meta=data[name]
 local frames={}
 local index=meta[1]
 for frame=0,meta[2] do
  local p:Pose={}
  for _,joint in joints do
   local x,y=vector(index),vector(index+6)
   p[joint]=CFrame.fromMatrix(Vector3.zero,x,y)
   index+=12
  end
  -- Some retargeted actions include an offline foot-plant correction.
  if meta[3] then p.Root=CFrame.new(0,meta[3][frame+1]/1000,0)*p.Root end
  table.insert(frames,p)
 end
 tracks[name]=frames
 remaining-=1
 if remaining==0 then packed=nil end
end
local function clip(name:string,progress:number,upper:boolean?):Pose
 if not tracks[name] then decode(name) end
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
return clip
end
