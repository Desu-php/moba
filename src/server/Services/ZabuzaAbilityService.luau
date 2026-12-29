--!nonstrict
local Artifact=require(script.Parent.EquipmentEffects)
local GearPrice=require(game.ReplicatedStorage.Shared.Game.EquipmentRules)
local AttackRules = require(game.ReplicatedStorage.Shared.Combat.BasicAttackRules)
local Shared=game.ReplicatedStorage.Shared
local Reach=require(Shared.Combat.AbilityReach)
local D=require(Shared.Abilities.ZabuzaDefinitions)
local studs=require(Shared.Abilities.WorldUnits).toStuds
local cooldown=require(Shared.Config.JungleConfig).cooldown
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Damage=require(script.Parent.DamageService)
local Fighters=require(script.Parent.FighterStateService)
local Progress=require(script.Parent.HeroProgressionService)
local Stats=require(script.Parent.CharacterStatsService)
local Resource=require(script.Parent.NarutoAbilityService)
local Combat=require(script.Parent.CombatService)
local Field=require(script.Parent.KakashiField)
local Targets=require(script.Parent.AbilityTargetService)
local Push=require(script.Parent.AbilityDisplacementService)
local Mode=require(script.Parent.GameModeService)
local origin=require(Shared.Config.MapConfig).Origin
local Z={Visual=Instance.new("BindableEvent")}
local active={}
local slows={}
local function clock() return workspace:GetServerTimeNow() end
local function fx(m,id,point,duration,target)
 Z.Visual:Fire({kind="Zabuza",character=m,id=id,point=point,duration=duration,target=target,at=clock(),origin=m:GetPivot().Position})
end
local function onWater(pos)
 -- ForestLandmarks places mirrored, non-queryable pools behind the dens.
 local p=pos-origin
 if math.abs(p.Y-4)<5 then
  for _,sign in {-1,1} do
   if ((p.X*sign+109)/16.5)^2+((p.Z*sign+287)/8)^2<=1 and Mode.Layout().id=="Classic" then return true end
  end
 end
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Include
 params.FilterDescendantsInstances={workspace.Terrain}
 local floor=workspace:Raycast(pos,-Vector3.yAxis*6,params)
 return floor and floor.Material==Enum.Material.Water
end
-- One entry per source, so leaving one of two overlapping fields cannot clear the other.
local function slow(target,source,move,attack)
 local list=slows[target]
 if not list and not move then return end
 list=list or {}
 if move then list[source]={move,attack} else list[source]=nil end
 slows[target]=if next(list) then list else nil
 if not target.Parent then return end
 local walk,rate=1,1
 for _,v in list do walk=math.min(walk,v[1]);rate=math.min(rate,v[2]) end
 target:SetAttribute("MistAttackRate",if rate<1 then rate else nil)
 target:SetAttribute("MistMoveRate",if walk<1 then walk else nil)
 Fighters.RefreshWalkSpeed(target)
end
local function reveal(m)
 if m:GetAttribute("ZabuzaHidden") then
  m:SetAttribute("ZabuzaHidden",nil)
  Field.hide(m,"Zabuza",false)
 end
end
local function finish(s)
 local m=s.model
 m:SetAttribute("ZabuzaCast",nil)
 if s.f.castLockUntil==s.lock then Fighters.LockCast(s.f,0) end
 s.lock=nil
end
local function release(m)
 local s=active[m]
 if not s then return end
 active[m]=nil
 s.died:Disconnect()
 finish(s)
 reveal(m)
 m:SetAttribute("ZabuzaMist",nil)
 if m:GetAttribute("ZabuzaDemon") then
  m:SetAttribute("ZabuzaDemon",nil)
  Stats.SetAttributeLayer(m,"Demon",nil)
 end
 for t in s.affected do slow(t,s,nil) end
 for clone in s.clones do clone:Destroy() end
end
local function current(s)
 return active[s.model]==s and (not s.player or s.player.Character==s.model) and Damage.CanAct(s.model)
end
local function aura(s)
 local m=s.model
 while current(s) do
  local pos=s.f.root.Position
  local wet=(s.profile.Learned.ZabuzaDragon or 0)>0 and onWater(pos)
  local mist=m:GetAttribute("ZabuzaMist")
  local found={}
  if wet or mist then
   for _,target in Field.near(m,pos,studs(if mist then 1000 else 280)) do
    local close=wet and (pos-target:GetPivot().Position).Magnitude<=studs(280)
    found[target]=if close then 2 else 1
    if s.affected[target]~=found[target] then
     slow(target,s,if close then .45 else .85,if close then .25 else .7)
    end
   end
  end
  for t in s.affected do if not found[t] then slow(t,s,nil) end end
  s.affected=found
  task.wait(.25)
 end
 if active[m]==s then release(m) end
end
local function timedEffect(s,key,token,point,deadline)
 local m=s.model
 local seconds=deadline-clock()
 if seconds<=0 then return end
 if key=="ZabuzaMist" then
  fx(m,"Fog",point,seconds)
 elseif key=="ZabuzaHidden" then
  if not m:GetAttribute("ZabuzaMist") then return end
  Field.hide(m,"Zabuza",true)
 elseif key=="ZabuzaDemon" then
  Stats.SetAttributeLayer(m,"Demon",{strength=30,agility=0,speedMultiplier=1})
  fx(m,"Demon",point,seconds)
 end
 m:SetAttribute(key,token)
 s[key]=deadline
 task.delay(seconds,function()
  if active[m]~=s or m:GetAttribute(key)~=token then return end
  if key=="ZabuzaDemon" then Stats.SetAttributeLayer(m,"Demon",nil) else reveal(m) end
  m:SetAttribute(key,nil)
  s[key]=nil
 end)
end
local function bind(player,m,f,profile)
 if active[m] then return active[m] end
 local s={player=player,model=m,f=f,profile=profile,affected={},clones={}}
 active[m]=s
 s.died=f.humanoid.Died:Once(function() release(m) end)
 task.defer(aura,s)
 return s
end
function Z.Capture(_,m)
 local s=active[m]
 if not s then return nil end
 local saved={}
 for _,key in {"ZabuzaMist","ZabuzaHidden","ZabuzaDemon"} do
  if m:GetAttribute(key) and s[key] then saved[key]=s[key] end
 end
 return saved
end
function Z.Resume(p,f,saved)
 local s=bind(p,f.character,f,Progress.Get(p))
 for _,key in {"ZabuzaMist","ZabuzaHidden","ZabuzaDemon"} do
  if saved[key] then timedEffect(s,key,clock(),f.root.Position,saved[key]) end
 end
end
function Z.Reset()
 for m in active do release(m) end
 for t,list in slows do for key in list do slow(t,key,nil) end end
end
function Z.Ready(player:Player)
 local ready={}
 if player.Character then
  for id in D.Spells do ready[id]=player.Character:GetAttribute("Ready_"..id) or 0 end
 end
 return ready
end
local function wave(s,dir,amount)
 local m=s.model
 local start=s.f.root.Position
 local at=clock()
 local tick=0
 local budget={}
 while tick<38 and current(s) do
  local n=math.min(38-tick,math.floor((clock()-at)/.04)-tick)
  if n<1 then task.wait(.035);continue end
  local p=start+dir*studs(100+25*tick)
  tick+=n
  for _,t in Field.near(m,p,studs(400)) do
   local count=math.min(n,35-(budget[t] or 0))
   if count>0 and Damage.Apply(m,t.Humanoid,amount*count/35,"Pure")>0 then
    budget[t]=(budget[t] or 0)+count
    Push.Step(m,t,dir,20*count)
   end
  end
 end
end
local function cast(s,id,rank,target,point,dir,duration)
 local m,f=s.model,s.f
 local token=s.at
 local function valid()
  return current(s) and s.at==token and f.logic.mode~="Stunned" and not (f.sleep and f.sleep.active) and not m:GetAttribute("SoulHeld")
 end
 local function waitUntil(t)
  while clock()<t do
   if not valid() then return false end
   task.wait(math.min(.06,t-clock()))
  end
  return valid()
 end
 local stats=Stats.GetForModel(s.model)
 if id=="ZabuzaPrison" then
  local victim=Fighters.GetOrCreate(target)
  if not victim then return end
  local elapsed=0
  while elapsed<duration do
   if not valid() or not Damage.CanDamage(m,target) or Reach.distance(target,victim.root.Position-f.root.Position)>studs(135)
    or not Targets.Visible(m,target,f.root.Position,victim.root.Position) then return end
   Fighters.StunSpell(victim,.21)
   local dt=math.min(.125,duration-elapsed)
   elapsed+=dt
   if not waitUntil(token+elapsed) or not Damage.CanDamage(m,target) then return end
   Damage.Apply(m,victim.humanoid,D.PrisonDps[rank]*dt,"Spell")
  end
  return
 end
 if not waitUntil(token+duration) then return end
 if id=="ZabuzaClones" then
  for old in s.clones do old:Destroy() end
  s.clones={}
  s.batch=token
  local function alive() return current(s) and s.batch==token end
  task.spawn(function()
   for i=1,rank do
    task.wait(.1)
    if not alive() then return end
    local copy=Field.summon(m,"ZabuzaClone",i,nil,10,.3 * AttackRules.cloneAttack(10 * stats.AttackDamageMultiplier + 4, stats),stats.Agility,alive)
    if copy then
     s.clones[copy]=true
     copy.Destroying:Once(function() s.clones[copy]=nil end)
     fx(m,"Splash",copy:GetPivot().Position,.48)
    end
   end
  end)
 elseif id=="ZabuzaDragon" then
  local power=D.dragon(rank,stats.Strength,onWater(f.root.Position))
  task.delay(.71,function()
   if not current(s) then return end
   fx(m,"Splash",point,.7)
   for _,t in Field.near(m,point,studs(350)) do
    if Damage.Apply(m,t.Humanoid,power,"Pure")>0 then
     local key={}
     slow(t,key,.5,1)
     task.delay(4,function() slow(t,key,nil) end)
    end
   end
  end)
 elseif id=="ZabuzaWave" then
  task.spawn(wave,s,dir,D.wave(rank,stats.Strength))
 elseif id=="ZabuzaMist" then
  timedEffect(s,"ZabuzaMist",token,point,clock()+15+rank*5)
 elseif id=="ZabuzaVanish" and m:GetAttribute("ZabuzaMist") then
  timedEffect(s,"ZabuzaHidden",token,point,clock()+20)
 elseif id=="ZabuzaDemon" then
  timedEffect(s,"ZabuzaDemon",token,point,clock()+20)
 end
end
function Z.TryCast(player:Player?,id:string,now:number,target:any,bot:any?)
 if bot and (player or not table.find(bot.spec.spells,id) or not bot.model:GetAttribute("TrainingBotId")) then return false,"Unavailable" end
 local m=if bot then bot.model else player.Character
 local spell=D.Spells[id]
 local profile=if bot then bot.profile else Progress.Get(player)
 local session=if bot then bot else Resource.Get(player)
 if not spell or not m or m:GetAttribute("HeroId")~="Zabuza" or not profile or not session then return false,"Unavailable" end
 local rank=profile.Learned[spell.line] or 0
 if rank<1 or (id=="ZabuzaWave" and rank<3) then return false,"Unlearned" end
 local f=Fighters.GetOrCreate(m)
 if not f or not Fighters.CanStartAbility(f) or (f.castLockUntil or 0)>now or m:GetAttribute("ZabuzaCast") then return false,"Busy" end
 if id=="ZabuzaMist" and m:GetAttribute("ZabuzaMist") then return false,"Unavailable" end
 if id=="ZabuzaVanish" and (not m:GetAttribute("ZabuzaMist") or m:GetAttribute("ZabuzaHidden")) then return false,"Unavailable" end
 local free=not bot and Run:IsStudio() and player:GetAttribute("DeveloperNoCooldown")==true
 if not free and (m:GetAttribute("Ready_"..id) or 0)>now then return false,"Cooldown" end
 local cost=D.cost(id,rank)
 cost=GearPrice.price(m,id,cost)
 if session.pool.mana<cost then return false,"Mana" end
 local pos=f.root.Position
 local point=pos
 if spell.target=="Enemy" then
  if typeof(target)~="Instance" or not target:IsA("Model") or not target:IsDescendantOf(workspace) then return false,"Target" end
  local k=target:GetAttribute("EntityKind")
  local root=target:FindFirstChild("HumanoidRootPart")
  if (k~="Hero" and k~="Minion" and k~="Summon") or not root or target:FindFirstChildOfClass("ForceField")
   or not Damage.CanDamage(m,target) or not Targets.Visible(m,target,pos,root.Position) then return false,"Target" end
  point=root.Position
 elseif spell.target=="Point" then
  if typeof(target)~="Vector3" then return false,"Target" end
  point=target
 end
 if not (Reach.distance(if spell.target=="Enemy" then target else nil,point-pos)<=studs(spell.range)) then return false,"Range" end
 local delta=(point-pos)*Vector3.new(1,0,1)
 if id=="ZabuzaWave" and delta.Magnitude<.05 then return false,"Target" end
 local s=bind(player,m,f,profile)
 reveal(m)
 if delta.Magnitude>.05 then f.root.CFrame=CFrame.lookAt(pos,pos+delta) end
 if not Resource.Pay(session,cost,bot) then return false,"Mana" end
 local duration=if id=="ZabuzaPrison" then 2.5+rank*.5 else spell.duration
 s.lock=now+duration;s.at=now
 Fighters.LockCast(f,s.lock)
 m:SetAttribute("CooldownStart_"..id,now)
 m:SetAttribute("Ready_"..id,if free then now else now+cooldown(m,now,D.cooldown(id,rank)))
 if Artifact.cast(m,id,cost,now,if spell.target=="Enemy" then target else nil) then return true,"Accepted" end
 m:SetAttribute("ZabuzaCastAt",now);m:SetAttribute("ZabuzaCast",id)
 fx(m,id,point,duration,if spell.target=="Enemy" then target else nil)
 task.spawn(function()
  local ok,err=pcall(cast,s,id,rank,target,point,f.root.CFrame.LookVector,duration)
  if active[m]==s and s.at==now then finish(s) end
  if not ok then warn("Zabuza",id,err) end
 end)
 return true,"Accepted"
end
local function hit(f,target,dealt)
 local m=f.character
 local player=Players:GetPlayerFromCharacter(m)
 local profile=if player then Progress.Get(player) else Stats.BotProfile(m)
 if not profile then return end
 local rank=profile.Learned.ZabuzaSword or 0
 local pos=target:GetPivot().Position
 if m:GetAttribute("ZabuzaHidden") then
  reveal(m)
  local hp=target:FindFirstChildOfClass("Humanoid")
  if hp and hp.Health>0 then
   local amount=D.ambush(profile.Learned.ZabuzaMist,rank,Stats.GetForModel(m).Strength,(hp.Health+dealt)/hp.MaxHealth)
   Damage.Apply(m,hp,amount,"Pure")
  end
  fx(m,"Ambush",pos,.4)
 end
 if rank>0 then
  for _,other in Field.near(m,pos,studs(140)) do
   if other~=target then Damage.Apply(m,other.Humanoid,dealt*D.Cleave[rank],"Physical") end
  end
 end
end
function Z.Start()
 Combat.SetHeroHandlers("Zabuza",function() return false end,function(f) return not f.character:GetAttribute("ZabuzaCast") end,hit)
 Damage.RegisterIncoming("Zabuza",function(m,amount,kind)
  if kind=="Attack" and m:GetAttribute("ZabuzaMist") and math.random()<.3 then return 0 end
  return amount
 end)
 local function watch(p) p.CharacterRemoving:Connect(release) end
 Players.PlayerAdded:Connect(watch)
 for _,p in Players:GetPlayers() do watch(p) end
 -- A player who has not cast a spell yet can still acquire the water passive.
 task.spawn(function()
  while task.wait(1) do
   for _,p in Players:GetPlayers() do
    local m=p.Character
    if m and not active[m] and m:GetAttribute("HeroId")=="Zabuza" and Damage.CanAct(m) then
     local profile=Progress.Get(p)
     local f=Fighters.GetOrCreate(m)
     if f and profile and (profile.Learned.ZabuzaDragon or 0)>0 then bind(p,m,f,profile) end
    end
   end
  end
 end)
end
return Z
