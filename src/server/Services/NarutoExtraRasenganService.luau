--!strict
local Arena=require(game:GetService("ReplicatedStorage").Shared.Game.ArenaRules)
local Shared=game.ReplicatedStorage.Shared
local Rules=require(Shared.Abilities.NarutoExtraRasenganRules)
local Units=require(Shared.Abilities.WorldUnits)
local Reach=require(Shared.Combat.AbilityReach)
local Structures=require(Shared.Game.StructureRules)
local Fighters=require(script.Parent.FighterStateService)
local Damage=require(script.Parent.DamageService)
type Hooks={session:(Player)->any,spend:(Player,number)->boolean,busy:(Player)->boolean,cancelCharge:(Player)->(),strength:(Player)->number,kcmRank:(Player)->number,kcmGrant:((Player)->number?)?}
type Record={ready:{[string]:number},busyUntil:number,character:Model?}
type Cast={id:number,kind:string,player:Player,source:Model,target:Model,session:any,life:number,round:number,kcmId:any,at:number,tick:number,position:Vector3,direction:Vector3,released:boolean,burstAt:number?,pulse:number,strength:number}
type Upgrade={source:Model,session:any,cast:any}
local hooks:Hooks?=nil
local records:{[Player]:Record}={};local casts:{Cast}={};local upgrades:{[Player]:Upgrade}={}
local slows:{[Model]:number}={};local serial=0
local S={Visual=Instance.new("BindableEvent")}
local function record(p:Player):Record
 local r=records[p];if r then return r end
 local created:Record={ready={},busyUntil=0,character=nil};records[p]=created;return created
end
local function setBusy(p:Player,r:Record,untilAt:number)
 if r.character and r.character~=p.Character then r.character:SetAttribute("NarutoExtraPreparingUntil",nil) end
 r.character=p.Character;r.busyUntil=untilAt
 if r.character then r.character:SetAttribute("NarutoExtraPreparingUntil",if untilAt>0 then untilAt else nil) end
end
local function event(c:Cast,kind:string,at:number)
 S.Visual:Fire({kind=kind,id=c.id,source=c.source,target=c.target,position=c.position,direction=c.direction,at=at,ability=c.kind})
end
local function clearUpgrade(p:Player)
 local u=upgrades[p];if not u then return end
 u.source:SetAttribute("RasenshurikenEnlarged",nil);u.source:SetAttribute("RasenshurikenUpgradeBase",nil);upgrades[p]=nil
end
local function valid(c:Cast):boolean
 local h=hooks;if not h then return false end
 local s=h.session(c.player)
 if h.kcmGrant and h.kcmGrant(c.player)~=c.kcmId then return false end
 return c.player.Character==c.source and s==c.session and s.life==c.life and s.q.round==c.round and Damage.CanAct(c.source)
  and h.kcmRank(c.player)>=1 and h.kcmRank(c.player)<=2 and c.source:GetAttribute("KcmCastId")==c.kcmId
end
local function enemy(source:Model,value:any,range:number):Fighters.Fighter?
 if typeof(value)~="Instance" then return nil end
 local m=value :: Instance;if not m:IsA("Model") or Structures.isStructure(m:GetAttribute("EntityKind")) or not Damage.CanDamage(source,m) then return nil end
 local victim=Fighters.Get(m);local owner=Fighters.Get(source)
 if not victim or not owner then return nil end
 local delta=victim.root.Position-owner.root.Position
 if not Rules.finite(delta.Magnitude) or Reach.distance(m,delta)>Units.toStuds(range) then return nil end
 return victim
end
local function push(victim:Fighters.Fighter,step:Vector3)
 local root:BasePart=victim.root
 if root.Anchored or step.Magnitude<.001 then return end
 local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude;params.RespectCanCollide=true
 local excluded:{Instance}={};for m in Fighters.GetAll() do table.insert(excluded,m) end;params.FilterDescendantsInstances=excluded
 local collision=workspace:Blockcast(root.CFrame,root.Size,step,params)
 root.CFrame+=if collision then step.Unit*math.max(0,collision.Distance-.02) else step
end
function S.Start(value:Hooks) hooks=value end
function S.IsAbility(id:string):boolean return Rules.isAbility(id) end
function S.Ready(p:Player):{[string]:number} return record(p).ready end
function S.Busy(p:Player):boolean return workspace:GetServerTimeNow()<record(p).busyUntil end
function S.TryCast(p:Player,id:string,_request:number,now:number,target:any):(boolean,string)
 local h=hooks;if not h or not Rules.isAbility(id) or not Rules.finite(now) then return false,"Unavailable" end
 local s=h.session(p);local source=p.Character
 if not s or not source or p:GetAttribute("HeroId")~="OrangeNinja" or not Damage.CanAct(source) then return false,"Unavailable" end
 local f=Fighters.Get(source);local r=record(p)
 if not f or now<r.busyUntil or h.busy(p) or not Fighters.CanStartAbility(f) then return false,"Busy" end
 local charge=s.q.active
 if not charge or not Rules.allowed(id,charge.variant,charge.phase,now,charge.readyAt,charge.expiresAt,h.kcmRank(p),charge.shurikenUpgradeBase~=nil) then return false,"Window" end
 if now<(r.ready[id] or 0) then return false,"Cooldown" end
 if id=="RasenshurikenEnlarge" then
  if not h.spend(p,Rules.EnlargeCost) then return false,"Mana" end
  charge.shurikenUpgradeBase=Rules.upgradeBase(s.sageTechniquesReady==true)
  s.shurikenSnapshot=h.strength(p)
  source:SetAttribute("RasenshurikenEnlarged",true);source:SetAttribute("RasenshurikenUpgradeBase",charge.shurikenUpgradeBase)
  upgrades[p]={source=source,session=s,cast=charge};setBusy(p,r,now+.5)
  Fighters.LockCast(f,now+.5)
  S.Visual:Fire({kind="ExtraRasenganEnlarge",source=source,at=now,expiresAt=charge.expiresAt,base=charge.shurikenUpgradeBase})
  return true,"Accepted"
 end
 local config=if id=="MiniRasenshuriken" then Rules.Mini else Rules.Aim
 if h.kcmGrant and h.kcmGrant(p)==nil then return false,"Window" end
 local victim=enemy(source,target,config.Range);if not victim then return false,"Target" end
 if #casts>=32 then return false,"Busy" end
 if not h.spend(p,config.Cost) then return false,"Mana" end
 r.ready[id]=now+Arena.cooldown(source,config.Cooldown);source:SetAttribute("Ready_"..id,r.ready[id])
 if require(script.Parent.EquipmentEffects).block(source,victim.character,id,now) then return true,"Accepted" end
 serial+=1
 local c:Cast={id=serial,kind=id,player=p,source=source,target=victim.character,session=s,life=s.life,round=s.q.round,kcmId=source:GetAttribute("KcmCastId"),
  at=now,tick=0,position=f.root.Position,direction=f.root.CFrame.LookVector,released=false,burstAt=nil,pulse=0,strength=h.strength(p)}
 setBusy(p,r,now+(if id=="MiniRasenshuriken" then Rules.Mini.Preparation else Rules.Aim.Duration))
 if id=="PlanetaryRasenganAim" then
  h.cancelCharge(p);Fighters.StunSpell(victim,Rules.Aim.Stun);Fighters.LeaseNetworkOwnership(victim,now+Rules.Aim.Duration)
  c.position=victim.root.Position;local delta=(victim.root.Position-f.root.Position)*Vector3.new(1,0,1)
  if delta.Magnitude>.001 then c.direction=delta.Unit end
 else Fighters.LockCast(f,r.busyUntil) end
 table.insert(casts,c);event(c,"ExtraRasenganStart",now)
 return true,"Accepted"
end
function S.Update(now:number)
 local h=hooks;if not h then return end
 for p,r in records do
  local model=r.character
  if model and (model~=p.Character or not Damage.CanAct(model) or now>=r.busyUntil) then
   model:SetAttribute("NarutoExtraPreparingUntil",nil);r.busyUntil=0;r.character=nil
  end
 end
 for p,u in upgrades do
  local s=h.session(p)
  if p.Character~=u.source or s~=u.session or not s or s.q.active~=u.cast or now>=u.cast.expiresAt or not Damage.CanAct(u.source) then clearUpgrade(p) end
 end
 for i=#casts,1,-1 do
  local c=casts[i]
  if not valid(c) then event(c,"ExtraRasenganEnd",now);table.remove(casts,i);continue end
  if c.kind=="PlanetaryRasenganAim" then
   local victim=enemy(c.source,c.target,100000)
   if not victim then event(c,"ExtraRasenganEnd",now);table.remove(casts,i);continue end
   while c.tick<math.floor(Rules.Aim.Duration/Rules.Aim.Step) and c.at+(c.tick+1)*Rules.Aim.Step<=now do
    c.tick+=1;local owner=Fighters.Get(c.source)
    if owner then local delta=(victim.root.Position-owner.root.Position)*Vector3.new(1,0,1);if delta.Magnitude>.001 then c.direction=delta.Unit end end
    push(victim,c.direction*Units.toStuds(Rules.Aim.Push));c.position=victim.root.Position
   end
   if now>=c.at+Rules.Aim.Duration then Damage.Apply(c.source,victim.humanoid,Rules.aimDamage(h.strength(c.player)));event(c,"ExtraRasenganImpact",now);table.remove(casts,i) end
  else
   local release=c.at+Rules.Mini.Preparation
   if now<release then continue end
   if not c.released then
    local victim=enemy(c.source,c.target,100000);local owner=Fighters.Get(c.source)
    if not victim or not owner then event(c,"ExtraRasenganEnd",now);table.remove(casts,i);continue end
    local delta=(victim.root.Position-owner.root.Position)*Vector3.new(1,0,1);c.direction=if delta.Magnitude>.001 then delta.Unit else owner.root.CFrame.LookVector
    local side=Vector3.new(-c.direction.Z,0,c.direction.X)
    c.position=owner.root.Position+(c.direction*math.cos(math.rad(30))+side*math.sin(math.rad(30)))*Units.toStuds(50)
    c.released=true;event(c,"ExtraRasenganRelease",release)
   end
   while not c.burstAt and c.tick<Rules.travelSteps() and release+(c.tick+1)*Rules.Mini.Step<=now do
    c.tick+=1;local hit=false
    for model,v in Fighters.GetAll() do
     if not Structures.isStructure(model:GetAttribute("EntityKind")) and Damage.CanDamage(c.source,model)
      and Reach.distance(model,(v.root.Position-c.position)*Vector3.new(1,0,1))<=Units.toStuds(Rules.Mini.Contact) then hit=true;break end
    end
    -- The map sets FoundTarget on contact, then starts its damage timer on the next movement callback.
    if hit then local burstAt=release+(c.tick+1)*Rules.Mini.Step;c.burstAt=burstAt;c.strength=h.strength(c.player);event(c,"ExtraRasenganBurst",burstAt)
    else c.position+=c.direction*Units.toStuds(Rules.Mini.Speed*Rules.Mini.Step) end
   end
   local burst=c.burstAt
   if burst then
    while c.pulse<20 and burst+(c.pulse+1)*Rules.Mini.Interval<=now do
     c.pulse+=1;local at=burst+c.pulse*Rules.Mini.Interval
     for model,v in Fighters.GetAll() do
      if not Structures.isStructure(model:GetAttribute("EntityKind")) and Damage.CanDamage(c.source,model) and ((v.root.Position-c.position)*Vector3.new(1,0,1)).Magnitude<=Units.toStuds(Rules.Mini.Radius) then
       Damage.Apply(c.source,v.humanoid,Rules.miniPulse(c.strength))
       slows[model]=math.max(slows[model] or 0,at+Rules.Mini.SlowLinger);model:SetAttribute("MiniRasenshurikenSlowUntil",slows[model]);Fighters.SetWalkSpeed(model,Fighters.GetWalkSpeed(model))
      end
     end
    end
    if now>=burst+Rules.Mini.Duration then event(c,"ExtraRasenganEnd",now);table.remove(casts,i) end
   elseif c.tick>=Rules.travelSteps() then event(c,"ExtraRasenganEnd",now);table.remove(casts,i) end
  end
 end
 for model,untilAt in slows do
  local hp=model:FindFirstChildOfClass("Humanoid")
  if now>=untilAt or not model.Parent or not hp or hp.Health<=0 then model:SetAttribute("MiniRasenshurikenSlowUntil",nil);Fighters.SetWalkSpeed(model,Fighters.GetWalkSpeed(model));slows[model]=nil end
 end
end
function S.Remove(p:Player)
 clearUpgrade(p);local r=records[p];if r and r.character then r.character:SetAttribute("NarutoExtraPreparingUntil",nil) end;records[p]=nil
 for i=#casts,1,-1 do if casts[i].player==p then event(casts[i],"ExtraRasenganEnd",workspace:GetServerTimeNow());table.remove(casts,i) end end
end
function S.Reset()
 for p in upgrades do clearUpgrade(p) end
 for _,c in casts do event(c,"ExtraRasenganEnd",workspace:GetServerTimeNow()) end;table.clear(casts)
 for _,r in records do if r.character then r.character:SetAttribute("NarutoExtraPreparingUntil",nil) end end;table.clear(records)
 for model in slows do model:SetAttribute("MiniRasenshurikenSlowUntil",nil);Fighters.SetWalkSpeed(model,Fighters.GetWalkSpeed(model)) end;table.clear(slows)
end
function S.ResetCooldowns(p:Player)
 local r=records[p]
 if r then table.clear(r.ready) end
end
return S
