--!strict
-- Reuse the existing curated fox head meshes, including eyes and face markings.
local V={};local active:{[Model]:any}={}
local function remove(model:Model) local e=active[model];if e then e.folder:Destroy();active[model]=nil end end
function V.Event(m:any,parent:Folder)
 if m.kind=="KuramaThreeHeadStart" and typeof(m.caster)=="Instance" and (m.caster :: Instance):IsA("Model") then
  remove(m.caster);local f=Instance.new("Folder");f.Name="KuramaAdditionalHeads";f.Parent=parent
  active[m.caster]={folder=f,parts={},costume=nil,at=m.startedAt}
 elseif m.kind=="KuramaThreeHeadEnd" then remove(m.caster) end
end
local function build(e:any,costume:Instance)
 e.folder:ClearAllChildren();table.clear(e.parts);e.costume=costume
 for _,source in costume:GetChildren() do
  if not source:IsA("BasePart") then continue end
  if not (string.find(source.Name,"hea",1,true) or string.find(source.Name,"eyes",1,true) or string.find(source.Name,"FaceMark",1,true)) then continue end
  for _,side in {-1,1} do
   local p=source:Clone();p.Name="KuramaSideHead"..side.."_"..source.Name
   for _,child in p:GetChildren() do if not child:IsA("DataModelMesh") then child:Destroy() end end
   p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.Massless=true;p.CastShadow=false;p.Parent=e.folder
   table.insert(e.parts,{part=p,source=source,side=side})
  end
 end
end
function V.Update(now:number)
 for model,e in active do
  local root=model:FindFirstChild("HumanoidRootPart");local hp=model:FindFirstChildOfClass("Humanoid")
  if not model.Parent or not root or not root:IsA("BasePart") or not hp or hp.Health<=0 or model:GetAttribute("KuramaThreeHeadActive")~=true or model:GetAttribute("KuramaActive")~=true then remove(model);continue end
  local costume=model:FindFirstChild("DisplayedHeroAppearance")
  if not costume or costume:GetAttribute("AppearanceForm")~="Kurama" then continue end
  if e.costume~=costume or #e.parts==0 then build(e,costume) end
  local reveal=math.clamp((now-e.at)/.4,0,1)
  for _,entry in e.parts do
   local source=entry.source;local p=entry.part
   if source.Parent~=costume then e.costume=nil;continue end
   local side=entry.side;local base=root.CFrame:ToObjectSpace(source.CFrame)
   local pivot=Vector3.new(0,7,-7)
   local shift=CFrame.new(side*7*reveal,-.5,2.8)*CFrame.new(pivot)*CFrame.Angles(0,side*(.20+.045*math.sin(now*1.3)),side*-.08)*CFrame.new(-pivot)
   p.CFrame=root.CFrame*shift*base;p.Transparency=1-(1-source.Transparency)*reveal
  end
 end
end
function V.Clear() for model in active do remove(model) end end
return V
