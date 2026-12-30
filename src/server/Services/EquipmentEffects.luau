--!strict
local Balance = require(game:GetService("ReplicatedStorage").Shared.Config.BalanceConfig)
local Players = game:GetService("Players")
local Progress = require(script.Parent.HeroProgressionService)
local Items = require(game.ReplicatedStorage.Shared.Config.ItemConfig).Items
local Rules = require(game.ReplicatedStorage.Shared.Game.ProgressionRules)
local Effects = {}
local Gear=require(game.ReplicatedStorage.Shared.Game.EquipmentRules)
type State = {
 life:any, round:any, paid:number, strikes:number, last:Model?, lastLife:any, at:number,
 hits:{number}, receivers:{[Model]:number}, casts:number, pending:boolean, amplified:boolean, untilAt:number,
 shield:number, ward:number, refresh:number, gloves:number
}
local states:{[Model]:State}=setmetatable({}, {__mode="k"}) :: any
local function state(m:Model):State
 local s=states[m]
 local life,round=m:GetAttribute("LifeId"),m:GetAttribute("RoundId")
 if not s or s.life~=life or s.round~=round then
  local fresh:State={life=life,round=round,paid=0,strikes=0,at=0,hits={},receivers=setmetatable({},{__mode="k"}) :: any,
   casts=0,pending=false,amplified=false,untilAt=0,shield=0,ward=0,refresh=0,gloves=0}
  states[m]=fresh
  return fresh
 end
 return s
end
local restore: (Player,Model,number)->boolean=function() return false end
-- Only CombatLifeService's server-wide life numbers cross a disconnect.
-- Casts and references to the old rig or its targets stay out of the ticket.
export type Memory = {
 paid:number, casts:number, shield:number, ward:number, refresh:number, hits:{number},
 gloves:number, at:number, strikes:number, lastLife:number?, receivers:{[number]:number},
}
function Effects.capture(model:Model):Memory?
 local s=states[model]
 if not s or s.life~=model:GetAttribute("LifeId") or s.round~=model:GetAttribute("RoundId") then return nil end
 local now=workspace:GetServerTimeNow()
 local receivers:{[number]:number}={}
 for target,deadline in s.receivers do
  if deadline<=now then continue end
  local life=target:GetAttribute("LifeId")
  if typeof(life)=="number" then receivers[life]=deadline end
 end
 local lastLife=if s.last and typeof(s.lastLife)=="number" then s.lastLife else nil
 return {paid=s.paid,casts=s.casts,shield=s.shield,ward=s.ward,refresh=s.refresh,hits=table.clone(s.hits),
  gloves=s.gloves,at=s.at,strikes=s.strikes,lastLife=lastLife,receivers=receivers}
end
function Effects.resume(model:Model,saved:Memory,fighters:{read [Model]:{read humanoid:Humanoid}})
 local s=state(model)
 s.paid,s.casts,s.shield,s.ward,s.refresh=saved.paid,saved.casts,saved.shield,saved.ward,saved.refresh
 s.hits=table.clone(saved.hits)
 local now=workspace:GetServerTimeNow()
 local gloves=if saved.at+3>now then saved.gloves else 0
 -- Resolve once against the combat registry, including training bots. Never
 -- carry a chain or a per-target cooldown over to the enemy's next life.
 local hasReceivers = next(saved.receivers) ~= nil
 if (saved.lastLife and (gloves>0 or saved.strikes>0)) or hasReceivers then
  for target,fighter in fighters do
   if fighter.humanoid.Health<=0 or target:GetAttribute("EntityKind")~="Hero" or target:GetAttribute("RoundId")~=s.round then continue end
   local life=target:GetAttribute("LifeId")
   if typeof(life)~="number" then continue end
   if life==saved.lastLife then
    s.last,s.lastLife,s.at=target,life,saved.at
    s.gloves,s.strikes=gloves,saved.strikes
   end
   local deadline=saved.receivers[life]
   if deadline and deadline>now then s.receivers[target]=deadline end
  end
 end
 model:SetAttribute("RikudoShield",s.shield)
 model:SetAttribute("HermitShield",s.ward)
 model:SetAttribute("Circulation",s.paid)
 model:SetAttribute("IndraCount",s.casts)
end
function Effects.bindRestore(callback:(Player,Model,number)->boolean)
 restore=callback
end
function Effects.restore(model:Model,amount:number):boolean
 if model:GetAttribute("TrainingBotId") then
  model:SetAttribute("Mana",math.min((model:GetAttribute("MaxMana") or 0)::number,((model:GetAttribute("Mana") or 0)::number)+amount))
  return true
 end
 local player=Players:GetPlayerFromCharacter(model)
 return player~=nil and restore(player,model,amount)
end
local function combat(m:Model,now:number)
 if m:GetAttribute("EntityKind")=="Hero" and ((m:GetAttribute("ItemCombatUntil") or 0)::number)<now+5.8 then
  m:SetAttribute("ItemCombatUntil",now+6)
 end
end

-- Training heroes share equipment and cooldowns but have no Player or HUD folder.
local botProfile: (Model)->Rules.Profile? = function() return nil end
function Effects.bindBotProfile(read: (Model)->Rules.Profile?)
 botProfile=read
end
local function owner(model: Model, id: string): (Rules.Profile?, Player?)
 local player = Players:GetPlayerFromCharacter(model)
 local profile = if player then Progress.Get(player) else botProfile(model)
 if not profile or not profile.Owned[id] then return nil, nil end
 return profile, player
end

-- ReadyAt belongs to the round profile and survives selling, buying again and respawn.
function Effects.startCooldown(model: Model, id: string, now: number): boolean
 local profile, player = owner(model, id)
 if not profile or (profile.ReadyAt[id] or 0) > now then return false end
 local cooldown = assert(Items[id].ActiveCooldown or Items[id].PassiveCooldown)
 profile.ReadyAt[id] = now + cooldown
 profile.RefundUntil[id] = 0
 local folder = if player then Progress.GetFolder(player) else nil
 if folder then
  folder:SetAttribute("Ready_"..id, now + cooldown)
  folder:SetAttribute("RefundUntil_"..id, 0)
 end
 return true
end

function Effects.silence(m:Model,now:number,duration:number)
 m:SetAttribute("ItemSilenceUntil",math.max((m:GetAttribute("ItemSilenceUntil") or 0)::number,now+duration))
end
local toggles:{[string]:boolean}={
 MadaraEye=true,ItachiEye=true,NejiEye=true,Sharingan=true,Mangekyo=true,SasukeModeOff=true,SusanooEnd=true,ObitoEye=true,ObitoMangekyo=true,ObitoPhase=true,
 ObitoDimension=true,KakashiSharingan=true,KakashiMangekyo=true,SusanooBones=true,SusanooRibs=true,
 MadaraSusanoo=true,PerfectSusanoo=true,CompleteSusanoo=true,Susanoo=true,ItachiRibs=true,ItachiSusanoo=true,
 GuyGate=true,SageMode=true,MeditationCast=true,ZabuzaDemon=true,KCM=true,Kurama=true,CellRecovery=true
}
local reflectSleep:{[string]:boolean}={MadaraIllusion=true,ObitoIllusion=true,KakashiGenjutsu=true,SasukeGenjutsu=true,ItachiBind=true}
-- Fighter state consumes equipment effects. Bind the two reverse callbacks
-- once so that a reflected illusion never needs to load a hero's combat graph.
local refreshSpeed: (Model)->()
local reflect: (Model,number)->()
function Effects.bindCombat(refresh: (Model)->(), illusion: (Model,number)->())
 refreshSpeed, reflect = refresh, illusion
end
function Effects.block(m:Model,victim:any,id:string,now:number):boolean
 if typeof(victim)~="Instance" then return false end
 local target = victim :: Instance
 if target:IsA("Model") and target~=m and target:GetAttribute("EntityKind")=="Hero"
  and target:GetAttribute("TeamId")~=m:GetAttribute("TeamId") and Effects.startCooldown(target,"Yata",now) then
  combat(m,now);combat(target,now)
  if reflectSleep[id] then reflect(m,now) end
  return true
 end
 return false
end
-- Called only after the server validates the target and commits the cost and cooldown.
function Effects.cast(m:Model,id:string,paid:number,now:number,victim:any):boolean
 local s=state(m)
 if paid>0 and not toggles[id] and owner(m,"EnergyCloak") then
  local refund
  s.paid,refund=Gear.third(s.paid)
  if refund then Effects.restore(m,math.min(180,paid)) end
  m:SetAttribute("Circulation",s.paid)
 end
 if Effects.block(m,victim,id,now) then return true end
 if not toggles[id] and paid>0 then combat(m,now) end
 if not toggles[id] and owner(m,"Indra") then
  -- Count damaging casts on first contact, never once per victim or DoT tick.
  s.pending=true;s.amplified=false;s.untilAt=now+6
 end
 return false
end
function Effects.spellFactor(m:Model,now:number):number
 local s=states[m]
 if not s or s.untilAt<now or not owner(m,"Indra") then return 1 end
 if s.pending then
  s.pending=false
  s.casts,s.amplified=Gear.third(s.casts)
  m:SetAttribute("IndraCount",s.casts)
 end
 return if s.amplified then 1.25 else 1
end
function Effects.tempo(m:Model,hp:Humanoid,base:number,now:number):number
 local s=states[m]
 local stacks=if s and s.at+3>now and s.gloves>0 and owner(m,"GateGloves") then s.gloves else 0
 local rage=if hp.Health<hp.MaxHealth*.35 and owner(m,"FoxFang") then 20 else 0
 local boost=if ((m:GetAttribute("AsuraUntil") or 0)::number)>now then 30 else 0
 return math.min(95,base+8*stacks+rage+boost)
end
function Effects.drain(m:Model,hp:Humanoid,base:number,now:number):number
 if ((m:GetAttribute("AsuraUntil") or 0)::number)>now then return 50 end
 return math.min(30,base+(if hp.Health<hp.MaxHealth*.35 and owner(m,"FoxFang") then 10 else 0))
end
function Effects.contact(m:Model,t:Model,attack:boolean,spell:boolean,now:number)
 combat(m,now);combat(t,now)
 if m:GetAttribute("EntityKind")~="Hero" then return end
 local hero=t:GetAttribute("EntityKind")=="Hero"
 if attack then
  local s=state(m)
  if (m:GetAttribute("BlinkStrikeUntil") or 0)::number>now then
   m:SetAttribute("BlinkStrikeUntil",nil)
   local deadline=now+2
   t:SetAttribute("BlinkSlowUntil",deadline)
   refreshSpeed(t)
   task.delay(2,function()
    if t.Parent and t:GetAttribute("BlinkSlowUntil")==deadline then refreshSpeed(t) end
   end)
  end
  if not hero then s.last=nil;s.strikes=0;s.gloves=0;return end
  if s.last~=t or s.lastLife~=t:GetAttribute("LifeId") then s.gloves=0;s.strikes=0 end
  if now>s.at+3 then s.gloves=0 end
  s.last=t;s.lastLife=t:GetAttribute("LifeId");s.at=now
  if owner(m,"GateGloves") then s.gloves=math.min(5,s.gloves+1) end
  local mute=owner(m,"MuteClaws")
  if not mute then s.strikes=0
  elseif (mute.ReadyAt.MuteClaws or 0)<=now then
   s.strikes+=1
   if s.strikes>=3 and Effects.startCooldown(m,"MuteClaws",now) then
    s.strikes=0;Effects.silence(t,now,1.5)
   end
  end
  if Effects.startCooldown(m,"LeechBlade",now) then Effects.restore(m,40) end
 elseif spell and hero and owner(m,"BlackReceiver") then
  local s=state(m)
  if (s.receivers[t] or 0)<=now then
   s.receivers[t]=now+15
   t:SetAttribute("ReceiverUntil",now+4)
  end
 end
end
function Effects.absorb(m:Model,damage:number,magic:boolean,attack:boolean,now:number):number
 if damage<=0 then return damage end
 local s=state(m)
 if attack and owner(m,"GeneralArmor") then
  if ((m:GetAttribute("GeneralUntil") or 0)::number)>now then damage*=.7
  else
   local hits=s.hits
   while #hits>0 and (hits[1]<now-3 or #hits>=5) do table.remove(hits,1) end
   table.insert(hits,now)
   if #hits==5 and Effects.startCooldown(m,"GeneralArmor",now) then
    table.clear(hits);m:SetAttribute("GeneralUntil",now+4)
   end
  end
 end
 if magic and owner(m,"HermitCloak") then
  if now>=s.refresh then s.ward=250;s.refresh=now+20 end
  damage,s.ward=Gear.shield(damage,s.ward)
  m:SetAttribute("HermitShield",s.ward)
 end
 if s.shield>0 and owner(m,"RikudoArmor") then
  damage,s.shield=Gear.shield(damage,s.shield)
  m:SetAttribute("RikudoShield",s.shield)
 end
 if damage==0 then combat(m,now) end
 return damage
end
function Effects.threshold(m:Model,hp:Humanoid,before:number,now:number)
 if hp.Health<=0 or hp.Health>=hp.MaxHealth*.3 or before<hp.MaxHealth*.3 then return end
 if Effects.startCooldown(m,"RikudoArmor",now) then
  state(m).shield=600;m:SetAttribute("RikudoShield",600)
  Effects.restore(m,250)
 end
end
function Effects.control(model: Model)
 local now = workspace:GetServerTimeNow()
 if Effects.startCooldown(model, "ReturnKnot", now) then
  model:SetAttribute("ReturnKnotUntil", now + 2)
 end
end

-- Keep at most two distinct recent attackers, keyed by the current victim body.
type Crowd = {last: Model, at: number, otherAt: number}
local crowds: {[Model]: Crowd} = setmetatable({}, {__mode="k"}) :: any
local function surrounded(target: Model, attacker: Model, now: number): boolean
 local recent=crowds[target]
 if not recent then
  crowds[target]={last=attacker,at=now,otherAt=-math.huge}
  return false
 end
 if recent.last~=attacker then
  recent.otherAt=recent.at
  recent.last=attacker
 end
 recent.at=now
 return now-recent.otherAt<Balance.CrowdWindow
end

function Effects.defend(attacker: Model, target: Model, amount: number, kind: string?, now: number): number
 if kind == "Attack" and ((target:GetAttribute("RiverShellUntil") or 0) :: number) > now
  and (attacker:GetAttribute("EntityKind") == "Summon" or attacker:GetAttribute("EntityKind") == "Clone")
  and owner(target, "RiverShell") then
  amount *= 1-Balance.ShellBlock
 end
 if kind~="Pure" and target:GetAttribute("EntityKind")=="Hero" then
  -- Only the strongest active ward applies.
  if ((target:GetAttribute("BarrierUntil") or 0) :: number)>now then amount*=.55
  elseif ((target:GetAttribute("ClayUntil") or 0) :: number)>now then amount*=.75
  elseif ((target:GetAttribute("BannerUntil") or 0) :: number)>now then amount*=.78 end
 end
 local source=attacker:GetAttribute("EntityKind")
 if kind=="Attack" and amount>0 and (source=="Hero" or source=="Summon") and target:GetAttribute("EntityKind")=="Hero"
  and owner(target,"SamuraiArmor") and surrounded(target,attacker,now) then
  amount*=1-Balance.CrowdBlock
 end
 if kind~="Pure" and target:GetAttribute("EntityKind")=="Summon" and target:GetAttribute("SummonOwner") then
  if kind=="Area" then amount*=1+Balance.AreaBonus end
  if source=="Hero" and owner(attacker,"SuppressionSeal") then amount*=1+Balance.SuppressionBonus end
 end
 if kind ~= "Pure" and attacker:GetAttribute("EntityKind") == "Hero"
  and ((target:GetAttribute("ReturnKnotUntil") or 0) :: number) > now and owner(target, "ReturnKnot") then
  amount *= .8
 end
 return amount
end

type Mark = {target: Model, life: any, victimLife: any, round: any, expires: number, receipt: number?}
local marks: {[Model]: Mark} = setmetatable({}, {__mode="k"}) :: any

function Effects.techniqueHit(source: Model, target: Model, now: number)
 if target:GetAttribute("EntityKind") ~= "Hero" then return end
 local profile = owner(source, "SparkTanto")
 if profile and (profile.ReadyAt.SparkTanto or 0) <= now then
  marks[source] = {target=target, life=source:GetAttribute("LifeId"), victimLife=target:GetAttribute("LifeId"),
   round=source:GetAttribute("RoundId"), expires=now+3, receipt=profile.RefundUntil.SparkTanto}
 end
end

function Effects.empowered(source: Model, target: Model, now: number): boolean
 local mark = marks[source]
 if not mark or mark.target ~= target or mark.expires <= now or mark.life ~= source:GetAttribute("LifeId")
  or mark.victimLife ~= target:GetAttribute("LifeId") or mark.round ~= source:GetAttribute("RoundId") then return false end
 local profile = owner(source, "SparkTanto")
 return profile ~= nil and profile.RefundUntil.SparkTanto == mark.receipt and (profile.ReadyAt.SparkTanto or 0) <= now
end

function Effects.consumeStrike(source: Model, now: number)
 marks[source] = nil
 Effects.startCooldown(source, "SparkTanto", now)
end
-- A loose artifact keeps its own cooldowns. Strike chains and personal buffs
-- belong to the wearer and cannot be banked across swaps.
function Effects.detachArena(m:Model,id:string):any
 local s=states[m]
 states[m]=nil
 marks[m]=nil
 for _,key in {"Circulation","IndraCount","GeneralUntil","RikudoShield","HermitShield",
  "AsuraUntil","BlinkStrikeUntil","ReturnKnotUntil","RiverShellUntil","ByakugoUntil",
  "MirrorUntil","BarrierUntil","TempestUntil","EclipseUntil"} do m:SetAttribute(key,nil) end
 local shell=m:FindFirstChild("RiverShell")
 if shell and shell:IsA("Highlight") then shell:Destroy() end
 if s and id=="HermitCloak" then return {ward=s.ward,refresh=s.refresh} end
 if s and id=="BlackReceiver" then return {receivers=s.receivers} end
 return nil
end
function Effects.attachArena(m:Model,memory:any)
 if not memory then return end
 local s=state(m)
 if memory.receivers then s.receivers=memory.receivers end
 if memory.refresh then s.refresh=memory.refresh;s.ward=memory.ward end
end
return Effects
