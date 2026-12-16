--!strict
local F=require(game.ReplicatedStorage.Shared.Abilities.SasukeFireRules)
local Flame=require(script.Parent.SasukeFlameFX)
local StormFire=require(script.Parent.StormFire)
local FX={}
local active:{any}={}
local function source(folder:Folder,point:Vector3,scale:number,black:boolean):Part
 local p=Instance.new("Part");p.Name="FlameSource";p.Size=Vector3.one*.1;p.Anchored=true
 p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false;p.Transparency=1;p.Position=point;p.Parent=folder
 Flame.Attach(p,scale,black,false);return p
end
function FX.Clear() for _,e in active do e.folder:Destroy() end;table.clear(active) end
function FX.Message(m:any,parent:Folder):boolean
 if m.id=="FireEnd" then
  for i=#active,1,-1 do if active[i].serial==m.extra.fireSerial then active[i].folder:Destroy();table.remove(active,i) end end
  return true
 end
 if m.id~="FireBreath" and m.id~="BlackBurn" and m.id~="BlackCoating" then return false end
 local f=Instance.new("Folder");f.Name=m.id;f.Parent=parent
 local e:any={id=m.id,folder=f,at=m.at,untilAt=m.at+m.duration,serial=m.extra.fireSerial,caster=m.character,target=m.extra.target,origin=m.position,direction=m.extra.direction,nodes={},rails={}}
 table.insert(active,e)
 if e.id=="FireBreath" then
  local appearance=e.caster and e.caster:FindFirstChild("HeroAppearance")
  e.lip=if appearance then appearance:FindFirstChild("Lip") else nil
  e.ground=m.extra.origin.Y-2.5
  e.castOrigin=m.extra.origin
  e.fire=StormFire.attach(f,e.origin)
  -- Lightweight outline follows the expanding front, then the three reference circles.
  for _=1,72 do local p=Instance.new("Part");p.Name="DamageBoundary";p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false
   p.Material=Enum.Material.Neon;p.Color=Color3.fromRGB(255,125,30);p.Transparency=.7;p.Parent=f;table.insert(e.rails,p)
  end
 else
  for i=1,if e.id=="BlackCoating" then 8 else 4 do table.insert(e.nodes,source(f,m.position,if e.id=="BlackCoating" then 1.7 else .9,true)) end
 end
 return true
end
function FX.Update(now:number)
 for i=#active,1,-1 do local e=active[i]
  local target=e.target or e.caster;local h=if target and target.Parent then target:FindFirstChildOfClass("Humanoid") else nil
  if now>=e.untilAt or not h or h.Health<=0 or (e.id=="BlackCoating" and ((target:GetAttribute("AmaterasuCoatingUntil") or 0) :: number)<=now) then
   e.folder:Destroy();table.remove(active,i);continue
  end
  local age=math.max(0,now-e.at)
  if e.id=="FireBreath" then
   local dir=e.direction
   local head=e.caster:FindFirstChild("Head")
   local mouth=e.origin
   if head and head:IsA("BasePart") then
    local lip=e.lip
    if lip and lip.Parent and lip:IsA("BasePart") then
     -- Follow the animated face, but never fire through it if the head turns.
     mouth=lip.Position+dir*math.max(.015,.65-(lip.Position-head.Position):Dot(dir))
    else
     mouth=head.Position+dir*.65
    end
   end
   StormFire.update(e.fire,mouth,e.castOrigin,dir,age)
   if e.boundaryReady then continue end
   e.boundaryReady=age>=1
   for j,p in e.rails do
    local group=math.ceil(j/24);local index=(j-1)%24;local offset:number;local radius:number
    if age<1 then offset=F.front(age)/16;radius=F.radius(age)/16;p.Transparency=if group==1 then .65 else 1
    else local circle=({{100,100},{300,300},{675,450}})[group];offset=circle[1]/16;radius=circle[2]/16;p.Transparency=.78 end
    local base=e.castOrigin+dir*offset;local a=index*math.pi/12;local b=(index+1)*math.pi/12
    local first=Vector3.new(base.X+math.cos(a)*radius,e.ground,base.Z+math.sin(a)*radius)
    local last=Vector3.new(base.X+math.cos(b)*radius,e.ground,base.Z+math.sin(b)*radius)
    p.Size=Vector3.new(.09,.09,(last-first).Magnitude);p.CFrame=CFrame.lookAt((first+last)/2,last)
   end
  else
   local root=target:FindFirstChild("HumanoidRootPart")
   if root and root:IsA("BasePart") then for j,p in e.nodes do local angle=j*math.pi*2/#e.nodes+now*.7
    local radius=if e.id=="BlackCoating" then 2.4 else .65
    p.Position=root.Position+Vector3.new(math.cos(angle)*radius,if e.id=="BlackCoating" then -.4 else (j%2)-.7,math.sin(angle)*radius)
   end end
  end
 end
end
return FX
