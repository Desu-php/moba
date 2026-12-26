--!strict
local Shared=game:GetService("ReplicatedStorage").Shared
local R=require(Shared.Abilities.KuramaBombRules)
local Units=require(Shared.Abilities.WorldUnits)
local Factory=require(Shared.CreatorVisualFactory)
local Forms=require(Shared.Config.NarutoFormVisualData)
local Avatar=require(Shared.KuramaAvatar)
type Effect={fromHead:boolean,head:Model?,orb:Part,halo:Part,at:number,release:number,position:Vector3,direction:Vector3,caster:Model?,burst:boolean}
local active:{[string]:Effect}={}
local Wind=require(script.Parent.Fx.Wind)
local V={}
local function remove(key:string)
 local e=active[key];if e then if e.head then e.head:Destroy() end;e.orb:Destroy();e.halo:Destroy();active[key]=nil end
end
local function ball(folder:Instance,name:string,color:Color3,material:Enum.Material):Part
 local p=Instance.new("Part");p.Name=name;p.Shape=Enum.PartType.Ball;p.Anchored=true;p.CanCollide=false;p.CanQuery=false;p.CanTouch=false;p.CastShadow=false;p.Color=color;p.Material=material;p.Parent=folder;return p
end
local function createHead(folder:Folder,position:Vector3,direction:Vector3):Model
 local model=Instance.new("Model");model.Name="KcmKuramaHead"
 local origin=CFrame.lookAt(position,position+direction)
 for _,spec in Forms.Kurama do
  if spec.name~="Kurama_Model_hea" and spec.name~="Kurama_Model_eyes" then continue end
  local piece,mesh=Factory.Part(spec)
  Avatar.Style(piece,mesh)
  local offset=Avatar.Offset(Factory.Frame(spec.cf))
  piece.Anchored=true
  piece.CFrame=offset
  if spec.name=="Kurama_Model_hea" then
   piece.Color=Color3.fromRGB(255,151,32)
   piece.Material=Enum.Material.SmoothPlastic
   piece.Transparency=.38
   model.PrimaryPart=piece
  end
  piece.Parent=model
 end
 -- Close the neck opening of the detached mesh without hiding the charge from behind.
 local glow=ball(model,"ChakraVeil",Color3.fromRGB(255,157,40),Enum.Material.SmoothPlastic)
 glow.Size=Vector3.new(6.4,6.2,4.5);glow.Transparency=.62
 glow.CFrame=model:GetPivot()*CFrame.new(0,-.1,1.2)
 model:ScaleTo(.75)
 model:PivotTo(origin*CFrame.new(0,6.9,8.7)*model:GetPivot().Rotation)
 model.Parent=folder
 return model
end
function V.Event(m:any,folder:Folder)
 if m.kind=="KuramaBombStart" then
  remove(m.key)
  local orb=ball(folder,"Bijudama",Color3.fromRGB(17,5,30),Enum.Material.SmoothPlastic)
  local halo=ball(folder,"BijudamaChakra",Color3.fromRGB(163,57,255),Enum.Material.ForceField)
  local light=Instance.new("PointLight");light.Color=halo.Color;light.Range=if m.head then 13 else 22;light.Brightness=if m.head then 1.6 else 3;light.Parent=orb
  active[m.key]={fromHead=m.head==true,head=if m.head then createHead(folder,m.position,m.direction) else nil,orb=orb,halo=halo,at=m.startedAt,release=m.releaseAt,position=m.position,direction=m.direction,caster=m.caster,burst=false}
 elseif m.kind=="KuramaBombExplode" then
  local e=active[m.key];if not e then return end
  if e.head then e.head:Destroy();e.head=nil end
  e.burst=true;e.at=workspace:GetServerTimeNow();e.position=m.position;e.caster=nil
  e.orb.Color=Color3.fromRGB(255,198,106);e.orb.Material=Enum.Material.Neon
  local blast=Instance.new("Folder");blast.Name="BijudamaBlast";blast.Parent=folder
  game:GetService("Debris"):AddItem(blast,1.2)
  local centre=m.position :: Vector3
  Wind.burst(blast,function() return centre end,function() return 32 end,e.at,.65,true)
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
   if not caster or not caster.Parent or not hp or hp.Health<=0 or (not e.fromHead and caster:GetAttribute("KuramaActive")~=true) or now>e.release+3 then remove(key);continue end
   local t=math.clamp((now-e.at)/R.Charge,0,1)
   local distance=math.max(0,now-e.release)*Units.toStuds(R.Step)/R.Tick
   if e.head and now>=e.release then e.head:Destroy();e.head=nil end
   -- The growing orb stays against the muzzle and reaches its launch origin at release.
   local position=e.position+Vector3.new(0,4,0)+e.direction*(distance+(if e.fromHead then -3.2*(1-t) else 3.5))
   e.orb.Position=position;e.halo.Position=position
   e.orb.Size=Vector3.one*(.3+6.7*t);e.halo.Size=e.orb.Size*(1.12+.035*math.sin(now*28))
   local hidden=not e.fromHead and now-e.at<.5
   e.orb.Transparency=if hidden then 1 else 0;e.halo.Transparency=if hidden then 1 else .15
  end
 end
end
function V.Clear() for key in active do remove(key) end end
return V
