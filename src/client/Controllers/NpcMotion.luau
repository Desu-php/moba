--!strict
local RS=game:GetService("ReplicatedStorage")
local Packet=require(RS.Shared.Combat.NpcPacket)
type Sample={seq:number, at:number, from:Vector3, value:Vector3, flags:number}
local samples: {[number]:Sample}={}
local Motion={gap=0,age=0,received=0,stale=0,bytes=0}
local function apply(b: buffer)
 local n=Packet.count(b)
 if n==0 then return end
 local seq=buffer.readu32(b,0)
 local now=os.clock()
 local ms=workspace:GetServerTimeNow()*1000
 if Motion.received>0 then Motion.gap=(now-Motion.received)*1000 end
 Motion.age=math.max(0,(ms-buffer.readu32(b,4)+2147483648)%4294967296-2147483648)
 Motion.received=now
 Motion.bytes=buffer.len(b)
 for i=0,n-1 do
  local key,x,y,z,flags=Packet.read(b,i)
  local s=samples[key]
  if not s or not Packet.newer(seq,s.seq) then Motion.stale+=1 continue end
  local point=Vector3.new(x,y,z)
  s.from=if s.flags~=flags or now-s.at>.3 or (point-s.value).Magnitude>6 then point else s.value
  s.seq,s.at,s.value,s.flags=seq,now,point,flags
 end
end
task.spawn(function()
 local state=RS:WaitForChild("SurvivalState")
 local life=state:WaitForChild("NpcLife") :: RemoteEvent
 local motion=state:WaitForChild("NpcMotion") :: UnreliableRemoteEvent
 life.OnClientEvent:Connect(function(seq:number, enter:{number}, leave:{number})
  for _,key in leave do samples[key]=nil end
  for i=1,#enter,2 do
   local key=enter[i]
   samples[key]={seq=(seq-1)%4294967296,at=os.clock(),from=Vector3.zero,value=Vector3.zero,flags=if enter[i+1]==1 then 1 else 0}
  end
 end)
 motion.OnClientEvent:Connect(apply)
 life:FireServer()
end)
function Motion.sample(model: Model): (Vector3,number)
 local key=model:GetAttribute("NpcToken")
 local s=if typeof(key)=="number" then samples[key] else nil
 if not s or os.clock()-s.at>1.5 then return Vector3.zero,0 end
 return s.from:Lerp(s.value,math.min(1,(os.clock()-s.at)*12)),s.flags
end
return Motion
