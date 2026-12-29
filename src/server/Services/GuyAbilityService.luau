--!nonstrict
local Artifact=require(script.Parent.EquipmentEffects)
local GearPrice=require(game.ReplicatedStorage.Shared.Game.EquipmentRules)
local Shared=game.ReplicatedStorage.Shared
local Reach=require(Shared.Combat.AbilityReach)
local D=require(Shared.Abilities.GuyDefinitions)
local Units=require(Shared.Abilities.WorldUnits)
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
local Knockback=require(script.Parent.KnockbackService)
local Ningame=require(script.Parent.GuyNingame)
local Guy={Visual=Instance.new("BindableEvent")}
local generation=0
local combos=setmetatable({},{__mode="k"})
local passiveReady=setmetatable({},{__mode="k"})
local active=setmetatable({},{__mode="k"})
local function clock() return workspace:GetServerTimeNow() end
local function voice(model,clip)
 Guy.Visual:Fire({kind="HeroCastAudio",character=model,clip=clip})
end
local function effect(model,id,point,gate,target,duration)
 Guy.Visual:Fire({kind="Guy",character=model,id=id,origin=model:GetPivot().Position,point=point,gate=gate,
  cast=model:GetAttribute("GuyCast"),at=clock(),start=model:GetAttribute("GuyCastAt"),
  target=target,duration=duration,step=model:GetAttribute("GuyComboStep")})
end
local function cancelVisual(model,start)
 if model:GetAttribute("GuyCastAt")==start then model:SetAttribute("GuyCast",nil) end
end
local function slow(model,factor,seconds)
 local finish=clock()+seconds
 if (model:GetAttribute("GuySlowUntil") or 0)>clock() and (model:GetAttribute("GuySlowFactor") or 1)<factor then return end
 model:SetAttribute("GuySlowFactor",factor)
 model:SetAttribute("GuySlowUntil",finish)
 Fighters.RefreshWalkSpeed(model)
 task.delay(seconds,function()
  if model.Parent and model:GetAttribute("GuySlowUntil")==finish then
   model:SetAttribute("GuySlowUntil",nil);model:SetAttribute("GuySlowFactor",nil)
   Fighters.RefreshWalkSpeed(model)
  end
 end)
end
local function costHP(hp,n)
 if hp.Health>0 then hp.Health=math.max(0,hp.Health-n) end
end
local function clearGate(m)
 combos[m]=nil
 m:SetAttribute("GuyComboStep",nil)
 m:SetAttribute("GuyGate",nil);m:SetAttribute("GuyGateUntil",nil)
 m:SetAttribute("GuyAdvanceUntil",nil);m:SetAttribute("GuySteps",nil)
 Stats.SetAttributeLayer(m,"GuyGate",nil)
 Stats.SetLayer(m,"GuyGate",nil)
end
local function clear(m)
 local connection=active[m]
 if not connection then return end
 active[m]=nil;passiveReady[m]=nil;connection:Disconnect()
 clearGate(m)
 m:SetAttribute("GuyFlurryUntil",nil);m:SetAttribute("GuyNunchakuBonus",nil)
 m:SetAttribute("GuyCast",nil);m:SetAttribute("GuyBusyUntil",nil)

end
function Guy.Reset()
 generation+=1
 for m in active do clear(m) end
end
function Guy.Ready(player:Player)
 local ready={}
 local model=player.Character
 if model then
  for id in D.Spells do ready[id]=model:GetAttribute("Ready_"..id) or 0 end
 end
 return ready
end
local function openGate(f,session,gate,current,saved)
 local m,hp=f.character,f.humanoid
 local now=clock()
 local finish=if saved then saved.finish else now+D.Seconds[gate]
 m:SetAttribute("GuyGate",gate);m:SetAttribute("GuyGateUntil",finish)
 m:SetAttribute("GuyAdvanceUntil",if saved then saved.advance else now+(if gate==1 then 8 else 5))
 local bonus=(gate-1)*10
 Stats.SetAttributeLayer(m,"GuyGate",{strength=bonus,agility=bonus,speedMultiplier=if gate>=7 then 522/275 else 1.1+.05*gate})
 if gate>=4 then Stats.SetLayer(m,"GuyGate",{health=0,armor=0,attack=40,speed=0}) end
 if saved then
  m:SetAttribute("GuySteps",saved.steps)
 elseif gate==3 then hp.Health=math.min(hp.MaxHealth,hp.Health+.25*hp.MaxHealth*require(Shared.Game.EquipmentRules).healing(m,now))
 elseif gate==5 then session.pool.mana=session.pool.maximum;session.nextPublish=0
 elseif gate==6 then
  local damage=150+1.5*Stats.Get(Players:GetPlayerFromCharacter(m)).Strength
  for _,enemy in Field.near(m,f.root.Position,Units.toStuds(400)) do
   Field.hit(m,enemy,damage,.35,true)
   Knockback.Apply(f.root,enemy.HumanoidRootPart,f.profile,46,14)
  end
 elseif gate==8 then hp.Health=hp.MaxHealth end
 task.delay(math.max(0,finish-now),function()
  if m:GetAttribute("GuyGateUntil")~=finish or not current() then return end
  clearGate(m)
  if gate>=4 then slow(m,.6,6) end
  if gate<3 then return end
  if gate==8 then
   costHP(hp,hp.MaxHealth*.04)
   if hp.Health<=0 then return end
   Fighters.StunSpell(f,1)
   for _,fraction in {.30,.03,.03,.04,.04,.04,.04,.04,.04} do
    task.wait(1)
    if not current() then return end
    costHP(hp,hp.MaxHealth*fraction)
   end
  else
   local fractions={0,0,.03,.03,.04,.008,.01}
   costHP(hp,hp.MaxHealth*fractions[gate])
  end
 end)
end
local function nunchaku(m,start,bonus,finish,current)
 m:SetAttribute("GuyNunchakuStart",start)
 m:SetAttribute("GuyNunchakuBonus",bonus)
 m:SetAttribute("GuyNunchakuUntil",finish)
 Stats.RecalculateModel(m)
 task.delay(math.max(0,finish-clock()),function()
  if current() and m:GetAttribute("GuyNunchakuStart")==start then
   m:SetAttribute("GuyNunchakuBonus",nil)
   m:SetAttribute("GuyNunchakuUntil",nil)
   Stats.RecalculateModel(m)
  end
 end)
end
function Guy.Capture(_,m)
 return {gate=m:GetAttribute("GuyGate"),finish=m:GetAttribute("GuyGateUntil"),advance=m:GetAttribute("GuyAdvanceUntil"),
  steps=m:GetAttribute("GuySteps"),start=m:GetAttribute("GuyNunchakuStart"),bonus=m:GetAttribute("GuyNunchakuBonus"),
  untilAt=m:GetAttribute("GuyNunchakuUntil"),passive=passiveReady[m]}
end
function Guy.Resume(p,f,saved)
 local m=f.character
 local epoch=generation
 local function current() return generation==epoch and p.Character==m and Damage.CanAct(m) end
 active[m]=f.humanoid.Died:Once(function() clear(m) end)
 passiveReady[m]=saved.passive
 if saved.gate and saved.finish>clock() then openGate(f,Resource.Get(p),saved.gate,current,saved) end
 if saved.bonus and saved.untilAt and saved.untilAt>clock() then nunchaku(m,saved.start,saved.bonus,saved.untilAt,current) end
end
local function valid(m,enemy)
 local kind=enemy:GetAttribute("EntityKind")
 return (kind=="Hero" or kind=="Minion" or kind=="Summon") and enemy:FindFirstChild("HumanoidRootPart")
  and not enemy:FindFirstChildOfClass("ForceField") and Damage.CanDamage(m,enemy)
end
local function dash(f,goal,duration,height,allowed)
 local root=f.root
 local start=root.Position
 local delta=(goal-start)*Vector3.new(1,0,1)
 if delta.Magnitude<.1 then return true end
 local params=RaycastParams.new()
 params.FilterDescendantsInstances={f.character};params.RespectCanCollide=true
 params.CollisionGroup=root.CollisionGroup
 local t=0
 while t<1 do
  t=math.min(1,t+Run.Heartbeat:Wait()/duration)
  if not allowed() or root.Anchored then return false end
  local p=start:Lerp(goal,t)+Vector3.yAxis*(4*height*t*(1-t))
  local step=p-root.Position
  if step.Magnitude>.01 and workspace:Blockcast(root.CFrame,Vector3.new(1.6,2,1.5),step,params) then return false end
  root.AssemblyLinearVelocity=Vector3.zero
  root.CFrame=CFrame.lookAt(p,p+delta)
 end
 return true
end
function Guy.TryCast(player:Player?,id:string,now:number,target:any,bot:any?)
 if bot and (player or not table.find(bot.spec.spells,id) or not bot.model:GetAttribute("TrainingBotId")) then return false,"Unavailable" end
 local m=if bot then bot.model else player.Character
 local profile=if bot then bot.profile else Progress.Get(player)
 local session=if bot then bot else Resource.Get(player)
 local spell=D.Spells[id]
 if not m or m:GetAttribute("HeroId")~="Guy" or not profile or not session or not spell then return false,"Unavailable" end
 local f=Fighters.GetOrCreate(m)
 if not f or not Fighters.CanStartAbility(f) or (f.castLockUntil or 0)>now then return false,"Busy" end
 local rank=profile.Learned[spell.line] or 0
 local gate=m:GetAttribute("GuyGate") or 0
 local steps=m:GetAttribute("GuySteps") or 0
 if rank<1 or not D.available(id,gate,profile.Learned.GuyGate or 0,steps) then return false,"Unlearned" end
 local fast=id=="GuySix"
 if fast then id="GuyGate" end
 local advance=id=="GuyGate" and gate>0
 if advance and now>(m:GetAttribute("GuyAdvanceUntil") or 0) then return false,"Unavailable" end
 local free=not bot and Run:IsStudio() and player:GetAttribute("DeveloperNoCooldown")==true
 if not free and not advance and (m:GetAttribute("Ready_"..id) or 0)>now then return false,"Cooldown" end
 local mana=D.cost(id,rank)
 mana=GearPrice.price(m,id,mana)
 if session.pool.mana<mana then return false,"Mana" end
 local origin=f.root.Position
 local range=Units.toStuds(D.range(id,rank))
 local radius=Units.toStuds(spell.radius)
 local point=origin
 local enemy=nil
 if spell.target=="Enemy" then
  if typeof(target)~="Instance" or not target:IsA("Model") or not valid(m,target) then return false,"Target" end
  enemy=target;point=target.HumanoidRootPart.Position
  if not (Reach.distance(enemy,point-origin)<=range) or not Targets.Visible(m,enemy,origin,point) then return false,"Range" end
 elseif spell.target=="Point" then
  if typeof(target)~="Vector3" or not ((target-origin).Magnitude<=range) then return false,"Range" end
  local params=RaycastParams.new();params.FilterDescendantsInstances={m};params.RespectCanCollide=true
  local floor=workspace:Raycast(target+Vector3.yAxis*2,-Vector3.yAxis*6,params)
  if not floor or floor.Normal.Y<.55 or not Targets.Visible(m,m,origin,floor.Position+Vector3.yAxis*2) then return false,"Ground" end
  point=floor.Position+Vector3.yAxis*(f.humanoid.HipHeight+f.root.Size.Y*.5)
 end
 local life,epoch=m:GetAttribute("LifeId"),generation
 local enemyLife=enemy and enemy:GetAttribute("LifeId")
 local function current()
  return epoch==generation and (not player or player.Character==m) and life==m:GetAttribute("LifeId") and Damage.CanAct(m)
 end
 local function allowed()
  return current() and f.logic.mode~="Stunned" and not m:GetAttribute("SoulHeld") and (not enemy or
   (enemy:GetAttribute("LifeId")==enemyLife and valid(m,enemy) and Targets.Visible(m,enemy,f.root.Position,enemy.HumanoidRootPart.Position)))
 end
 if not active[m] then active[m]=f.humanoid.Died:Once(function() clear(m) end) end
 if not Resource.Pay(session,mana,bot) then return false,"Mana" end
 if not advance then
  local cd=if id=="GuyNingame" and rank>=6 then 150 else spell.cd
  m:SetAttribute("Ready_"..id,if free then now else now+cooldown(m,now,cd))
 end
 if Artifact.cast(m,id,mana,now,enemy) then return true,"Accepted" end
 local facing=(point-origin)*Vector3.new(1,0,1)
 if facing.Magnitude>.05 then f.root.CFrame=CFrame.lookAt(origin,origin+facing) end
 Fighters.LockCast(f,now+spell.duration)
 m:SetAttribute("GuyCast",id);m:SetAttribute("GuyCastAt",now);m:SetAttribute("GuyBusyUntil",now+spell.duration)
 if id=="GuyGate" then
  gate=if fast then 6 else gate+1
  if fast then
   f.humanoid.Health=math.min(f.humanoid.MaxHealth,f.humanoid.Health+.25*f.humanoid.MaxHealth*require(Shared.Game.EquipmentRules).healing(m,now))
   session.pool.mana=session.pool.maximum
  end
  openGate(f,session,gate,current)
 elseif id=="GuySekizo" then
  local chain=combos[m]
  local same=chain and chain.target==enemy and chain.life==enemyLife
  local spent=steps+1
  steps=if same then chain.count+1 else 1
  m:SetAttribute("GuySteps",spent)
  m:SetAttribute("GuyComboStep",steps)
  combos[m]=nil -- An interrupted windup breaks the chain.
 end
 if id~="GuyJump" and id~="GuyUra" then voice(m,if id=="GuyGate" then "GuyGate"..gate elseif id=="GuySekizo" then "GuyStep"..steps else id) end
 effect(m,id,point,gate,enemy,if id=="GuyAsa" then 1.65 else nil)
 local strength=Stats.GetForModel(m).Strength
 local power,recoil=D.damage(id,strength,rank,steps)
 local hp=f.humanoid
 local function area(center,damage,stun,push,factor,seconds)
  for _,other in Field.near(m,center,radius) do
   local root=other.HumanoidRootPart
   if not Targets.Visible(m,other,center,root.Position) then continue end
   Field.hit(m,other,damage,stun,true)
   if push then Knockback.Apply(f.root,root,f.profile,push,12) end
   if factor then slow(other,factor,seconds) end
  end
 end
 if id=="GuyNunchaku" then
  nunchaku(m,now,.05+.05*rank,now+({15,16,17,18,20})[rank],current)
 elseif id=="GuyNingame" then
  task.delay(.45,function()
   if allowed() then Ningame.spawn(m,player,rank,current) end
  end)
 elseif id=="GuySenpu" or id=="GuyJump" then
  task.spawn(function()
   dash(f,point,if id=="GuyJump" then .3 else .42,if id=="GuyJump" then 6 else 3,allowed)
   if id=="GuySenpu" and allowed() then
    effect(m,"Impact",f.root.Position,gate)
    area(f.root.Position,power,.3,51,1-D.Senpu.slowPercent/100,D.Senpu.slowSeconds)
   end
  end)
 elseif id=="GuyTiger" then
  local wave=D.Tiger
  task.delay(wave.launch,function()
   if not allowed() then return end
   local hit,slowed={},{}
   local function sweep(center,size,expanding)
    for _,other in Field.near(m,center,Units.toStuds(size)) do
     local dest=other.HumanoidRootPart.Position
     local core=expanding and not slowed[other] and (dest-point).Magnitude<=Units.toStuds(wave.core)
     if hit[other] and not core then continue end
     if not Targets.Visible(m,other,center,dest) then continue end
     if not hit[other] then
      hit[other]=true
      Field.hit(m,other,power,.25,true)
     end
     if core then
      slowed[other]=true
      slow(other,.6,11)
     end
    end
   end
   local arrival=now+wave.launch+wave.flight
   while current() and clock()<arrival do
    sweep(origin:Lerp(point,math.clamp(1-(arrival-clock())/wave.flight,0,1)),wave.travelRadius,false)
    task.wait(.05)
   end
   if not current() then return end
   effect(m,"Impact",point,gate)
   while current() do
    local elapsed=clock()-arrival
    sweep(point,D.tigerRadius(elapsed),true)
    if elapsed>=wave.seconds then break end
    task.wait(.1)
   end
  end)
 elseif id=="GuySekizo" then
  task.delay(.22,function()
   if not allowed() or m:GetAttribute("GuyGate")~=8 or m:GetAttribute("GuyCastAt")~=now then return end
   local center=enemy.HumanoidRootPart.Position
   if Reach.distance(enemy,center-f.root.Position)>range then return end
   effect(m,"Impact",center,gate)
   local normal=D.damage("GuySekizo",strength,rank,1)
   for _,other in Field.near(m,center,radius) do
    if not Targets.Visible(m,other,center,other.HumanoidRootPart.Position) then continue end
    if other==enemy then
     if Damage.Apply(m,other:FindFirstChildOfClass("Humanoid"),power,"Pure")>0 then
      local victim=Fighters.GetOrCreate(other)
      if victim then Fighters.StunSpell(victim,1.5) end
      combos[m]={target=other,life=other:GetAttribute("LifeId"),count=steps}
      if steps==5 then slow(enemy,.1,5) end
     end
    else
     Field.hit(m,other,normal,1.5,true)
    end
   end
   costHP(hp,hp.MaxHealth*.1)
  end)
 elseif id=="GuyNight" then
  for _,other in Field.near(m,origin,Units.toStuds(300)) do slow(other,.7,2) end
  task.delay(2,function()
   if not allowed() then return end
   local endPoint=enemy.HumanoidRootPart.Position
   local delta=endPoint-f.root.Position
   if Reach.distance(enemy,delta)>range+4 then return end
   local gap=Reach.standoff(enemy,delta.Magnitude,3)
   local goal=if delta.Magnitude>gap then endPoint-delta.Unit*gap else f.root.Position
   effect(m,"Dragon",endPoint,gate)
   dash(f,goal,.4,1,allowed)
   if not allowed() then return end
   effect(m,"Impact",f.root.Position,gate)
   area(f.root.Position,power,.5,58,.1,5)
   costHP(hp,hp.MaxHealth*.3)
  end)
 elseif id=="GuyAsa" then
  task.spawn(function()
   for i=1,D.Barrage.hits do
    task.wait(math.max(0,now+i*D.Barrage.interval-clock()))
    if not allowed() then cancelVisual(m,now);return end
    if (enemy.HumanoidRootPart.Position-f.root.Position).Magnitude>radius then cancelVisual(m,now);return end
    area(f.root.Position,power,.12)
   end
   costHP(hp,recoil)
  end)
 elseif id=="GuyOmote" or id=="GuyUra" then
  task.spawn(function()
   local delta=point-origin
   local gap=Reach.standoff(enemy,delta.Magnitude,3)
   if delta.Magnitude>gap then dash(f,point-delta.Unit*gap,.22,1,allowed) end
   if not allowed() or Reach.distance(enemy,enemy.HumanoidRootPart.Position-f.root.Position)>7 then return end
   local victim=Fighters.GetOrCreate(enemy)
   if not victim then return end
   -- GetOrCreate may perform the initial Life.Register. No yield since allowed().
   -- Bind the remaining combo to that life, never to a later respawn.
   enemyLife=enemy:GetAttribute("LifeId")
   Fighters.StunSpell(victim,spell.duration-.15)
   local flight=spell.duration-.4
   effect(m,"Launch",victim.root.Position,gate,enemy,flight)
   if id=="GuyUra" then
    -- Trig_Ura_Renge_Actions plays urg.mp3 just before switching from clip 10 to 33.
    task.delay(flight*(1.65/2.2),function()
     if allowed() and m:GetAttribute("GuyCastAt")==now then voice(m,id) end
    end)
   end
   Knockback.Apply(f.root,victim.root,f.profile,0,42)
   task.wait(flight)
   if not allowed() or Reach.distance(enemy,victim.root.Position-f.root.Position)>10 then return end
   Field.hit(m,enemy,power,.25,true,true)
   effect(m,"Impact",victim.root.Position,gate,enemy)
   if id=="GuyUra" then slow(enemy,.6,6);slow(m,.6,6) end
   costHP(hp,recoil)
  end)
 end
 return true,"Accepted"
end
function Guy.Start()
 Ningame.start()
 Combat.SetHeroHandlers("Guy",function() return false end,
 function(f) return (f.character:GetAttribute("GuyBusyUntil") or 0)<=clock() end,
 function(f,target)
  local m=f.character
  local player=Players:GetPlayerFromCharacter(m)
  local p=if player then Progress.Get(player) else Stats.BotProfile(m)
  local now=clock()
  if not p or not valid(m,target) or (passiveReady[m] or 0)>now then return end
  local rank=p.Learned.GuyTaijutsu or 0
  local nunchaku=if m:GetAttribute("GuyNunchakuBonus") then p.Learned.GuyNunchaku or 0 else 0
  local proc=D.passive(math.random(100),rank,nunchaku)
  passiveReady[m]=now+.4
  if proc=="Taijutsu" then
   Field.hit(m,target,Stats.GetForModel(m).Strength+rank*math.random(1,2)*5,0,true)
  elseif proc=="Flurry" then
   passiveReady[m]=now+2.4
   voice(m,"GuyFlurry")
   m:SetAttribute("GuyFlurryUntil",now+2)
  end
 end)
 local function releasePlayer(p: Player) if p.Character then clear(p.Character) end end
 -- Give the match its snapshot before removing player-owned state.
 Players.PlayerRemoving:Connect(function(player) task.defer(releasePlayer, player) end)
end
return Guy
