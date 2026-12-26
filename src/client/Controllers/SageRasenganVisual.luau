--!strict
local Views=require(script.Parent.NpcViews)
local Art=require(script.Parent.RasenganVisual)
local CastMotion=require(script.Parent.CastMotion)
type Held={orb:Art.Orb?,helpers:{Model},started:number}
type Action={group:Model,source:Model,at:number,direction:Vector3,orb:Art.Orb?,hand:Part,helpers:{Model}}
local held:{[Model]:Held}={};local actions:{[number]:Action}={};local bursts:{Art.Burst}={}
local V={}
local function fill(helpers:{Model},count:number,source:Model,parent:Instance)
 while #helpers<count do
  local m=Views.helper(source,"SagePreparationClone",parent)
  if not m then break end
  table.insert(helpers,m)
 end
end
local function pose(m:Model,key:string,t:number)
 local values=CastMotion.sample("OrangeNinja",key,if CastMotion.Loops[key] then t%1 else math.min(1,t))
 if not values then return end
 for _,entry in Views.joints(m) do
  local a=values[entry.key]
  if a then entry.joint.Transform=a end
 end
end
local function removeAction(id:number)
 local a=actions[id];if a then
  for _,m in a.helpers do Views.giveBack(m) end
  a.group:Destroy();actions[id]=nil
 end
end
function V.Event(m:any,parent:Folder)
 if m.kind=="SageActionEnd" then removeAction(m.id);return end
 if m.kind=="SageChoPulse" then
  local b=Art.Burst(parent,m.position,"Odama","Impact",workspace:GetServerTimeNow());b.radius=28.125;b.duration=.45;table.insert(bursts,b);return
 end
 if m.kind~="SageAction" then return end
 removeAction(m.id)
 local group=Instance.new("Model");group.Name=m.action.."Effect";group.Parent=parent
 local hand=Instance.new("Part");hand.Transparency=1;hand.Anchored=true;hand.CanCollide=false;hand.CanTouch=false;hand.CanQuery=false;hand.Parent=group
 group:SetAttribute("RasenganVariant",if m.action=="ChoOdama" then "ChoOdama" else "Rasengan")
 group:SetAttribute("RasenganPhase","Holding");group:SetAttribute("RasenganStartedAt",m.startAt)
 local a:Action={group=group,source=m.source,at=m.startAt,direction=m.direction,orb=Art.Create(group,group,true),hand=hand,helpers={}}
 if m.action=="ChoOdama" then fill(a.helpers,2,m.source,group) end
 actions[m.id]=a
end
function V.Source(source:Model,parent:Folder,now:number,dt:number,hidden:boolean)
 local variant=source:GetAttribute("RasenganVariant")
 local active=not hidden and source:GetAttribute("RasenganHeld")==true and source:GetAttribute("RasenganSagePrepared")==true
 local hp=source:FindFirstChildOfClass("Humanoid");active=active and hp~=nil and hp.Health>0
 local at=(source:GetAttribute("RasenganStartedAt") or 0) :: number
 local h:Held?=held[source]
 if h and (not active or h.started~=at) then
  if h.orb then Art.Destroy(h.orb) end;for _,m in h.helpers do Views.giveBack(m) end;held[source]=nil;h=nil
 end
 if not active then return end
 if not h then local fresh:Held={orb=nil,helpers={},started=at};held[source]=fresh;h=fresh end
 assert(h)
 local second=variant=="RasenRenShuriken" or variant=="Rasengan"
 local hand=source:FindFirstChild("LeftHand")
 if second and source:GetAttribute("RasenganVisible")==true and hand and hand:IsA("BasePart") then
  if not h.orb then local orb=Art.Create(parent,source,true);orb.group.Name="SageLeftHandChakra";h.orb=orb end
  local orb=h.orb;if orb then Art.Update(orb,source,hand,now,dt) end
 elseif h.orb then Art.Destroy(h.orb);h.orb=nil end
 local ready=(source:GetAttribute("RasenganReadyAt") or 0) :: number
 local count=if now>=at+.1 and now<ready and source:GetAttribute("KcmActive")~=true then (if variant=="RasenRenShuriken" then 4 elseif variant=="Odama" then 1 else 2) else 0
 fill(h.helpers,count,source,parent)
 while #h.helpers>count do local m=table.remove(h.helpers);if m then Views.giveBack(m) end end
 local root=source:FindFirstChild("HumanoidRootPart")
 if root and root:IsA("BasePart") then for i,m in h.helpers do
  local side=if i%2==0 then 1 else -1;local z=if i>2 then -3 else 2
  local pos=root.CFrame:PointToWorldSpace(Vector3.new(side*5.5,0,z));m:PivotTo(CFrame.lookAt(pos,Vector3.new(root.Position.X,pos.Y,root.Position.Z)));pose(m,"RasenganHelper",now-at)
 end end
end
function V.Update(now:number,dt:number)
 for id,a in actions do
  local root=a.source:FindFirstChild("HumanoidRootPart");local hp=a.source:FindFirstChildOfClass("Humanoid");local t=now-a.at
  if not root or not root:IsA("BasePart") or not hp or hp.Health<=0 or t>5.3 then removeAction(id);continue end
  local pos=root.Position+a.direction*(if #a.helpers>0 then 8 else 3)+Vector3.new(0,1,0)
  a.hand.CFrame=CFrame.new(pos+Vector3.new(0,.85,.35))
  if a.orb then Art.Update(a.orb,a.group,a.hand,now,dt) end
  for i,m in a.helpers do
   local cf=CFrame.lookAt(root.Position,root.Position+a.direction);m:PivotTo(cf*CFrame.new(if i==1 then -6 else 6,0,2));pose(m,"OdamaStrike",t)
  end
 end
 for i=#bursts,1,-1 do local b=bursts[i];if now>b.at+b.duration then b.group:Destroy();table.remove(bursts,i) else
  Art.UpdateBurst(b,b.position,now)
 end end
 for model,h in held do if not model.Parent then if h.orb then Art.Destroy(h.orb) end;for _,m in h.helpers do Views.giveBack(m) end;held[model]=nil end end
end
function V.Clear()
 for id in actions do removeAction(id) end
 for _,h in held do if h.orb then Art.Destroy(h.orb) end;for _,m in h.helpers do Views.giveBack(m) end end;table.clear(held)
 for _,b in bursts do b.group:Destroy() end;table.clear(bursts)
end
return V
