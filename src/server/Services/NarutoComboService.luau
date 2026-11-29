--!strict
local Shared=game.ReplicatedStorage.Shared
local R=require(Shared.Abilities.NarutoComboRules)
local B=require(Shared.Abilities.KuramaBombRules)
local D=require(Shared.Abilities.NarutoDefinitions)
local W=require(Shared.Abilities.CloneState).configure(D.Clones)
local Units=require(Shared.Abilities.WorldUnits)
local Structures=require(Shared.Game.StructureRules)
local Fighters=require(script.Parent.FighterStateService)
local Damage=require(script.Parent.DamageService)
local Teams=require(script.Parent.TeamService)
local Progress=require(script.Parent.HeroProgressionService)
local Clones=require(script.Parent.NarutoSummonService)
local Kurama=require(script.Parent.NarutoKuramaService)
local Kcm=require(script.Parent.NarutoKcmService)
local Hitboxes=require(script.Parent.HitboxService)
type Hooks={session:(Player)->any,spend:(Player,number)->boolean,busy:(Player)->boolean,
 strength:(Player)->number,kcmRank:(Player)->number,spendChakra:(Player,number)->boolean,chakra:(Player)->number}
type Cast={key:string,kind:string,owner:Player,model:Model,life:any,round:number,form:number?,kcm:number?,
 at:number,nextAt:number,position:Vector3,direction:Vector3,target:Vector3,phase:string,tick:number,empowered:boolean,
 pair:{Model},flight:B.Flight?,lockUntil:number,damage:number,strength:number}
type Head={key:string,model:Model,life:any,round:number,kcm:number,at:number,used:boolean}
local casts:{[Player]:Cast}={};local heads:{[Player]:Head}={}
local cooldowns:{[Player]:{round:number,head:number,last:number}}={}
local hooks:Hooks?=nil
local S={Visual=Instance.new("BindableEvent")}
local function epoch():number local m=Teams.GetState();return if m then m.roundId else 0 end
local function balance(p:Player):{round:number,head:number,last:number}
 local b=cooldowns[p];if not b or b.round~=epoch() then b={round=epoch(),head=0,last=0};cooldowns[p]=b end;return b
end
function S.IsAbility(id:string):boolean return id=="KuramaHead" or id=="KuramaHeadBomb" or id=="CloneShuriken" or id=="KuramaCloneCombo" end
function S.Ready(p:Player):{[string]:number}
 local b=balance(p);local h=hooks;local session=if h then h.session(p) else nil
 local clones=if session then session.clones.cooldownAt else 0
 return {KuramaHead=b.head,KuramaHeadBomb=0,CloneShuriken=clones,KuramaCloneCombo=clones}
end
function S.Busy(p:Player):boolean
 local c=casts[p];local head=heads[p];local now=workspace:GetServerTimeNow()
 return (c~=nil and now<c.lockUntil) or (head~=nil and now<head.at+R.HeadDuration)
end
local function emit(c:Cast,kind:string)
 S.Visual:Fire({kind=kind,key=c.key,caster=c.model,ability=c.kind,position=c.position,direction=c.direction,
  at=c.at,phase=c.phase,tick=c.tick,empowered=c.empowered,radius=Units.toStuds(if c.kind=="CloneShuriken" then R.helperRadius(c.tick) else R.pairRadius(c.tick))})
end
local function finish(p:Player)
 local c=casts[p];if not c then return end;casts[p]=nil
 local head=heads[p];local remaining=if head and head.model==c.model and head.at+R.HeadDuration>workspace:GetServerTimeNow() then head.at+R.HeadDuration else 0
 local f=Fighters.Get(c.model);if f and f.castLockUntil==c.lockUntil then Fighters.LockCast(f,remaining) end
 c.model:SetAttribute("NarutoComboPreparingUntil",if remaining>0 then remaining else nil);emit(c,"NarutoComboEnd")
end
local function removeHead(p:Player)
 local head=heads[p];if not head then return end;heads[p]=nil
 head.model:SetAttribute("KuramaHeadUntil",nil);head.model:SetAttribute("KuramaHeadBombUntil",nil);head.model:SetAttribute("KuramaHeadReadyUntil",nil)
 local f=Fighters.Get(head.model)
 if f and f.castLockUntil==head.at+R.HeadDuration then Fighters.LockCast(f,0) end
 if not casts[p] then head.model:SetAttribute("NarutoComboPreparingUntil",nil) end
 S.Visual:Fire({kind="KuramaHeadEnd",key=head.key})
end
local function valid(c:Cast):boolean
 return c.owner.Character==c.model and c.model:GetAttribute("LifeId")==c.life and epoch()==c.round and Damage.CanAct(c.model)
  and (c.form==nil or Kurama.ActiveCastId(c.owner)==c.form) and (c.kcm==nil or Kcm.RasenganGrant(c.owner)==c.kcm)
end
local function ground(model:Model,target:any,range:number):(Vector3?,Vector3?)
 if typeof(target)~="Vector3" or not Hitboxes.IsFiniteCFrame(CFrame.new(target)) then return nil,nil end
 local f=Fighters.Get(model);if not f or (target-f.root.Position).Magnitude>Units.toStuds(range) then return nil,nil end
 local delta=(target-f.root.Position)*Vector3.new(1,0,1);if delta.Magnitude<.01 then return nil,nil end
 local ignored:{Instance}={};for actor in Fighters.GetAll() do table.insert(ignored,actor) end
 local params=RaycastParams.new();params.FilterDescendantsInstances=ignored;params.RespectCanCollide=true
 if not workspace:Raycast(target+Vector3.new(0,12,0),Vector3.new(0,-36,0),params) then return nil,nil end
 return target,delta.Unit
end
local function candidate(c:Cast,model:Model,f:Fighters.Fighter,minHealth:boolean):boolean
 return not Structures.isStructure(model:GetAttribute("EntityKind")) and Damage.CanDamage(c.model,model)
  and (not minHealth or f.humanoid.MaxHealth>200)
end
local function move(model:Model,delta:Vector3)
 local f=Fighters.Get(model);if not f or delta.Magnitude<.001 then return end
 local ignored:{Instance}={};for actor in Fighters.GetAll() do table.insert(ignored,actor) end
 local params=RaycastParams.new();params.FilterDescendantsInstances=ignored;params.RespectCanCollide=true
 local hit=workspace:Blockcast(f.root.CFrame,f.root.Size,delta,params)
 model:PivotTo(model:GetPivot()+(if hit then delta.Unit*math.max(0,hit.Distance-.02) else delta))
 Fighters.LeaseNetworkOwnership(f,workspace:GetServerTimeNow()+.15)
end
function S.TryCast(p:Player,id:string,request:number,now:number,target:any):(boolean,string)
 local h=hooks;local model=p.Character;local f=if model then Fighters.Get(model) else nil
 if not h or not model or not f or p:GetAttribute("HeroId")~="OrangeNinja" or not Damage.CanAct(model) then return false,"Unavailable" end
 if request~=request or request%1~=0 or request<1 or request==math.huge or now~=now or math.abs(now)==math.huge then return false,"Malformed" end
 local b=balance(p);if request<=b.last then return false,"Replay" end;b.last=request
 if id=="KuramaHeadBomb" then
  local head=heads[p];local form=Kcm.RasenganGrant(p)
  if not head or head.model~=model or head.life~=model:GetAttribute("LifeId") or head.round~=epoch() or form~=head.kcm or h.kcmRank(p)~=2 then return false,"Form" end
  if not R.headBombReady(head.at,now,head.used) then return false,"Window" end
  if casts[p] or f.logic.mode~="Idle" or (f.sleep and f.sleep.active) then return false,"Busy" end
  local point,direction=ground(model,target,B.Range);if not point or not direction then return false,"Target" end
  if not h.spendChakra(p,R.HeadBombCost) then return false,"Chakra" end
  head.used=true;model:SetAttribute("KuramaHeadBombUntil",0);model:SetAttribute("KuramaHeadReadyUntil",0)
  f.root.CFrame=CFrame.lookAt(f.root.Position,f.root.Position+direction)
  local c:Cast={key=tostring(p.UserId)..":headbomb:"..request,kind=id,owner=p,model=model,life=model:GetAttribute("LifeId"),round=epoch(),form=nil,kcm=form,
   at=now,nextAt=now+B.Charge+B.Tick,position=f.root.Position+direction*Units.toStuds(B.Spawn),direction=direction,target=point,
   phase="Charging",tick=0,empowered=false,pair={},flight=B.new(),lockUntil=math.max(now+B.Charge,head.at+R.HeadDuration),damage=0,strength=h.strength(p)}
  casts[p]=c;Fighters.LockCast(f,c.lockUntil);model:SetAttribute("NarutoComboPreparingUntil",c.lockUntil);emit(c,"NarutoComboStart")
  return true,"Accepted"
 end
 if casts[p] or heads[p] or h.busy(p) or f.logic.mode~="Idle" or f.logic.nextAttackAt>now or f.root.Anchored or (f.sleep and f.sleep.active) then return false,"Busy" end
 if id=="KuramaHead" then
  if target~=nil then return false,"Malformed" end
  local form=Kcm.RasenganGrant(p);if h.kcmRank(p)~=2 or not form or Kurama.IsActive(p) then return false,"Form" end
  if now<b.head then return false,"Cooldown" end
  if not h.spendChakra(p,R.HeadCost) then return false,"Chakra" end
  b.head=now+R.HeadCooldown
  local head:Head={key=tostring(p.UserId)..":head:"..request,model=model,life=model:GetAttribute("LifeId"),round=epoch(),kcm=form,at=now,used=false}
  heads[p]=head;model:SetAttribute("KuramaHeadUntil",now+R.HeadDuration);model:SetAttribute("KuramaHeadBombUntil",now+R.HeadWindow)
  model:SetAttribute("KuramaHeadReadyUntil",now+R.HeadWindow)
  model:SetAttribute("Ready_KuramaHead",b.head);model:SetAttribute("NarutoComboPreparingUntil",now+R.HeadDuration)
  Fighters.LockCast(f,now+R.HeadDuration);S.Visual:Fire({kind="KuramaHeadStart",key=head.key,caster=model,at=now,untilAt=now+R.HeadDuration})
  return true,"Accepted"
 end
 if id~="CloneShuriken" and id~="KuramaCloneCombo" then return false,"Unsupported" end
 local profile=Progress.Get(p);local rank=if profile then profile.Learned.ShadowClones or 0 else 0
 if rank<1 or rank>4 then return false,"Unlearned" end
 local session=h.session(p);if not session then return false,"Unavailable" end
 local charge=session.q.active;local full=Kurama.ActiveCastId(p)
 if id=="CloneShuriken" then
  if not charge or not R.helperReady(charge.variant,charge.phase,session.sageTechniquesReady,full~=nil) or now>=charge.expiresAt then return false,"Form" end
 elseif not full then return false,"Form" end
 local point,direction=ground(model,target,R.CloneRange);if not point or not direction then return false,"Target" end
 local cost=R.CloneMana+(if id=="CloneShuriken" then R.HelperExtraMana else 0)
 if session.pool.mana<cost then return false,"Mana" end
 local selected:{Model}={}
 if full then
  for clone,r in Clones.GetAll() do
   if r.owner==p and r.form=="Kurama" and r.humanoid.Health>0 and r.clone.life==session.life and r.clone.round==epoch()
    and (r.root.Position-f.root.Position).Magnitude<=Units.toStuds(R.PairRange) then table.insert(selected,clone);if #selected==2 then break end end
  end
 end
 local burst,why=W.begin(session.clones,now,request,if full then 4 else D.Clones.Counts[rank],D.Clones.Cooldowns[rank])
 if not burst then return false,why end
 assert(h.spend(p,cost),"validated clone-combo debit")
 local c:Cast={key=tostring(p.UserId)..":"..id..":"..request,kind=id,owner=p,model=model,life=model:GetAttribute("LifeId"),round=epoch(),form=full,kcm=Kcm.RasenganGrant(p),
  at=now,nextAt=now+(if full then R.PairPrepare else R.HelperPrepare),position=f.root.Position+(if full then Vector3.zero else -f.root.CFrame.RightVector*Units.toStuds(150)),direction=direction,target=point,
  phase="Preparing",tick=0,empowered=full~=nil and #selected==2,pair=selected,flight=nil,lockUntil=if full then now+2.75 else now,damage=0,strength=h.strength(p)}
 c.damage=R.pairDamage(c.strength,c.empowered)
 if id=="CloneShuriken" then local delta=(point-c.position)*Vector3.new(1,0,1);if delta.Magnitude>.01 then c.direction=delta.Unit end end
 casts[p]=c
 if full then Fighters.LockCast(f,c.lockUntil);model:SetAttribute("NarutoComboPreparingUntil",c.lockUntil) end
 emit(c,"NarutoComboStart");return true,"Accepted"
end
function S.Update(now:number)
 local h=hooks;if not h then return end
 for p,head in heads do
  if p.Character~=head.model or head.life~=head.model:GetAttribute("LifeId") or epoch()~=head.round or not Damage.CanAct(head.model) or Kcm.RasenganGrant(p)~=head.kcm or now>=head.at+R.HeadDuration then removeHead(p) end
 end
 for p,c in casts do
  if not valid(c) or now>c.at+15 then finish(p);continue end
  if c.empowered and #c.pair==2 and now>=c.at+.25 then
   local all=Clones.GetAll();local a,b=all[c.pair[1]],all[c.pair[2]]
   if not a or not b or a.humanoid.Health<=0 or b.humanoid.Health<=0 then c.empowered=false;c.damage=R.pairDamage(c.strength,false)
   else Clones.Remove(c.pair[1]);Clones.Remove(c.pair[2]) end
   table.clear(c.pair)
  end
  if c.phase=="Preparing" and now>=c.nextAt then c.phase="Flight";c.tick=0;emit(c,"NarutoComboLaunch") end
  if c.kind=="KuramaHeadBomb" then
   if c.phase=="Charging" and now>=c.at+B.Charge then c.phase="Flight";emit(c,"NarutoComboLaunch") end
   while casts[p]==c and now>=c.nextAt do
    c.nextAt+=B.Tick;local flight=c.flight;assert(flight)
    local contact=false
    if flight.stop>10 then for model,f in Fighters.GetAll() do if candidate(c,model,f,true) and ((f.root.Position-c.position)*Vector3.new(1,0,1)).Magnitude<=Units.toStuds(B.Contact) then contact=true;break end end end
    if B.step(flight,contact) then
     local owner=Fighters.Get(c.model);local amount=B.damage(if owner then owner.humanoid.MaxHealth else 0)
     for model,f in Fighters.GetAll() do if candidate(c,model,f,true) and ((f.root.Position-c.position)*Vector3.new(1,0,1)).Magnitude<=Units.toStuds(B.Radius) then Damage.Apply(c.model,f.humanoid,amount) end end
     c.phase="Blast";emit(c,"NarutoComboBlast");finish(p)
    else c.position+=c.direction*Units.toStuds(B.Step) end
   end
  else
   while casts[p]==c and now>=c.nextAt do
    if c.phase=="Flight" then
     local helper=c.kind=="CloneShuriken";local interval=if helper then R.HelperFlightTick else R.PairTick
     c.tick+=1;c.position+=c.direction*Units.toStuds(if helper then R.HelperStep else R.PairStep)
     local contact=false
     if helper then contact=((c.target-c.position)*Vector3.new(1,0,1)).Magnitude<=Units.toStuds(80) or c.tick*interval>=R.HelperFlight
     else
      for model,f in Fighters.GetAll() do if candidate(c,model,f,true) and ((f.root.Position-c.position)*Vector3.new(1,0,1)).Magnitude<=Units.toStuds(R.PairContact) then contact=true;break end end
      if not contact and c.tick*interval>=R.PairFlight then finish(p);break end
     end
     c.nextAt+=interval
     if contact then
      c.phase="Blast";c.tick=0
      if helper then c.nextAt+=R.HelperDelay end
      emit(c,"NarutoComboBlast")
     end
    elseif c.phase=="Blast" then
     local helper=c.kind=="CloneShuriken";c.tick+=1
     local radius=Units.toStuds(if helper then R.helperRadius(c.tick) else R.pairRadius(c.tick))
     for model,f in Fighters.GetAll() do
      local delta=(f.root.Position-c.position)*Vector3.new(1,0,1)
      if candidate(c,model,f,false) and delta.Magnitude<=radius then
       Damage.Apply(c.model,f.humanoid,if helper then R.helperDamage(h.strength(p)) else c.damage)
       if delta.Magnitude>.01 then move(model,delta.Unit*Units.toStuds(if helper then -3 else R.pairPush(c.tick))) end
      end
     end
     c.nextAt+=if helper then R.HelperTick else R.PairTick
     if c.tick>=(if helper then R.HelperTicks else R.PairTicks) then finish(p);break end
    else break end
   end
  end
  if casts[p]==c then emit(c,"NarutoComboMove") end
 end
 for p in cooldowns do local model=p.Character;if model then for id,at in S.Ready(p) do model:SetAttribute("Ready_"..id,at) end end end
end
function S.Remove(p:Player) finish(p);removeHead(p);cooldowns[p]=nil end
function S.Reset() for p in casts do finish(p) end;for p in heads do removeHead(p) end;table.clear(cooldowns) end
function S.StudioResetCooldowns(p:Player) balance(p).head=0 end
function S.Start(h:Hooks) hooks=h end
return S
