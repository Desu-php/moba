--!strict
local Flame=require(script.Parent.SasukeFlameFX)
local Katon=require(script.Parent.KatonEffects)
local FX={}
local active:{any}={}
local function source(folder:Folder,point:Vector3,scale:number,black:boolean):Part
 local p=Instance.new("Part");p.Name="FlameSource";p.Size=Vector3.one*.1;p.Anchored=true
 p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false;p.Transparency=1;p.Position=point;p.Parent=folder
 Flame.Attach(p,scale,black,false);return p
end
function FX.Clear() Katon.clear();for _,e in active do e.folder:Destroy() end;table.clear(active) end
function FX.Message(m:any,parent:Folder):boolean
 if m.id=="FireEnd" and m.extra and m.extra.fireSerial then
  for i=#active,1,-1 do
   local e=active[i]
   if e.serial==m.extra.fireSerial and e.caster==m.character then
    e.folder:Destroy()
    table.remove(active,i)
   end
  end
 end
 if Katon.message(m,parent) then return true end
 if m.id~="BlackBurn" and m.id~="BlackCoating" then return false end
 local f=Instance.new("Folder");f.Name=m.id;f.Parent=parent
 local e:any={id=m.id,folder=f,at=m.at,untilAt=m.at+m.duration,caster=m.character,serial=m.extra.fireSerial,target=m.extra.target,nodes={}}
 table.insert(active,e)
 for i=1,if e.id=="BlackCoating" then 8 else 4 do table.insert(e.nodes,source(f,m.position,if e.id=="BlackCoating" then 1.7 else .9,true)) end
 return true
end
function FX.Update(now:number)
 Katon.update(now)
 for i=#active,1,-1 do local e=active[i]
  local target=e.target or e.caster;local h=if target and target.Parent then target:FindFirstChildOfClass("Humanoid") else nil
  if now>=e.untilAt or not h or h.Health<=0 or (e.id=="BlackCoating" and ((target:GetAttribute("AmaterasuCoatingUntil") or 0) :: number)<=now) then
   e.folder:Destroy();table.remove(active,i);continue
  end
  local root=target:FindFirstChild("HumanoidRootPart")
   if root and root:IsA("BasePart") then for j,p in e.nodes do local angle=j*math.pi*2/#e.nodes+now*.7
    local radius=if e.id=="BlackCoating" then 2.4 else .65
    p.Position=root.Position+Vector3.new(math.cos(angle)*radius,if e.id=="BlackCoating" then -.4 else (j%2)-.7,math.sin(angle)*radius)
   end end
 end
end
return FX
