--!strict
local KunaiSlow=require(script.Parent.KunaiSlow)
local Targeting = require(script.Parent.SummonTargeting)
local snakeProfile = { acquire = 120, pursue = 132, siege = 120 }
local Navigation=require(script.Parent.CloneNavigation)
local Collision=require(script.Parent.SummonCollision)
local Damage=require(script.Parent.DamageService)
local Strike=require(script.Parent.NpcStrike)
local Targets=require(script.Parent.AbilityTargetService)
local SummoningCast=require(script.Parent.SummoningCast)
local Pose=require(game.ReplicatedStorage.Shared.AodaPose)
local Reach=require(game.ReplicatedStorage.Shared.Combat.AbilityReach)
local biteDuration=require(game.ReplicatedStorage.Shared.AodaClips).Bite.duration
local biteReach=230/16
local biteRise=5
local function moveSpeed(rank:number):number return if rank>=6 then 420/16 else 330/16 end
local Appearance=require(game.ReplicatedStorage.Shared.AodaAppearance)
local S={}
local summons:{any}={}
local poisons:{any}={}
local Fighters=require(script.Parent.FighterStateService)
local Teams=require(script.Parent.TeamService)
-- The animated hulls remain solid for everyone outside this particular grip.
local function ignoreGripContact(s:any,target:Model)
 if s.grips[target] then return end
 local folder=Instance.new("Folder")
 folder.Name="GripContacts"
 folder.Parent=s.model
 local function exclude(part:Instance)
  if not part:IsA("BasePart") or not (part.CanCollide or part.Parent==target) then return end
  for _,station in s.stations do
   if station.part then
    local pair=Instance.new("NoCollisionConstraint")
    pair.Part0=station.part;pair.Part1=part;pair.Parent=folder
   end
  end
 end
 for _,part in target:GetDescendants() do exclude(part) end
 local overlap=OverlapParams.new()
 overlap.FilterType=Enum.RaycastFilterType.Include
 overlap.FilterDescendantsInstances={target}
 overlap.RespectCanCollide=true;overlap.CollisionGroup="CreatureBodies";overlap.MaxParts=1
 s.grips[target]={folder=folder,added=target.DescendantAdded:Connect(exclude),overlap=overlap}
end
local function clearGrip(s:any,target:Model)
 local grip=s.grips[target]
 grip.added:Disconnect()
 grip.folder:Destroy()
 s.grips[target]=nil
end
-- Restore contact only after the uncoiled hulls and the victim are clear of one another.
local function clearSeparatedGrips(s:any,now:number)
 if now<s.nextGripCheck or not next(s.grips) then return end
 s.nextGripCheck=now+.1
 for target,grip in s.grips do
  if s.channel and s.channel.target==target then continue end
  local touching=false
  if target:IsDescendantOf(workspace) then
   for _,station in s.stations do
    if station.part and #workspace:GetPartsInPart(station.part,grip.overlap)>0 then touching=true;break end
   end
  end
  if not touching then clearGrip(s,target) end
 end
end
local function release(s:any)
 Damage.ClearAodaGuard(s.model);s.channel=nil;s.model:SetAttribute("AodaConstrictUntil",0);s.model:SetAttribute("AodaGuardUntil",0)
end
local function remove(i:number)
 local s=summons[i];release(s)
 Strike.cancel(s.model)
 for target in s.grips do clearGrip(s,target) end
 Navigation.Remove(s.model);s.model:Destroy();table.remove(summons,i)
end
function S.Reset() for i=#summons,1,-1 do remove(i) end;table.clear(poisons) end
function S.Get(owner:Model):any
 for _,s in summons do if s.owner==owner then return s end end
 return nil
end
local function bind(owner:Model,target:Model,now:number):(boolean,string)
 local s=S.Get(owner);if not s or not Damage.CanAct(s.model) or s.rank<6 then return false,"Нужна взрослая Аода" end
 local tr=target:FindFirstChild("HumanoidRootPart");local h=target:FindFirstChildOfClass("Humanoid")
 local kind=target:GetAttribute("EntityKind")
 if target==s.model or not tr or not tr:IsA("BasePart") or not h or not Damage.CanAct(target) or target:FindFirstChildOfClass("ForceField")
  or kind=="Tower" or kind=="Core" or kind=="Structure" then return false,"Выберите бойца" end
 local allied=Teams.GetId(owner)~=nil and Teams.GetId(owner)==Teams.GetId(target)
 if not allied and not Damage.CanDamage(s.model,target) then return false,"Недоступная цель" end
 if Reach.distance(target,tr.Position-s.root.Position)>300/16 then return false,"Цель слишком далеко от Аоды" end
 if now<s.constrictAt or s.channel then return false,"Удушение/защита восстанавливается" end
 if ((s.model:GetAttribute("CombatStunUntil") or 0) :: number)>now or ((s.model:GetAttribute("SleepUntil") or 0) :: number)>now then return false,"Аода под контролем" end
 local ray=RaycastParams.new();ray.FilterDescendantsInstances={s.model,owner,target};ray.RespectCanCollide=true
 if workspace:Raycast(s.root.Position,tr.Position-s.root.Position,ray) then return false,"Путь Аоды перекрыт" end
 local center=Navigation.GroundPoint(s.model,owner,target,tr.Position)
 if not center then return false,"Нет опоры для захвата" end
 local victim=if allied then nil else Fighters.GetOrCreate(target)
 Strike.cancel(s.model)
 ignoreGripContact(s,target)
 s.model:PivotTo(CFrame.new(center)*s.root.CFrame.Rotation)
 s.model:SetAttribute("AodaStrikeAt",-100);s.constrictAt=now+30;s.channel={target=target,life=target:GetAttribute("LifeId"),untilAt=now+3,next=now+1,ticks=0,allied=allied}
 s.model:SetAttribute("Ready_AodaBind",s.constrictAt);owner:SetAttribute("Ready_AodaBind",s.constrictAt);owner:SetAttribute("Ready_AodaGuardSelf",s.constrictAt)
 Navigation.Stop(s.model);s.model:SetAttribute("SummonMoving",false);s.model:SetAttribute("AodaConstrictUntil",now+3)
 if allied then Damage.SetAodaGuard(target,s.model,now+3);s.model:SetAttribute("AodaGuardUntil",now+3)
 elseif victim then Fighters.StunSpell(victim,4) end
 return true,"Cast"
end
-- Sample the same spine stations the client animates, including when Aoda coils.
local function fitBody(s:any,now:number)
 local first,second,blend,reach=Pose.sample(s.model,now,s.scale)
 local frame=s.root.CFrame*s.spineOrigin
 local previous: Vector3?=nil
 for index,station in s.stations do
  local bone=station.bone
  local transform=Pose.transform(bone.Name,first[bone.Name],second[bone.Name],blend,reach,s.scale)
  local point=(frame*bone.CFrame*transform).Position
  if previous then
   local delta=point-previous
   if delta.Magnitude>.01 then
    local width=station.width
    station.part.Size=Vector3.new(width,width,delta.Magnitude+.2*s.scale)
    station.part.CFrame=CFrame.lookAt((previous+point)*.5,point)
   end
  end
  previous=point
 end
end
local function poisonBite(s:any,target:Model,now:number)
 local kind=target:GetAttribute("EntityKind")
 if now<s.poisonAt or kind=="Tower" or kind=="Core" or kind=="Base" then return end
 local hp=target:FindFirstChildOfClass("Humanoid")
 if not hp or hp.Health<=0 then return end
 local adult=s.rank>=6
 local duration=if adult then 15 else 7
 s.poisonAt=now+(if adult then 20 else 25)
 target:SetAttribute("SnakePoisonUntil",now+duration)
 target:SetAttribute("SnakePoisonMove",if adult then .9 else .95)
 target:SetAttribute("SnakePoisonAttack",if adult then .85 else .9)
 target:SetAttribute("SnakePoisonArmor",if adult then 4 else 1)
 Fighters.SetWalkSpeed(target,Fighters.GetWalkSpeed(target))
 table.insert(poisons,{source=s.model,target=target,hp=hp,next=now+1,ticks=duration,damage=if adult then 20 else 10})
end
function S.Spawn(owner:Model,player:Player,rank:number,point:Vector3,visual:BindableEvent,alive:()->boolean):boolean
 local fighter=Fighters.GetOrCreate(owner)
 if not fighter then return false end
 local folder=workspace:FindFirstChild("HeroSummons") or Instance.new("Folder");folder.Name="HeroSummons";folder.Parent=workspace
 local model=Instance.new("Model");model.Name="Аода";model:SetAttribute("NativeAoda",true);model:SetAttribute("EntityKind","Summon");model:SetAttribute("SummonOwner",player.UserId)
 model:SetAttribute("TeamId",owner:GetAttribute("TeamId"));model:SetAttribute("RoundId",owner:GetAttribute("RoundId"))
 model:SetAttribute("SummonArmor",if rank>=6 then 15 else 10)
 local root=Instance.new("Part");root.Name="HumanoidRootPart";root.Size=Vector3.new(3,4,3);root.Transparency=1;root.Anchored=true;root.Parent=model;model.PrimaryPart=root
 local h=Instance.new("Humanoid");h.MaxHealth=if rank>=6 then 1500 else 500;h.Health=h.MaxHealth;h.HipHeight=0;h.RequiresNeck=false;h.Parent=model
 h.WalkSpeed=moveSpeed(rank)
 Appearance.Build(model,root,rank>=6)
 Collision.Apply(model);Navigation.Register(model,root,h)
 if not Navigation.Place(model,owner,CFrame.new(point),3) then Navigation.Remove(model);model:Destroy();return false end
 local scale=model:GetAttribute("AodaScale") :: number
 local skin=model:FindFirstChild("AodaSkin") :: MeshPart
 local base=skin:FindFirstChild("Root") :: Bone
 local stations={}
 for _,index in {-1,0,4,8,12,16,20,24} do
  local bone=base:FindFirstChild(if index<0 then "Head" else string.format("Spine%02d",index)) :: Bone
  local width=scale*math.clamp(2.5-index*.075,.65,2.5)
  table.insert(stations,{bone=bone,width=width,part=if index<0 then nil else Collision.Hull(model,root,Vector3.one)})
 end
 local s:any={model=model,root=root,h=h,owner=owner,untilAt=workspace:GetServerTimeNow()+10+5*(rank-1),rank=rank,damage=if rank>=6 then 101 else 41,attackAt=0,poisonAt=0,constrictAt=0,nextTarget=0,target=nil}
 s.onBite=function(_:Model,target:Model,now:number) poisonBite(s,target,now) end
 s.biteOptions={
  duration=biteDuration,horizontal=true,maxRise=biteRise,
  valid=function() return not s.channel and workspace:GetServerTimeNow()<s.untilAt and alive() end,
 }
 s.grips={};s.nextGripCheck=0
 s.scale=scale;s.stations=stations;s.spineOrigin=(skin:GetAttribute("AodaOffset") :: CFrame)*base.CFrame
 SummoningCast.play(fighter,workspace:GetServerTimeNow(),alive,function() return root.CFrame end,visual,function()
  for i=#summons,1,-1 do if summons[i].owner==owner then remove(i) end end
  s.untilAt=workspace:GetServerTimeNow()+10+5*(rank-1)
  fitBody(s,workspace:GetServerTimeNow())
  model.Parent=folder;table.insert(summons,s)
 end,function() Navigation.Remove(model);model:Destroy() end)
 return true
end
local function hunt(s:any,now:number,dt:number)
 local target=s.target
 local tr=if target then target:FindFirstChild("HumanoidRootPart") else nil
 if not target or not tr or not tr:IsA("BasePart") or not Targeting.canTrack(s.model,target) then
  Navigation.Stop(s.model)
  return
 end
 Navigation.SetFrontline(s.model,target,true)
 local delta=tr.Position-s.root.Position
 local gap=(delta*Vector3.new(1,0,1)).Magnitude
 if gap>biteReach or math.abs(delta.Y)>=biteRise or not Targets.Visible(s.model,target,s.root.Position,tr.Position) then
  local moving=Navigation.Step(s.model,s.owner,target,tr,biteReach,now,dt,moveSpeed(s.rank))
  s.model:SetAttribute("SummonMoving",moving)
  return
 end
 Navigation.Hold(s.model)
 if now>=s.attackAt and Strike.begin(s.model,target,now,.22,biteReach,s.damage,s.onBite,s.biteOptions) then
  s.attackAt=now+(if s.rank>=6 then 1.6 else 2)/KunaiSlow.multiplier(s.model,now)
  s.model:SetAttribute("AodaStrikeDistance",gap)
  s.model:SetAttribute("AodaStrikeAt",now)
 end
end
function S.Update(now:number,dt:number)
 for i=#poisons,1,-1 do local poison=poisons[i]
  if poison.ticks<=0 or not Damage.CanDamage(poison.source,poison.target) then
   if poison.target.Parent and ((poison.target:GetAttribute("SnakePoisonUntil") or 0) :: number)<=now then Fighters.SetWalkSpeed(poison.target,Fighters.GetWalkSpeed(poison.target)) end
   table.remove(poisons,i)
  elseif now>=poison.next then poison.next+=1;poison.ticks-=1;Damage.Apply(poison.source,poison.hp,poison.damage) end
 end
 for i=#summons,1,-1 do local s=summons[i]
  if not s.owner.Parent or not Damage.CanAct(s.owner) or not s.model.Parent or s.h.Health<=0 or now>=s.untilAt then remove(i);continue end
  if not s.channel then Navigation.Settle(s.model,s.owner,dt) end
  local controlled=((s.model:GetAttribute("CombatStunUntil") or 0) :: number)>now or ((s.model:GetAttribute("SleepUntil") or 0) :: number)>now
  if controlled then
   if Strike.busy(s.model) then
    Strike.cancel(s.model)
    s.model:SetAttribute("AodaStrikeAt",-100)
   end
   Navigation.Stop(s.model)
  end
  local channel=s.channel
  if channel then
   local target=channel.target;local tr=target:FindFirstChild("HumanoidRootPart")
   if controlled or not tr or not tr:IsA("BasePart") or not Damage.CanAct(target) or target:GetAttribute("LifeId")~=channel.life
    or (not channel.allied and Reach.distance(channel.target,tr.Position-s.root.Position)>300/16)
    or (channel.allied and Teams.GetId(target)~=Teams.GetId(s.owner)) or (not channel.allied and not Damage.CanDamage(s.model,target)) then release(s)
   else
    if channel.allied then
     local center=Navigation.GroundPoint(s.model,s.owner,target,tr.Position)
     if center then s.model:PivotTo(CFrame.new(center)*s.root.CFrame.Rotation) end
    end
    while not channel.allied and channel.ticks<5 and now+1e-5>=channel.next do
     channel.next+=.5;channel.ticks+=1;local hp=target:FindFirstChildOfClass("Humanoid");if hp then Damage.Apply(s.model,hp,50,"Physical") end
    end
    if now>=channel.untilAt then release(s) end
   end
  end
  if not s.channel and not controlled and now>=s.nextTarget then
   s.nextTarget=now+.4
   local best=Targeting.choose(s.model,s.root.Position,s.target,snakeProfile)
   s.target=best
   s.model:SetAttribute("SummonTarget",if best then best.Name else "")
   if s.rank>=6 and now>=s.constrictAt then
    local ownerHealth=s.owner:FindFirstChildOfClass("Humanoid")
    local guarding=ownerHealth and ownerHealth.Health<=ownerHealth.MaxHealth*.5 and bind(s.owner,s.owner,now)
    if not guarding and best then bind(s.owner,best,now) end
   end
  end
  -- An autonomous grip can interrupt a bite. Ordinary navigation waits
  -- for the entire clip while the animated combat hulls continue to update.
  if not s.channel and not controlled and not Strike.busy(s.model) then hunt(s,now,dt) end
  fitBody(s,now)
  clearSeparatedGrips(s,now)
 end
end
return S
