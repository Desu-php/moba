-- Run in the Studio command bar in Edit mode. No player or live round required.
-- Validate decoded joint bases, then play each cast with and without locomotion.
-- Each result row contains FPS, frames, peak degrees/frame, peak joint, and capped joint steps.
local c=game.StarterPlayer.StarterPlayerScripts.Client.Controllers
-- Edit mode caches require() across source updates. Load the current takes.
local function fresh(module)
 local copy=module:Clone()
 copy.Name=module.Name.."FrameCheck"
 copy.Parent=module.Parent
 local ok,value=pcall(require,copy)
 copy:Destroy()
 assert(ok,value)
 return value
end
local D=fresh(game.ReplicatedStorage.Shared.Abilities.ItachiDefinitions)
local m=Instance.new("Model")
local Motion=fresh(c.ItachiMotion)
local data=require(c.ItachiClips)
local clip=require(c.PoseClipBank)(data)
local count,clips=0,0
for name,meta in data do
 if name=="data" then continue end
 clips+=1
 for i=0,meta[2] do
  local p=clip(name,i/meta[2])
  for _,f in p do assert(f.RightVector.Magnitude>.99 and f.UpVector.Magnitude>.99 and math.abs(f.RightVector:Dot(f.UpVector))<.001,name) end
  count+=1
 end
end
local Poses=require(game.ReplicatedStorage.Shared.Combat.HeroPoses)
local joints=clip("A",0)
local ground={FloorMaterial=Enum.Material.Grass}
local air={FloorMaterial=Enum.Material.Air}
-- Only the airborne fan replaces the legs. An obstructed jump keeps its stride.
m:SetAttribute("ItachiCast","ItachiJump");m:SetAttribute("ItachiCastAt",10);m:SetAttribute("ItachiDuration",D.castDuration("ItachiJump"))
for _,floor in {ground,air} do
 local fan,_,tucked=Motion.sample(m,10.23,"Run",0,nil,nil,floor,0)
 assert(tucked==(floor==air) and (fan.RightHip~=nil)==tucked,"fan knee tuck")
end
local function target(at,mode)
 local pose=Poses.sample(mode,at,0)
 local p,w=Motion.sample(m,at,mode,0,nil,nil,ground,0)
 local result={}
 for key in joints do
  local v=pose[key]
  local base=if v then CFrame.Angles(v[1],v[2],v[3]) else CFrame.identity
  result[key]=if p and p[key] then base:Lerp(p[key],w) else base
 end
 return result
end
local runs={}
for _,fps in {30,60,120} do
 local peak,at,frames,cap=0,"",0,0
 local dt=1/fps
 for _,id in D.Ids do
  local duration=D.castDuration(id)
  m:SetAttribute("ItachiCast",id);m:SetAttribute("ItachiCastAt",10);m:SetAttribute("ItachiDuration",duration)
  for _,mode in {"Idle","Run"} do
   local last=target(10-dt,mode)
   for i=0,math.ceil((duration+.4)*fps) do
    local p=target(10+i*dt,mode)
    for k,v in p do
     local goal=Motion.blend(last[k],v,1-math.exp(-26*dt),dt)
     local _,a=last[k]:ToObjectSpace(goal):ToAxisAngle()
     a=math.deg(a)
     assert(a<=660*dt+.01,id.." "..k.." "..a)
     if a>peak then peak=a;at=id.."/"..k end
     if a>=660*dt-.01 then cap+=1 end
     last[k]=goal
    end
    frames+=1
   end
  end
 end
 table.insert(runs,{fps,frames,peak,at,cap})
end
m:Destroy()
return game.HttpService:JSONEncode({runs=runs,clips=clips,count=count})
