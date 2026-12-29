--!strict
local Arena=require(game:GetService("ReplicatedStorage").Shared.Game.ArenaRules)
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local R=require(Shared.Abilities.KuramaBombRules)
local Head=require(Shared.Abilities.NarutoExtraCatalog).KuramaHead
local Kcm=require(script.Parent.NarutoKcmService)
local Units=require(Shared.Abilities.WorldUnits)
local Structures=require(Shared.Game.StructureRules)
local Kurama=require(script.Parent.NarutoKuramaService)
local Fighters=require(script.Parent.FighterStateService)
local Damage=require(script.Parent.DamageService)
local Teams=require(script.Parent.TeamService)
local Hitboxes=require(script.Parent.HitboxService)
type Hooks={spend:(Player,number)->boolean,busy:(Player)->boolean}
type Cast={model:Model,life:any,form:number,head:boolean,round:number,key:string,release:number,nextTick:number,position:Vector3,direction:Vector3,flight:R.Flight,launched:boolean}
local casts:{[Player]:Cast}={}
local cooldowns:{[Player]:{round:number,at:number,head:number}}={}
local hooks:Hooks?=nil
local S={Visual=Instance.new("BindableEvent")}
local function epoch():number local state=Teams.GetState();return if state then state.roundId else 0 end
function S.Ready(p:Player,head:boolean?):number
 local c=cooldowns[p];if not c or c.round~=epoch() then return 0 end
 return if head then c.head else c.at
end
local function activeForm(p:Player,head:boolean):number?
 if not head then return Kurama.ActiveCastId(p) end
 return if Kcm.ActiveRank(p)==2 then Kcm.RasenganGrant(p) else nil
end
function S.Busy(p:Player):boolean local c=casts[p];return c~=nil and workspace:GetServerTimeNow()<c.release end
local function finish(p:Player)
 local c=casts[p];if not c then return end;casts[p]=nil
 c.model:SetAttribute("KuramaBombPreparingUntil",nil)
 local f=Fighters.Get(c.model)
 if f and f.castLockUntil==c.release then Fighters.LockCast(f,0) end
 S.Visual:Fire({kind="KuramaBombEnd",key=c.key})
end
function S.TryCast(p:Player,request:number,now:number,target:any,head:boolean):(boolean,string)
 local h=hooks;local model=p.Character;local form=activeForm(p,head)
 if not h or not model or not form then return false,"Form" end
 local f=Fighters.Get(model)
 if not f or not Damage.CanAct(model) or not Fighters.CanStartAbility(f) or f.root.Anchored or casts[p] or h.busy(p) then return false,"Busy" end
 if now<S.Ready(p,head) then return false,"Cooldown" end
 if typeof(target)~="Vector3" or not Hitboxes.IsFiniteCFrame(CFrame.new(target)) then return false,"Target" end
 local delta=(target-f.root.Position)*Vector3.new(1,0,1)
 if (target-f.root.Position).Magnitude>Units.toStuds(R.Range) then return false,"Range" end
 if delta.Magnitude<.01 then return false,"Target" end
 local params=RaycastParams.new();local ignored:{Instance}={}
 for actor in Fighters.GetAll() do table.insert(ignored,actor) end
 params.FilterDescendantsInstances=ignored;params.RespectCanCollide=true
 if not workspace:Raycast(target+Vector3.new(0,12,0),Vector3.new(0,-36,0),params) then return false,"Ground" end
 if head then
  if not Kcm.SpendChakra(p,Head.chakra) then return false,"Chakra" end
 elseif not h.spend(p,R.Mana) then return false,"Mana" end
 local direction=delta.Unit;f.root.CFrame=CFrame.lookAt(f.root.Position,f.root.Position+direction)
 local c:Cast={model=model,life=model:GetAttribute("LifeId"),form=form,head=head,round=epoch(),key=tostring(p.UserId)..":"..request,
  release=now+R.Charge,nextTick=now+R.Charge+R.Tick,position=f.root.Position+direction*Units.toStuds(R.Spawn),direction=direction,flight=R.new(),launched=false}
 casts[p]=c
 local cd=cooldowns[p]
 if not cd or cd.round~=c.round then cd={round=c.round,at=0,head=0};cooldowns[p]=cd end
 if head then cd.head=now+Arena.cooldown(model,Head.cd);model:SetAttribute("Ready_KuramaHead",cd.head)
 else cd.at=now+Arena.cooldown(model,R.Cooldown);model:SetAttribute("Ready_KuramaBomb",cd.at) end
 model:SetAttribute("KuramaBombPreparingUntil",c.release)
 Fighters.LockCast(f,c.release)
 S.Visual:Fire({kind="KuramaBombStart",head=head,key=c.key,caster=model,position=c.position,direction=direction,startedAt=now,releaseAt=c.release})
 return true,"Accepted"
end
local function eligible(c:Cast,model:Model,f:Fighters.Fighter):boolean
 return model~=c.model and Teams.IsEnemy(c.model,model) and Damage.CanAct(model) and f.humanoid.MaxHealth>200 and not Structures.isStructure(model:GetAttribute("EntityKind"))
end
function S.Update(now:number)
 for p,cd in cooldowns do
  local model=p.Character
  if model and cd.round==epoch() then
   if model:GetAttribute("Ready_KuramaBomb")~=cd.at then model:SetAttribute("Ready_KuramaBomb",cd.at) end
   if model:GetAttribute("Ready_KuramaHead")~=cd.head then model:SetAttribute("Ready_KuramaHead",cd.head) end
  end
 end
 for p,c in casts do
  -- A summoned head is paid for up front. KCM upkeep may exhaust the remaining chakra before release.
  if p.Character~=c.model or c.life~=c.model:GetAttribute("LifeId") or c.round~=epoch() or (not c.head and Kurama.ActiveCastId(p)~=c.form) or not Damage.CanAct(c.model) then finish(p);continue end
  if now>=c.release and not c.launched then
   c.launched=true;c.model:SetAttribute("KuramaBombPreparingUntil",nil)
   S.Visual:Fire({kind="KuramaBombLaunch",key=c.key,position=c.position,at=c.release})
  end
  while casts[p]==c and now>=c.nextTick do
   c.nextTick+=R.Tick
   local contact=false
   if c.flight.stop>10 then for model,f in Fighters.GetAll() do
    if eligible(c,model,f) and ((f.root.Position-c.position)*Vector3.new(1,0,1)).Magnitude<=Units.toStuds(R.Contact) then contact=true;break end
   end end
   if R.step(c.flight,contact) then
    local owner=Fighters.Get(c.model);local amount=R.damage(if owner then owner.humanoid.MaxHealth else 0)
    for model,f in Fighters.GetAll() do
     if eligible(c,model,f) and ((f.root.Position-c.position)*Vector3.new(1,0,1)).Magnitude<=Units.toStuds(R.Radius) then Damage.Apply(c.model,f.humanoid,amount) end
    end
    S.Visual:Fire({kind="KuramaBombExplode",key=c.key,position=c.position,radius=Units.toStuds(R.Radius)})
    finish(p)
   else c.position+=c.direction*Units.toStuds(R.Step) end
  end
 end
end
function S.Remove(p:Player) finish(p);cooldowns[p]=nil end
function S.Resume(p:Player,bomb:number,head:number)
 cooldowns[p]={round=epoch(),at=bomb,head=head}
end
local function clearCooldown(p:Player)
 cooldowns[p]=nil
 if p.Character then p.Character:SetAttribute("Ready_KuramaBomb",0);p.Character:SetAttribute("Ready_KuramaHead",0) end
end
function S.Reset()
 for p in casts do finish(p) end
 for p in cooldowns do clearCooldown(p) end
end
S.ResetCooldowns=clearCooldown
function S.Start(h:Hooks) hooks=h end
return S
