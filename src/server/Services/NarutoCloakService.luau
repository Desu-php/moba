--!strict
local Arena=require(game:GetService("ReplicatedStorage").Shared.Game.ArenaRules)
-- Per-owner grants. Chakra billing stays on KCM's existing authoritative second phase.
local Players=game:GetService("Players")
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local R=require(Shared.Abilities.NarutoCloakRules)
local Domain=require(Shared.Abilities.NarutoSharingState)
local Units=require(Shared.Abilities.WorldUnits)
local Fighters=require(script.Parent.FighterStateService)
local Damage=require(script.Parent.DamageService)
local Teams=require(script.Parent.TeamService)
local Structures=require(Shared.Game.StructureRules)
local records:{[Player]:any}={}
local received:{[Model]:{[string]:boolean}}=setmetatable({}, {__mode="k"})
local identities:{[Model]:string}=setmetatable({}, {__mode="k"});local serial=0
local hooks:any=nil
local S={Visual=Instance.new("BindableEvent")}
local function epoch():number local state=Teams.GetState();return if state then state.roundId else 0 end
local function identity(model:Model):string
 local player=Players:GetPlayerFromCharacter(model);if player then return tostring(player.UserId) end
 local key=identities[model];if not key then serial+=1;key="unit:"..serial;identities[model]=key end;return key
end
local function count(r:any):number local n=0;for _ in r.state.grants do n+=1 end;return n end
local function publish(r:any)
 if hooks then hooks.setSharingCount(r.player,count(r)) end
 local model=r.model
 if model and model.Parent then model:SetAttribute("Ready_ChakraCloak",r.state.cooldownAt);model:SetAttribute("Ready_ChakraCloakCancel",r.state.cancelAt);model:SetAttribute("ChakraCloakCount",count(r)) end
end
local function events(r:any,list:{Domain.Event})
 for _,e in list do
  local model=r.targets[e.target]
  if not model then continue end
  if e.kind=="GrantA0FT_A092_Asp5" then
   local key=e.grant :: string;local active=received[model];if not active then active={};received[model]=active end
   active[key]=true;hooks.applyCloakStats(model,key,e.strength or 0,e.agility or 0,R.MoveMultiplier)
   model:SetAttribute("ChakraCloakActive",true)
   S.Visual:Fire({kind="NarutoCloakStart",target=model,key=key,expiresAt=r.state.expiresAt})
  elseif e.kind=="RemoveA0FT_A092_Asp5" then
   local key=e.grant :: string;local active=received[model];if active then active[key]=nil end
   hooks.removeCloakStats(model,key);model:SetAttribute("ChakraCloakActive",active~=nil and next(active)~=nil)
   S.Visual:Fire({kind="NarutoCloakEnd",target=model,key=key})
  elseif e.kind=="SelfHeal" then
   local hp=model:FindFirstChildOfClass("Humanoid");if hp and hp.Health>0 then hp.Health=math.min(hp.MaxHealth,hp.Health+(e.amount or 0)*require(game.ReplicatedStorage.Shared.Game.EquipmentRules).healing(model,workspace:GetServerTimeNow())) end
   S.Visual:Fire({kind="NarutoCloakHeal",target=model,at=workspace:GetServerTimeNow()})
  elseif e.kind=="RemoveAmaterasuRawWithin25" then hooks.cleanseAmaterasu(model,Units.toStuds(25)) end
 end
 publish(r)
end
local function valid(r:any):boolean
 return r.player.Character==r.model and r.model~=nil and r.model:GetAttribute("LifeId")==r.state.life
  and epoch()==r.state.epoch and Damage.CanAct(r.model)
end
local function record(p:Player,now:number):any
 local model=p.Character;local life=if model then (model:GetAttribute("LifeId") or 0) :: number else 0
 local r=records[p]
 if r and (r.model~=model or r.state.life~=life or r.state.epoch~=epoch()) then events(r,Domain.close(r.state));records[p]=nil;r=nil end
 if not r then r={player=p,model=model,state=Domain.new(tostring(p.UserId),life,epoch(),now),last=0,targets={}};records[p]=r end
 return r
end
local function description(r:any,model:Model,center:Vector3):Domain.Target?
 local fighter=Fighters.Get(model);if not fighter then return nil end
 local id=identity(model);r.targets[id]=model
 local isPlayer=Players:GetPlayerFromCharacter(model)~=nil
 return {id=id,life=(model:GetAttribute("LifeId") or 0) :: number,epoch=(model:GetAttribute("RoundId") or epoch()) :: number,
  alive=Damage.CanAct(model),ally=Teams.GetId(model)==Teams.GetId(r.model),hero=isPlayer or model:GetAttribute("EntityKind")=="Hero",
  structure=Structures.isStructure(model:GetAttribute("EntityKind")),illusion=model:GetAttribute("NativeNarutoClone")==true,
  rawtype=tostring(model:GetAttribute("CloneRawtype") or "ordinary"),excludedIdentity=false,
  susanoo=((model:GetAttribute("SusanooForm") or 0) :: number)>=2,
  distance=((fighter.root.Position-center)*Vector3.new(1,0,1)).Magnitude/Units.StudsPerWarcraftUnit}
end
function S.Start(h:any) hooks=h end
function S.Resume(p:Player,deadline:number,cancelAt:number)
 local r=record(p,workspace:GetServerTimeNow())
 r.state.cooldownAt=deadline
 r.state.cancelAt=cancelAt
 publish(r)
end
function S.IsAbility(id:string):boolean return id=="ChakraCloak" or id=="ChakraCloakCancel" end
function S.TryCast(p:Player,id:string,request:number,now:number,target:any):(boolean,string)
 if not S.IsAbility(id) then return false,"Unsupported" end
 if not hooks or p:GetAttribute("HeroId")~="OrangeNinja" then return false,"Unavailable" end
 local r=record(p,now);local model=p.Character;local fighter=if model then Fighters.Get(model) else nil
 if not model or not fighter or not valid(r) then return false,"Unavailable" end
 if request~=request or request%1~=0 or request<=0 or request==math.huge then return false,"Malformed" end
 if request<=r.last then return false,"Replay" end
 if id=="ChakraCloakCancel" then
  if target~=nil then return false,"Malformed" end
  r.last=request;local ok,list=Domain.cancel(r.state,now)
  if ok then r.state.cancelAt=Arena.deadline(model,now,r.state.cancelAt) end
  events(r,list);return ok,if ok then "Accepted" else "Cooldown"
 end
 local point:Vector3
 if typeof(target)=="Vector3" then point=target
 elseif typeof(target)=="Instance" and (target :: Instance):IsA("Model") then local root=(target :: Instance):FindFirstChild("HumanoidRootPart");if not root or not root:IsA("BasePart") then return false,"Target" end;point=root.Position
 else return false,"Target" end
 if point.X~=point.X or point.Y~=point.Y or point.Z~=point.Z or math.abs(point.X)==math.huge or math.abs(point.Y)==math.huge or math.abs(point.Z)==math.huge then return false,"Malformed" end
 local distance=((point-fighter.root.Position)*Vector3.new(1,0,1)).Magnitude/Units.StudsPerWarcraftUnit
 local ok,reason=R.request(request,r.last,now,r.state.cooldownAt,hooks.kcmRank(p),true,hooks.busy(p) or not Fighters.CanStartAbility(fighter),distance)
 if not ok then return false,reason end;r.last=request
 local targets:{Domain.Target}={}
 for candidate in Fighters.GetAll() do local t=description(r,candidate,point);if t then table.insert(targets,t) end end
 local debit:number;local list:{Domain.Event}
 ok,reason,debit,list=Domain.request(r.state,now,true,0,distance,targets,{mana=R.Mana,range=R.Range})
 if not ok then return false,reason end
 r.state.cooldownAt=Arena.deadline(model,now,r.state.cooldownAt)
 if debit>0 then assert(hooks.spend(p,debit)) end
 events(r,list)
 S.Visual:Fire({kind="NarutoCloakCast",caster=model,position=point,radius=Units.toStuds(R.Radius),at=now})
 return true,"Accepted"
end
function S.Ready(p:Player):any local r=records[p];return {ChakraCloak=if r then r.state.cooldownAt else 0,ChakraCloakCancel=if r then r.state.cancelAt else 0} end
function S.Busy(_p:Player):boolean return false end
function S.ModifyIncoming(target:Model,amount:number,kind:string?):number
 local active=received[target];return if active and next(active) then R.spellDamage(amount,kind) else amount
end
function S.Revoke(p:Player) local r=records[p];if r then events(r,Domain.clear(r.state)) end end
function S.SharingCount(p:Player):number local r=records[p];return if r then count(r) else 0 end
function S.Update(now:number)
 if not hooks then return end
 for p,r in records do
  local current:{[string]:Domain.Target}={}
  for key,g in r.state.grants do local model=r.targets[key];local root=if model then model:FindFirstChild("HumanoidRootPart") else nil
   if model and root and root:IsA("BasePart") then current[key]=description(r,model,root.Position) end
  end
  events(r,Domain.update(r.state,now,valid(r),current))
  if r.state.closed then records[p]=nil end
 end
end
function S.Remove(p:Player) local r=records[p];if r then events(r,Domain.close(r.state));records[p]=nil end end
function S.Reset() for p in records do S.Remove(p) end end
function S.ResetCooldowns(p:Player)
 local r=records[p];if r then r.state.cooldownAt=0;r.state.cancelAt=0;publish(r) end
end
return S
