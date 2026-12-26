--!strict
local Views=require(script.Parent.NpcViews)
local Wind=require(script.Parent.Fx.Wind)
-- Cosmetic copies have no scripts, tags, collision or targetability.
type Effect={model:Model,orb:Part,halo:Part,second:Part?,blades:{{BasePart}},helper:Model?,caster:Model?,position:Vector3,direction:Vector3,phase:string,ability:string,at:number,last:number,radius:number,fade:number?}
local active:{[string]:Effect}={}
local rootFolder:Folder?=nil
local V={}
local function folder():Folder
 if rootFolder and rootFolder.Parent then return rootFolder end
 local f=Instance.new("Folder");f.Name="NarutoComboEffects";f.Parent=workspace;rootFolder=f;return f
end
local function part(parent:Instance,name:string,size:Vector3,color:Color3,shape:Enum.PartType?):Part
 local p=Instance.new("Part");p.Name=name;p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false
 p.Size=size;p.Color=color;p.Material=Enum.Material.Neon;p.Shape=shape or Enum.PartType.Block;p.Parent=parent;return p
end
local function remove(key:string)
 local e=active[key];if e then e.model:Destroy();if e.helper then Views.giveBack(e.helper) end;active[key]=nil end
end
local function silhouette(caster:Model,position:Vector3,direction:Vector3):Model?
 local copy=Views.helper(caster,"ShurikenHelperClone",folder())
 if not copy then return nil end
 for _,d in copy:GetDescendants() do
  if d:IsA("BasePart") then d.LocalTransparencyModifier=.25 end
 end
 copy:PivotTo(CFrame.lookAt(position,position+direction));return copy
end
function V.Handle(m:any)
 if m.kind=="NarutoComboStart" then
  remove(m.key);local model=Instance.new("Model");model.Name=m.ability;model.Parent=folder()
  local blue=Color3.fromRGB(107,217,255)
  local orb=part(model,"Core",Vector3.one,blue,Enum.PartType.Ball)
  local halo=part(model,"Chakra",Vector3.one*1.3,blue,Enum.PartType.Ball);halo.Material=Enum.Material.ForceField;halo.Transparency=.3
  local blades:{{BasePart}}={}
  for _=1,4 do
   local arc:{BasePart}={}
   for _=1,5 do table.insert(arc,part(model,"WindBlade",Vector3.one,Color3.fromRGB(196,247,255),Enum.PartType.Cylinder)) end
   table.insert(blades,arc)
  end
  local second:Part?=nil
  if m.ability=="KuramaCloneCombo" then second=part(model,"Bijudama",Vector3.one*(if m.empowered then 5 else 3),Color3.fromRGB(31,5,40),Enum.PartType.Ball);second.Material=Enum.Material.SmoothPlastic end
  local helper:Model?=nil
  local caster:Model?=nil
  if typeof(m.caster)=="Instance" then local item=m.caster :: Instance;if item:IsA("Model") then caster=item end end
  if m.ability=="CloneShuriken" and caster then helper=silhouette(caster,m.position,m.direction) end
  local effect:Effect={model=model,orb=orb,halo=halo,second=second,blades=blades,helper=helper,caster=caster,position=m.position,direction=m.direction,phase=m.phase,ability=m.ability,at=m.at,last=workspace:GetServerTimeNow(),radius=1,fade=nil}
  active[m.key]=effect
 elseif m.kind=="NarutoComboMove" or m.kind=="NarutoComboLaunch" or m.kind=="NarutoComboBlast" then
  local e=active[m.key];if not e then return end
  e.position=m.position;e.direction=m.direction;e.phase=m.phase;e.last=workspace:GetServerTimeNow()
  if e.phase=="Blast" then e.radius=math.max(1,m.radius or 1) end
  if e.helper and e.phase~="Preparing" and workspace:GetServerTimeNow()>e.at+2.3 then Views.giveBack(e.helper);e.helper=nil end
 elseif m.kind=="NarutoComboEnd" then
  local e=active[m.key];if e then if e.phase=="Blast" then e.fade=e.fade or workspace:GetServerTimeNow() else remove(m.key) end end
 end
end
function V.Update(now:number)
 for key,e in active do
  if now-e.last>16 or not e.model.Parent then remove(key);continue end
  local fade=if e.fade then math.clamp((now-e.fade)/.6,0,1) else 0
  if fade>=1 then remove(key);continue end
  local size=if e.ability=="KuramaCloneCombo" then 3 else 2
  local pos=e.position+Vector3.new(0,2,0)
  if e.phase=="Blast" then
   size=e.radius*2
   e.orb.Transparency=.84+.16*fade;e.halo.Transparency=.65+.35*fade
  else e.orb.Transparency=fade;e.halo.Transparency=.25+.75*fade end
  local side=e.direction:Cross(Vector3.yAxis)
  e.orb.CFrame=CFrame.new(pos+(if e.second and e.phase~="Blast" then side*6 else Vector3.zero));e.orb.Size=Vector3.one*math.max(.1,size)
  e.halo.CFrame=e.orb.CFrame;e.halo.Size=e.orb.Size*1.1
  for i,arc in e.blades do
   Wind.crescent(arc,e.orb.CFrame*CFrame.Angles(.1,0,0),math.max(.6,size*(1.05+.35*(i%2))),now*22+i*math.pi/2,1.35,math.max(.12,size*.16))
   for _,segment in arc do segment.Transparency=if e.phase=="Blast" then .8+.2*fade else .25+.75*fade end
  end
  if e.second then e.second.CFrame=CFrame.new(pos-side*6);e.second.Transparency=if e.phase=="Blast" then 1 else fade end
 end
end
function V.Reset()
 for key in active do remove(key) end
 if rootFolder then rootFolder:Destroy();rootFolder=nil end
end
V.Event=V.Handle;V.Clear=V.Reset
return V
