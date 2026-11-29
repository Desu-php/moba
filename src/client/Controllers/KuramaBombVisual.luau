--!strict
local R=require(game:GetService("ReplicatedStorage").Shared.Abilities.KuramaBombRules)
type Effect={orb:Part,halo:Part,at:number,release:number,position:Vector3,direction:Vector3,caster:Model?,burst:boolean}
local active:{[string]:Effect}={}
local V={}
local function remove(key:string)
 local e=active[key];if e then e.orb:Destroy();e.halo:Destroy();active[key]=nil end
end
local function ball(folder:Folder,name:string,color:Color3,material:Enum.Material):Part
 local p=Instance.new("Part");p.Name=name;p.Shape=Enum.PartType.Ball;p.Anchored=true;p.CanCollide=false;p.CanQuery=false;p.CanTouch=false;p.CastShadow=false;p.Color=color;p.Material=material;p.Parent=folder;return p
end
function V.Event(m:any,folder:Folder)
 if m.kind=="KuramaBombStart" then
  remove(m.key)
  local orb=ball(folder,"Bijudama",Color3.fromRGB(17,5,30),Enum.Material.SmoothPlastic)
  local halo=ball(folder,"BijudamaChakra",Color3.fromRGB(163,57,255),Enum.Material.ForceField)
  local light=Instance.new("PointLight");light.Color=halo.Color;light.Range=22;light.Brightness=3;light.Parent=orb
  active[m.key]={orb=orb,halo=halo,at=m.startedAt,release=m.releaseAt,position=m.position,direction=m.direction,caster=m.caster,burst=false}
 elseif m.kind=="KuramaBombExplode" then
  local e=active[m.key];if not e then return end
  e.burst=true;e.at=workspace:GetServerTimeNow();e.position=m.position;e.caster=nil
  e.orb.Color=Color3.fromRGB(255,198,106);e.orb.Material=Enum.Material.Neon
 elseif m.kind=="KuramaBombEnd" then
  local e=active[m.key];if e and not e.burst then remove(m.key) end
 end
end
function V.Update(now:number)
 for key,e in active do
  if e.burst then
   local t=(now-e.at)/.65;if t>=1 then remove(key);continue end
   e.orb.Position=e.position;e.halo.Position=e.position
   e.orb.Size=Vector3.one*math.max(.1,125*t);e.halo.Size=e.orb.Size*1.05
   e.orb.Transparency=.6+.4*t;e.halo.Transparency=.3+.7*t
  else
   local caster=e.caster;local hp=if caster then caster:FindFirstChildOfClass("Humanoid") else nil
   if not caster or not caster.Parent or not hp or hp.Health<=0 or caster:GetAttribute("KuramaActive")~=true or now>e.release+3 then remove(key);continue end
   local t=math.clamp((now-e.at)/R.Charge,0,1)
   local distance=math.max(0,now-e.release)*125
   -- Keep the seven-stud sphere in front of the large avatar's muzzle.
   local position=e.position+Vector3.new(0,4,0)+e.direction*(distance+3.5)
   e.orb.Position=position;e.halo.Position=position
   e.orb.Size=Vector3.one*(.3+6.7*t);e.halo.Size=e.orb.Size*(1.12+.035*math.sin(now*28))
   e.orb.Transparency=if now-e.at<.5 then 1 else 0;e.halo.Transparency=if now-e.at<.5 then 1 else .15
  end
 end
end
function V.Clear() for key in active do remove(key) end end
return V
