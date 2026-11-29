--!strict
-- Cosmetic copies have no Humanoids, scripts, tags, collision or targetability.
type Effect={model:Model,orb:Part,halo:Part,second:Part?,blades:{Part},helper:Model?,caster:Model?,position:Vector3,direction:Vector3,phase:string,ability:string,at:number,last:number,radius:number,fade:number?}
type Head={model:Model,caster:Model,at:number,untilAt:number}
local active:{[string]:Effect}={};local heads:{[string]:Head}={}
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
 local e=active[key];if e then e.model:Destroy();if e.helper then e.helper:Destroy() end;active[key]=nil end
end
local function silhouette(caster:Model,position:Vector3,direction:Vector3):Model?
 local old=caster.Archivable;caster.Archivable=true;local copy=caster:Clone();caster.Archivable=old
 if not copy then return nil end
 copy.Name="ShurikenHelperClone"
 for _,tag in game:GetService("CollectionService"):GetTags(copy) do game:GetService("CollectionService"):RemoveTag(copy,tag) end
 for key in copy:GetAttributes() do copy:SetAttribute(key,nil) end
 for _,d in copy:GetDescendants() do
  if d:IsA("LuaSourceContainer") or d:IsA("Humanoid") or d:IsA("Tool") or d:IsA("Highlight") or d:IsA("ForceField") then d:Destroy()
  elseif d:IsA("BasePart") then d.Anchored=true;d.CanCollide=false;d.CanTouch=false;d.CanQuery=false;d.Transparency=math.max(.25,d.Transparency) end
 end
 copy:PivotTo(CFrame.lookAt(position,position+direction));copy.Parent=folder();return copy
end
function V.Handle(m:any)
 if m.kind=="KuramaHeadStart" then
  local existing=heads[m.key];if existing then existing.model:Destroy() end
  if typeof(m.caster)~="Instance" then return end
  local caster=m.caster :: Instance;if not caster:IsA("Model") then return end
  local model=Instance.new("Model");model.Name="KcmKuramaHead"
  local orange=Color3.fromRGB(255,174,34);local gold=Color3.fromRGB(255,226,91)
  local skull=part(model,"Head",Vector3.new(7,7,6),orange,Enum.PartType.Ball);skull.Transparency=.25
  local muzzle=part(model,"Muzzle",Vector3.new(5,2.7,5),gold);muzzle.CFrame=CFrame.new(0,-1,-3.4)
  local jaw=part(model,"Jaw",Vector3.new(4.7,1,4.8),orange);jaw.CFrame=CFrame.new(0,-2.8,-3.3)
  for _,side in {-1,1} do
   local ear=part(model,"Ear",Vector3.new(1.5,4,2),orange);ear.CFrame=CFrame.new(side*2.7,4,0)*CFrame.Angles(0,0,-side*.32)
   local eye=part(model,"Eye",Vector3.new(1.7,.3,.25),Color3.fromRGB(20,9,8));eye.CFrame=CFrame.new(side*1.7,.5,-2.9)*CFrame.Angles(0,0,side*.18)
   local tooth=part(model,"Fang",Vector3.new(.45,1.3,.45),Color3.fromRGB(255,250,205));tooth.CFrame=CFrame.new(side*1.7,-2,-5)
  end
  model.PrimaryPart=skull;model.Parent=folder();heads[m.key]={model=model,caster=caster,at=m.at,untilAt=m.untilAt}
 elseif m.kind=="KuramaHeadEnd" then
  local head=heads[m.key];if head then head.model:Destroy();heads[m.key]=nil end
 elseif m.kind=="NarutoComboStart" then
  remove(m.key);local model=Instance.new("Model");model.Name=m.ability;model.Parent=folder()
  local blue=Color3.fromRGB(107,217,255)
  local orb=part(model,"Core",Vector3.one,if m.ability=="KuramaHeadBomb" then Color3.fromRGB(31,5,40) else blue,Enum.PartType.Ball)
  if m.ability=="KuramaHeadBomb" then orb.Material=Enum.Material.SmoothPlastic end
  local halo=part(model,"Chakra",Vector3.one*1.3,if m.ability=="KuramaHeadBomb" then Color3.fromRGB(165,80,255) else blue,Enum.PartType.Ball);halo.Material=Enum.Material.ForceField;halo.Transparency=.3
  local blades:{Part}={}
  if m.ability~="KuramaHeadBomb" then for _=1,4 do local blade=part(model,"WindBlade",Vector3.new(.12,.3,8),Color3.fromRGB(196,247,255));blade.Transparency=.3;table.insert(blades,blade) end end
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
  if m.kind=="NarutoComboBlast" and e.ability=="KuramaHeadBomb" then e.radius=62.5;e.fade=workspace:GetServerTimeNow() end
  if e.phase=="Blast" and e.ability~="KuramaHeadBomb" then e.radius=math.max(1,m.radius or 1) end
  if e.helper and e.phase~="Preparing" and workspace:GetServerTimeNow()>e.at+2.3 then e.helper:Destroy();e.helper=nil end
 elseif m.kind=="NarutoComboEnd" then
  local e=active[m.key];if e then if e.phase=="Blast" then e.fade=e.fade or workspace:GetServerTimeNow() else remove(m.key) end end
 end
end
function V.Update(now:number)
 for key,h in heads do
  local root=h.caster:FindFirstChild("HumanoidRootPart")
  if not root or not root:IsA("BasePart") or not h.caster.Parent or now>=h.untilAt then h.model:Destroy();heads[key]=nil
  else h.model:PivotTo(root.CFrame*CFrame.new(0,4,-4));for _,d in h.model:GetDescendants() do if d:IsA("BasePart") then d.LocalTransparencyModifier=math.clamp((now-h.untilAt+.3)/.3,0,1) end end end
 end
 for key,e in active do
  if now-e.last>16 or not e.model.Parent then remove(key);continue end
  local fade=if e.fade then math.clamp((now-e.fade)/.6,0,1) else 0
  if fade>=1 then remove(key);continue end
  local size=if e.ability=="KuramaHeadBomb" then .5+6.5*math.clamp((now-e.at)/2.02,0,1) elseif e.ability=="KuramaCloneCombo" then 3 else 2
  local pos=e.position+Vector3.new(0,if e.ability=="KuramaHeadBomb" then 4 else 2,0)
  if e.phase=="Blast" then
   size=e.radius*2*(if e.fade and e.ability=="KuramaHeadBomb" then math.max(.05,fade) else 1)
   e.orb.Transparency=.84+.16*fade;e.halo.Transparency=.65+.35*fade
  else e.orb.Transparency=fade;e.halo.Transparency=.25+.75*fade end
  local side=e.direction:Cross(Vector3.yAxis)
  e.orb.CFrame=CFrame.new(pos+(if e.second and e.phase~="Blast" then side*6 else Vector3.zero));e.orb.Size=Vector3.one*math.max(.1,size)
  e.halo.CFrame=e.orb.CFrame;e.halo.Size=e.orb.Size*1.1
  for i,blade in e.blades do
   blade.CFrame=e.orb.CFrame*CFrame.Angles(0,now*22+i*math.pi/2,0)*CFrame.new(0,0,-size*1.3)
   blade.Size=Vector3.new(.15,.3,math.max(.3,size*2));blade.Transparency=if e.phase=="Blast" then .8+.2*fade else .25+.75*fade
  end
  if e.second then e.second.CFrame=CFrame.new(pos-side*6);e.second.Transparency=if e.phase=="Blast" then 1 else fade end
 end
end
function V.Reset()
 for key in active do remove(key) end;for key,h in heads do h.model:Destroy();heads[key]=nil end
 if rootFolder then rootFolder:Destroy();rootFolder=nil end
end
V.Event=V.Handle;V.Clear=V.Reset
return V
