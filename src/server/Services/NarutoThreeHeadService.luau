--!strict
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Players=game:GetService("Players")
local Rules=require(Shared.Abilities.NarutoThreeHeadRules)
local Kurama=require(script.Parent.NarutoKuramaService)
local Meditation=require(script.Parent.MeditationCloneService)
local records:{[Player]:any}={};local hooks:any=nil
local S={Visual=Instance.new("BindableEvent")}
function S.Start(h:any) hooks=h end
function S.IsAbility(id:string):boolean return id=="KuramaThreeHead" end
local function record(p:Player):any
 local model=p.Character;local life=if model then model:GetAttribute("LifeId") else nil
 local r=records[p]
 if not r or r.model~=model or r.life~=life then r={model=model,life=life,last=0,shown=false};records[p]=r end
 return r
end
function S.TryCast(p:Player,id:string,request:number,now:number,target:any):(boolean,string)
 if not S.IsAbility(id) then return false,"Unsupported" end
 if not hooks or target~=nil then return false,"Malformed" end
 local r=record(p);local model=p.Character
 if not model or p:GetAttribute("HeroId")~="OrangeNinja" then return false,"Unavailable" end
 local pair,descriptions=Meditation.ThreeHeadPair(p,now)
 local ok,reason=Rules.request(request,r.last,Kurama.IsActive(p),model:GetAttribute("KuramaThreeHeadActive")==true,#pair,hooks.busy(p))
 if not ok then return false,reason end
 r.last=request
 ok,reason=Kurama.ActivateThreeHead(p,now,descriptions)
 if not ok then return false,reason end
 assert(Meditation.ConsumeThreeHeadPair(p,pair,now),"Three-head pair changed during synchronous claim")
 r.shown=true;S.Visual:Fire({kind="KuramaThreeHeadStart",caster=model,startedAt=now})
 return true,"Accepted"
end
function S.Ready(p:Player):any return {KuramaThreeHead=Kurama.ThreeHeadReady(p)} end
function S.Busy(_p:Player):boolean return false end
function S.Update(now:number)
 for _,p in Players:GetPlayers() do if p:GetAttribute("HeroId")=="OrangeNinja" then record(p) end end
 for p,r in records do
  if r.shown and (p.Character~=r.model or not Kurama.IsActive(p) or r.model:GetAttribute("KuramaThreeHeadActive")~=true) then
   r.shown=false;S.Visual:Fire({kind="KuramaThreeHeadEnd",caster=r.model})
  end
  local model=p.Character
  if model then local pair=Meditation.ThreeHeadPair(p,now)
   model:SetAttribute("KuramaThreeHeadAvailable",Kurama.IsActive(p) and model:GetAttribute("KuramaThreeHeadActive")~=true and #pair==2)
  end
 end
end
function S.Remove(p:Player) local r=records[p];if r then S.Visual:Fire({kind="KuramaThreeHeadEnd",caster=r.model});records[p]=nil end end
function S.Reset() for p in records do S.Remove(p) end end
function S.StudioResetCooldowns(p:Player) if game:GetService("RunService"):IsStudio() then Kurama.StudioResetCooldowns(p) end end
return S
