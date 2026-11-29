--!strict
-- Cloak appearance is cosmetic; authoritative grants and damage remain on the server.
local V={}
local active:{[Model]:any}={};local rings:{any}={}
local function remove(model:Model)
 local e=active[model];if e then e.folder:Destroy();active[model]=nil end
end
local function part(parent:Instance,name:string):Part
 local p=Instance.new("Part");p.Name=name;p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false
 p.Material=Enum.Material.Neon;p.Color=Color3.fromRGB(255,70,20);p.Parent=parent;return p
end
function V.Event(m:any,parent:Folder)
 if m.kind=="NarutoCloakStart" and typeof(m.target)=="Instance" and (m.target :: Instance):IsA("Model") then
  local e=active[m.target]
  if not e then
   local f=Instance.new("Folder");f.Name="KuramaChakraCloak";f.Parent=parent
   local h=Instance.new("Highlight");h.Adornee=m.target;h.FillColor=Color3.fromRGB(255,65,15);h.OutlineColor=Color3.fromRGB(255,180,65)
   h.FillTransparency=.65;h.OutlineTransparency=.2;h.DepthMode=Enum.HighlightDepthMode.Occluded;h.Parent=f
   local wisps:{Part}={};for i=1,6 do local p=part(f,"ChakraWisp"..i);p.Shape=Enum.PartType.Ball;p.Size=Vector3.new(.12,.55,.12);table.insert(wisps,p) end
   e={folder=f,highlight=h,parts=wisps,grants={}};active[m.target]=e
  end
  e.grants[m.key]=true
 elseif m.kind=="NarutoCloakEnd" then
  local e=active[m.target];if e then e.grants[m.key]=nil;if next(e.grants)==nil then remove(m.target) end end
 elseif m.kind=="NarutoCloakCast" and typeof(m.position)=="Vector3" then
  local f=Instance.new("Folder");f.Name="ChakraHandover";f.Parent=parent;local pieces:{Part}={}
  for i=1,32 do table.insert(pieces,part(f,"ChakraRing"..i)) end
  table.insert(rings,{folder=f,parts=pieces,position=m.position,radius=m.radius,at=m.at})
 elseif m.kind=="NarutoCloakHeal" then
  local e=active[m.target];if e then e.healAt=m.at end
 end
end
function V.Update(now:number)
 for model,e in active do
  local root=model:FindFirstChild("HumanoidRootPart");local hp=model:FindFirstChildOfClass("Humanoid")
  if not model.Parent or not root or not root:IsA("BasePart") or not hp or hp.Health<=0 or model:GetAttribute("ChakraCloakActive")~=true then remove(model);continue end
  e.highlight.FillTransparency=.67+.05*math.sin(now*4)
  for i,p in e.parts do
   local angle=now*1.7+i*math.pi/3;local height=((now*.6+i/6)%1)*4-1.7
   p.CFrame=root.CFrame*CFrame.new(math.cos(angle)*1.45,height,math.sin(angle)*1.1)
   p.Transparency=.22+.3*math.abs(height)/2
  end
 end
 for i=#rings,1,-1 do local e=rings[i];local age=now-e.at
  if age>=.65 then e.folder:Destroy();table.remove(rings,i);continue end
  local radius=e.radius*math.clamp(age/.2,0,1)
  for j,p in e.parts do
   local a=(j-1)*math.pi*2/32;local b=j*math.pi*2/32
   local from=e.position+Vector3.new(math.cos(a)*radius,.12,math.sin(a)*radius)
   local to=e.position+Vector3.new(math.cos(b)*radius,.12,math.sin(b)*radius)
   p.Size=Vector3.new(.1,.1,math.max(.01,(to-from).Magnitude));p.CFrame=CFrame.lookAt((from+to)/2,to);p.Transparency=math.clamp(age/.65,0,1)
  end
 end
end
function V.Clear() for model in active do remove(model) end;for _,e in rings do e.folder:Destroy() end;table.clear(rings) end
return V
