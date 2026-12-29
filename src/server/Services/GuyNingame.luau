--!nonstrict
local Navigation=require(script.Parent.CloneNavigation)
local Collision=require(script.Parent.SummonCollision)
local Targeting=require(script.Parent.SummonTargeting)
local Targets=require(script.Parent.AbilityTargetService)
local Damage=require(script.Parent.DamageService)
local Strike=require(script.Parent.NpcStrike)
local Clock=require(script.Parent.SummonClock)
local Fighters=require(script.Parent.FighterStateService)
local Spells=require(game.ReplicatedStorage.Shared.Abilities.GamakichiSpells)
local Oil=require(script.Parent.OilStatusService)
local Projectiles=require(script.Parent.GamakichiService)
local D=require(game.ReplicatedStorage.Shared.Abilities.GuyDefinitions)
local config=D.Ningame
local biteDuration=.3
local biteWindup=biteDuration/2
local serial=0
local profile={acquire=30,pursue=40,leash=55}
local Turtle={}
local function clock() return workspace:GetServerTimeNow() end

function Turtle.start()
 Damage.Applied.Event:Connect(function(from,target,dealt,_,kind)
  if kind~="Attack" or not target:GetAttribute("Ningame") or not from.Parent or not target.Parent then return end
  if from:GetAttribute("MinionType")=="Ranged" or from:GetAttribute("EntityKind")=="Tower" then return end
  if (from:GetPivot().Position-target:GetPivot().Position).Magnitude>7 then return end
  local hp=from:FindFirstChildOfClass("Humanoid")
  if hp and Damage.CanDamage(target,from) then Damage.Apply(target,hp,dealt*config.reflect,"Fixed") end
 end)
end
function Turtle.spawn(owner,player,rank,current)
 local speed=13
 local m=Instance.new("Model");m.Name="Нингаме"
 local root=Instance.new("Part");root.Name="HumanoidRootPart";root.Transparency=1
 root.Size=Vector3.new(4,2.4,4.8);root.Anchored=true;root.Parent=m;m.PrimaryPart=root
 local hp=Instance.new("Humanoid")
 hp.WalkSpeed=speed
 hp.RequiresNeck=false;hp.EvaluateStateMachine=false;hp.BreakJointsOnDeath=false
 hp.MaxHealth=if rank>=6 then 1800 else 500;hp.Health=hp.MaxHealth;hp.Parent=m
 local adult=rank>=6
 local attack=if adult then 100 else 40
 m:SetAttribute("SummonArmor",D.turtleArmor(adult,false))
 m:SetAttribute("SummonRank",rank)
 local caster={model=m,root=root,spells=Spells.new()}
 serial+=1
 local key="Ningame:"..serial
 m:SetAttribute("Ningame",attack);m:SetAttribute("EntityKind","Summon")
 m:SetAttribute("AutonomousSummon",true);m:SetAttribute("SummonOwner",player.UserId)
 for _,attribute in {"TeamId","RoundId","ObitoRealm"} do m:SetAttribute(attribute,owner:GetAttribute(attribute)) end
 local limbs={}
 local function oval(name,size,p,color,limb)
  local part=Instance.new("Part");part.Name=name;part.Shape=Enum.PartType.Ball
  part.Size=size;part.Color=Color3.fromHex(color);part.Material=Enum.Material.SmoothPlastic
  part.Massless=true;part.CanQuery=false;part.CanCollide=false;part.CFrame=CFrame.new(p);part.Parent=m
  local weld=Instance.new("Weld");weld.Part0=root;weld.Part1=part;weld.C0=part.CFrame;weld.Parent=part
  if limb then table.insert(limbs,{part=part,joint=weld,offset=weld.C0,side=limb}) end
 end
 local v=Vector3.new
 oval("Rim",v(4.9,1.4,5.7),v(0,-.22,0),"E2AF69")
 oval("Shell",v(4.6,2.75,5.4),v(0,.3,0),"90392D")
 for i=1,6 do
  local a=i*math.pi/3
  oval("Scute",v(1.65,.72,1.75),v(1.26*math.cos(a),1.27,1.48*math.sin(a)),"BE5337")
 end
 oval("Crown",v(2.1,.81,2.4),v(0,1.45,0),"E37846")
 oval("Head",v(1.72,1.58,1.9),v(0,.1,-2.84),"769759",0)
 oval("Muzzle",v(1.4,.68,1.2),v(0,-.2,-3.36),"D2BF79",0)
 oval("Band",v(1.85,.46,1.94),v(0,.53,-2.85),"222E49",0)
 oval("Plate",v(.97,.36,.17),v(0,.54,-3.78),"CDD7D6",0)
 for _,side in {-1,1} do
  oval("Eye",v(.22,.24,.19),v(side*.5,.16,-3.55),"1D1822",0)
  for _,z in {-1,1} do
   oval("Foot",v(1.04,1.59,1.33),v(side*1.6,-.81,z*1.58),"77974D",side*z)
  end
 end
 Collision.Apply(m)
 local folder=workspace:FindFirstChild("HeroSummons") or Instance.new("Folder")
 folder.Name="HeroSummons";folder.Parent=workspace;m.Parent=folder
 Navigation.Register(m,root,hp,1.6)
 m.Destroying:Once(function()
  Strike.cancel(m)
  Navigation.Remove(m)
  Fighters.Remove(m)
  Oil.ClearSource(key)
 end)
 Navigation.Place(m,owner,owner:GetPivot(),6)
 local ends=clock()+5+5*rank
 local function active() return clock()<ends and current() end
 local biteOptions={duration=biteDuration,valid=active}
 local nextScan,nextAttack,hidden=0,0,0
 local target
 local shellReady,oilCheck,healedAt=0,0,0
 while m.Parent and active() and hp.Health>0 do
  local dt=math.min(.1,Clock.wait(.05))
  if not m.Parent or not active() or hp.Health<=0 then break end
  local now=clock()
  local fighter=Fighters.Get(m)
  local stunned=fighter and (fighter.logic.mode=="Stunned" or (fighter.sleep and fighter.sleep.active))
  if not stunned and now>=shellReady and hp.Health<hp.MaxHealth*.3 then
   healedAt=now
   hidden=now+config.shellSeconds
   shellReady=now+config.shellCooldown
  end
  local hiding=now<hidden
  local moving=false
  if hiding~= (m:GetAttribute("NingameShell")==true) then
   m:SetAttribute("NingameShell",hiding)
   m:SetAttribute("SummonArmor",D.turtleArmor(adult,hiding))
   m:SetAttribute("MagicResistance",if hiding then config.shellMagic*100 else 0)
   for _,limb in limbs do limb.part.Transparency=if hiding then 1 else 0 end
  end
  if healedAt<hidden then
   local through=math.min(now,hidden)
   hp.Health=math.min(hp.MaxHealth,hp.Health+config.shellRegen*(through-healedAt))
   healedAt=through
  end
  if hiding or stunned then
   Strike.cancel(m)
   Navigation.Stop(m)
   if caster.spells.flight then Spells.cancel(caster.spells);caster.oilTarget=nil end
  elseif not Strike.busy(m) and Navigation.Settle(m,owner,dt) then
   if caster.spells.flight then Projectiles.ResolveOil(caster,key,now) end
   if now>=nextScan then
    nextScan=now+.3
    target=Targeting.choose(m,root.Position,target,profile,owner:GetPivot().Position)
   end
   if target and not Targeting.canTrack(m,target) then target=nil end
   local goal=target or owner
   local dest=goal:FindFirstChild("HumanoidRootPart")
   if not dest then break end
   local delta=(dest.Position-root.Position)*v(1,0,1)
   if adult and target and now>=oilCheck and not caster.spells.flight and now>=caster.spells.oilReady and (target:GetAttribute("OilUntil") or 0)<=now then
    oilCheck=now+.3
    Projectiles.LaunchOil(caster,target,dest.Position,now)
   end
   if caster.spells.flight then
    Navigation.Stop(m)
    if target and delta.Magnitude>.1 then root.CFrame=CFrame.lookAt(root.Position,root.Position+delta) end
   elseif delta.Magnitude>(if target then 5 else 8) or not Targets.Visible(m,goal,root.Position,dest.Position) then
    moving=Navigation.Step(m,owner,goal,dest,if target then 4.5 else 7,now,dt,speed,nil)
   elseif target and now>=nextAttack and Strike.begin(m,target,now,biteWindup,7,attack,nil,biteOptions) then
    Navigation.Hold(m)
    nextAttack=now+config.attackInterval
   end
  end
  local biteAge=now-(nextAttack-config.attackInterval)
  local bite=if Strike.busy(m) then .6*math.max(0,1-math.abs(biteAge-biteWindup)/biteWindup) else 0
  for _,limb in limbs do
   local stride=if moving then math.sin(now*10)*.4*limb.side else 0
   limb.joint.C0=limb.offset*CFrame.new(0,math.max(0,stride)*.45,if limb.side==0 then -bite else stride)
  end
 end
 m:Destroy()
end
return Turtle
