--!nonstrict
local Identity = require(game:GetService("ReplicatedStorage").Shared.Game.CloneIdentity)
local Artifact=require(script.Parent.EquipmentEffects)
local GearPrice=require(game.ReplicatedStorage.Shared.Game.EquipmentRules)
local Shared=game.ReplicatedStorage.Shared
local Reach=require(Shared.Combat.AbilityReach)
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local D=require(Shared.Abilities.ItachiDefinitions)
local Kit=require(Shared.Abilities.SimpleAbilityKit)
local Learning=require(Shared.Abilities.HeroAbilityProgression)
local FireRules=require(Shared.Abilities.SasukeFireRules)
local cooldown=require(Shared.Config.JungleConfig).cooldown
local Damage=require(script.Parent.DamageService)
local Fighters=require(script.Parent.FighterStateService)
local Progress=require(script.Parent.HeroProgressionService)
local Stats=require(script.Parent.CharacterStatsService)
local Resource=require(script.Parent.NarutoAbilityService)
local Combat=require(script.Parent.CombatService)
local Field=require(script.Parent.KakashiField)
local Targets=require(script.Parent.AbilityTargetService)
local Fire=require(script.Parent.SasukeFireService)
local Summons=require(script.Parent.ItachiSummons)
local Illusions=require(script.Parent.ItachiIllusions)
local I={Visual=Instance.new("BindableEvent")}
local sessions={}
local function clock() return workspace:GetServerTimeNow() end
local function form(s,n)
 if (s.form==2)~=(n==2) then
  Fighters.SetAttackProfile(s.f,if n==2 then "ItachiSusanoo" else "Itachi")
 end
 s.form=n
 if n>0 then s.model:SetAttribute("SusanooFormAt",clock()) end
 s.model:SetAttribute("ItachiForm",n)
 s.formEnd=if n==2 then clock()+30 else nil
end
local function eye(s,on)
 local m=s.model
 m:SetAttribute("ItachiEye",on)
 m:SetAttribute("ItachiMS",on and (s.profile.Learned.ItachiEye or 0)>=3)
 if on then s.drain=clock()+1 else
  form(s,0)
  if s.blackArea then s.blackArea.controlUntil=0 end
  m:SetAttribute("AmaterasuControlUntil",nil)
 end
end
local function release(m)
 local s=sessions[m]
 if not s then return end
 sessions[m]=nil
 s.died:Disconnect()
 eye(s,false)
 Fire.Cancel(s,clock())
 Summons.reset(s);Illusions.reset(s)
end
function I.Reset() for m in sessions do release(m) end end
function I.Ready(p:Player)
 local ready={}
 if p.Character then
  for id in D.Spells do ready[id]=p.Character:GetAttribute("Ready_"..D.key(id)) or 0 end
 end
 return ready
end
local function session(p,m,f,profile)
 local s=sessions[m]
 if s then s.profile=profile;return s end
 s={player=p,model=m,profile=profile,f=f,form=0,pendingUntil=0,round=m:GetAttribute("RoundId"),life=m:GetAttribute("LifeId")}
 sessions[m]=s
 s.current=function()
  return sessions[m]==s and p.Character==m and m.Parent and f.humanoid.Health>0 and m:GetAttribute("LifeId")==s.life and m:GetAttribute("RoundId")==s.round
 end
 s.fx=function(id,point,target,duration,source)
  I.Visual:Fire({kind="Itachi",id=id,character=source or m,point=point,target=target,duration=duration,at=clock()})
 end
 s.cooldown=function(id)
  local key=D.key(id)
  local now=clock()
  local free=Run:IsStudio() and p:GetAttribute("DeveloperNoCooldown")==true
  m:SetAttribute("Ready_"..key,if free then now else now+cooldown(m,now,D.Spells[id].cd))
 end
 s.died=f.humanoid.Died:Once(function() release(m) end)
 return s
end
function I.Capture(_,m)
 local s=sessions[m]
 if not s then return nil end
 return {eye=m:GetAttribute("ItachiEye"),form=s.form,formEnd=s.formEnd,
  guard=s.guard,mirror=s.mirror,triggered=s.triggered}
end
function I.Resume(p,f,saved)
 local s=session(p,f.character,f,Progress.Get(p))
 s.guard,s.mirror,s.triggered=saved.guard,saved.mirror,saved.triggered
 if not saved.eye then return end
 eye(s,true)
 if saved.form>0 and (not saved.formEnd or saved.formEnd>clock()) then
  form(s,saved.form)
  s.formEnd=saved.formEnd
 end
end
local function incoming(m,amount,kind,attacker)
 local s=sessions[m]
 if not s then return amount end
 local now=clock()
 if (s.guard or 0)>now and kind~="Pure" then return 0 end
 if (s.mirror or 0)>now and attacker~=m and kind~="Reflected" and kind~="Amaterasu" and kind~="Pure"
  and (attacker:GetPivot().Position-s.f.root.Position).Magnitude<=125 and Damage.CanDamage(m,attacker) then
  if not s.triggered then s.triggered=true;s.mirror=now+4;s.fx("MirrorReturn",m:GetPivot().Position,attacker,.42) end
  local h=attacker:FindFirstChildOfClass("Humanoid")
  if h then
   task.defer(function()
    if s.current() and h.Parent then Damage.Apply(m,h,amount,"Reflected") end
   end)
   return 0
  end
 end
 if s.form>0 and kind~="Pure" then
  local resource=Resource.Get(s.player)
  local cost=amount*.2
  if not resource or resource.pool.mana<math.max(20,cost) then form(s,0);return amount end
  resource.pool.mana-=cost;resource.nextPublish=0
  return amount*(1-D.block(amount,s.profile.Level,s.form))
 end
 return amount
end
local function contact(f,target)
 local s=sessions[f.character]
 if not s or not s.model:GetAttribute("ItachiEye") then return end
 local agi=Stats.Get(s.player).Agility
 if s.form>0 then Field.hit(s.model,target,agi*(if s.form==2 then .5 else .2),0)
 else Field.eyeStrike(s.model,f.root,target,agi,s.profile.Learned.ItachiEye or 1) end
end
local function startCast(s,id,duration)
 local m=s.model
 m:SetAttribute("ItachiCast",id);m:SetAttribute("ItachiDuration",duration);m:SetAttribute("ItachiCastAt",clock())
end
local function perform(s,id,rank,t,point,now)
 local stats=Stats.Get(s.player)
 local agi=stats.Agility
 local spell=D.Spells[id]
 local m=s.model
 local f=s.f
 local origin=f.root.Position
 local delta=(point-origin)*Vector3.new(1,0,1)
 if delta.Magnitude>.05 then f.root.CFrame=CFrame.lookAt(origin,origin+delta) end
 local duration=D.castDuration(id)
 -- One cue for the accepted cast, never per projectile, re-aim or damage tick.
 if not (id=="ItachiEye" and m:GetAttribute("ItachiEye") or id=="ItachiRibs" and s.form>0) then
  I.Visual:Fire({kind="HeroCastAudio",character=m,clip=id})
 end
 startCast(s,id,duration)
 s.busy=now+(if id=="ItachiSeal" then .7 else .28)
 if id=="ItachiEye" then
  eye(s,not m:GetAttribute("ItachiEye"))
  return -- The eye attribute drives the same iris flash on manual and automatic opening.
 elseif id=="ItachiWater" then Summons.water(s,rank,stats)
 elseif id=="ItachiCrow" then Summons.crow(s,point,rank,s.profile.Learned.ItachiGen or 0,stats)
 elseif id=="ItachiMirror" then s.mirror=now+8;s.triggered=false;duration=8
 elseif spell.target=="Enemy" then
  if id=="ItachiLoop" then
   m:SetAttribute("ItachiBlindUntil",now+spell.cd);form(s,0)
   if s.blackArea then s.blackArea.controlUntil=0;m:SetAttribute("AmaterasuControlUntil",nil) end
  end
  Illusions.cast(s,id,t,stats.Intelligence)
  return
 elseif id=="ItachiJump" then
  local backwards=-f.root.CFrame.LookVector*7
  local params=RaycastParams.new();params.FilterDescendantsInstances={m};params.RespectCanCollide=true
  if not workspace:Blockcast(f.root.CFrame,f.root.Size*.7,backwards,params) and workspace:Raycast(origin+backwards,-Vector3.yAxis*7,params) then
   f.root.AssemblyLinearVelocity=backwards*4+Vector3.yAxis*13
  end
  task.delay(.23,function()
   if s.current() and f.logic.mode~="Stunned" then Fire.Fan(s,point,rank,agi,clock()) end
  end)
 elseif spell.line=="ItachiFire" then
  Fire.Cast(s,if id=="ItachiPhoenix" then "PhoenixFlowers" else "SasukeFireball",point,rank,agi,now,id=="ItachiBlackFire")
  if id=="ItachiBlackFire" then s.cooldown("ItachiFire") end
  return
 elseif id=="ItachiFlame" then Fire.Area(s,point,150/16,FireRules.blackDamage(agi),now,false,true,10,460)
 elseif id=="ItachiExtinguish" then Fire.Extinguish(point,25)
 elseif id=="ItachiRibs" then form(s,if s.form==1 then 0 else 1)
 elseif id=="ItachiSusanoo" then form(s,2)
 elseif id=="ItachiYata" then s.guard=now+3;Fighters.LockCast(f,s.guard)
 elseif id=="ItachiYasaka" then
  task.delay(.6,function()
   if not s.current() or s.form==0 then return end
   for _,v in Field.near(m,point,25) do Field.hit(m,v,350+2*agi,0,false,true,true) end
   s.fx("YasakaHit",point,nil,.55)
  end)
 end
 s.fx(id,point,nil,duration)
end
function I.TryCast(player:Player,id:string,now:number,target:any)
 local m=player.Character
 local spell=D.Spells[id]
 local profile=Progress.Get(player)
 local resource=Resource.Get(player)
 if not m or not spell or not profile or not resource or m:GetAttribute("HeroId")~="Itachi" or not Damage.CanAct(m) then return false,"Unavailable" end
 local rank=profile.Learned[spell.line] or 0
 local eyeRank=profile.Learned.ItachiEye or 0
 if rank<1 or eyeRank<spell.eye or not Learning.unlocked("Itachi",id,profile.Level) then return false,"Unlearned" end
 local f=Fighters.GetOrCreate(m)
 if not f or not Fighters.CanStartAbility(f) or (f.castLockUntil or 0)>now then return false,"Busy" end
 local s=session(player,m,f,profile)
 if id=="ItachiWater" and s.detonate then s.detonate();return true,"Accepted" end
 local gate=D.gate(id,m,now)
 if gate then return false,gate end
 if (s.busy or 0)>now or s.fire then return false,"Busy" end
 local origin=f.root.Position
 local point=origin
 if spell.target=="Enemy" then
  if typeof(target)~="Instance" or not target:IsA("Model") or Identity.targetKind(target)~="Hero" then return false,"Выберите вражеского героя" end
  if not target:FindFirstChild("HumanoidRootPart") then return false,"Target" end
  if target:FindFirstChildOfClass("ForceField") then return false,"Цель защищена силовым полем" end
  if not Damage.CanDamage(m,target) then return false,"Target" end
  if not Illusions.available(target,id) then return false,"Цель уже удерживается другой техникой" end
  point=target.HumanoidRootPart.Position
  if not Targets.Visible(m,target,origin,point) then return false,"Препятствие закрывает цель" end
 elseif spell.target=="Point" then
  if typeof(target)~="Vector3" then return false,"Target" end
  point=target
 end
 if not (Reach.distance(if spell.target=="Enemy" then target else nil,point-origin)<=spell.range/16) then return false,"Range" end
 if id=="ItachiFlame" and s.blackArea and now<s.blackArea.controlUntil and Fire.Steer(s,point,now) then return true,"Accepted" end
 local opening=Kit.eyeActivation("Itachi",id,eyeRank,m:GetAttribute("ItachiEye")==true)
 local free=Run:IsStudio() and player:GetAttribute("DeveloperNoCooldown")==true
 if not free and ((m:GetAttribute("Ready_"..D.key(id)) or 0)>now or (opening and (m:GetAttribute("Ready_"..opening.key) or 0)>now)) then return false,"Cooldown" end
 local price=D.cost(id,rank,m)+(if opening and not m:GetAttribute("Arena") then opening.mana else 0)
 price=GearPrice.price(m,id,price)
 if resource.pool.mana<price then return false,"Mana" end
 resource.pool.mana-=price;resource.nextPublish=0
 if opening then eye(s,true);s.cooldown(opening.key) end
 s.cooldown(id)
 if Artifact.cast(m,id,price,now,target) then return true,"Accepted" end
 perform(s,id,rank,target,point,now)
 return true,"Accepted"
end
local function update()
 local now=clock()
 for m,s in sessions do
  if not s.current() then release(m);continue end
  if s.fire then
   Fire.UpdateCast(s,now)
   if not s.fire then m:SetAttribute("ItachiDuration",0)
   elseif s.fire.black and now-s.fire.at>=3 then
    s.fire.black=false
    for n=1,3 do
     Fire.Area(s,s.fire.origin+s.fire.direction*14*n,12,FireRules.blackDamage(s.fire.agi),now,nil,nil,nil,nil,true)
    end
   end
  end
  if s.formEnd and now>=s.formEnd then form(s,0) end
  if m:GetAttribute("ItachiEye") and now>=s.drain then
   s.drain=now+1
   local profile=Progress.Get(s.player)
   local ms=profile and (profile.Learned.ItachiEye or 0)>=3
   m:SetAttribute("ItachiMS",ms)
   local pool=Resource.Get(s.player)
   local tax=(if m:GetAttribute("Arena") then 0 elseif ms then 12 else 10)+(if s.form>0 then 4 else 0)
   if not pool or pool.pool.mana<tax then eye(s,false)
   else pool.pool.mana-=tax;pool.nextPublish=0 end
  end
 end
end
function I.Start()
 Combat.SetHeroHandlers("Itachi",function() return false end,function(f)
  local s=sessions[f.character]
  return not s or (not s.fire and (s.busy or 0)<=clock())
 end,contact)
 Damage.RegisterIncoming("Itachi",incoming)
 Run.Heartbeat:Connect(update)
end
return I
