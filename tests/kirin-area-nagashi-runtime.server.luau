--!nocheck
local S=game.ServerScriptService.Server.Services
local A=require(S.SasukeAbilityService)
local Dev=require(S.DeveloperCommandService)
local Native=require(S.NarutoAbilityService)
local Stats=require(S.CharacterStatsService)
local Fighters=require(S.FighterStateService)
local p=game.Players:GetPlayers()[1]
local count=0;local target
local function now() return workspace:GetServerTimeNow() end
local function check(ok,msg) assert(ok,msg);count+=1 end
local ok,err=xpcall(function()
 local good,reason=Dev.Execute(p,"level 30");check(good,reason)
 good,reason=Dev.Execute(p,"learnall");check(good,reason)
 Dev.Execute(p,"refresh")
 local m=p.Character;local r=m.HumanoidRootPart;local h=m.Humanoid
 target=Instance.new("Model");target.Name="NagashiCancelQA"
 local tr=Instance.new("Part");tr.Name="HumanoidRootPart";tr.Anchored=true;tr.CanCollide=false;tr.Size=Vector3.new(2,4,2);tr.Position=r.Position+Vector3.new(4,0,0);tr.Parent=target;target.PrimaryPart=tr
 local th=Instance.new("Humanoid");th.RequiresNeck=false;th.MaxHealth=10000;th.Health=10000;th.Parent=target
 target:SetAttribute("EntityKind","Minion");target:SetAttribute("TeamId",if p:GetAttribute("TeamId")=="Blue" then "Red" else "Blue");target:SetAttribute("RoundId",m:GetAttribute("RoundId"));target.Parent=workspace;Fighters.GetOrCreate(target)
 local defense=Stats.Get(p).Defense
 good,reason=A.TryCast(p,"ChidoriNagashi",1,now(),nil);check(good,reason)
 local cd=A.Ready(p).ChidoriNagashi
 check(m:GetAttribute("NagashiUntil")>now() and h.WalkSpeed==0,"active Nagashi locks movement")
 task.wait(.35);check(th.Health<10000,"Nagashi damages before cancellation")
 local pool=Native.Get(p).pool;local mana=pool.mana
 good,reason=A.TryCast(p,"ChidoriNagashi",2,now(),nil);check(good and reason=="Cancelled",reason)
 check(pool.mana==mana,"cancel costs no chakra")
 check(A.Ready(p).ChidoriNagashi==cd,"cancel preserves original cooldown")
 check(m:GetAttribute("NagashiUntil")==0 and m:GetAttribute("SasukeCastUntil")==0,"cancel clears active state")
 check(h.WalkSpeed>0,"cancel restores movement")
 check(Stats.Get(p).Defense==defense,"cancel removes armor")
 local hp=th.Health;local pos=tr.Position;task.wait(.3)
 check(th.Health==hp and tr.Position==pos,"cancel stops damage and knockback")
 good=A.TryCast(p,"ChidoriNagashi",3,now(),nil);check(not good,"third press cannot bypass cooldown")
 Dev.Execute(p,"refresh")
 good,reason=A.TryCast(p,"KirinPrepare",4,now(),nil);check(good,reason);task.wait(4.65)
 local storm=m:GetAttribute("KirinUntil")
 good=A.TryCast(p,"Kirin",5,now(),r.Position+Vector3.new(2000,0,0));check(not good and m:GetAttribute("KirinUntil")==storm,"invalid area preserves storm")
 good,reason=A.TryCast(p,"Kirin",6,now(),r.Position+Vector3.new(0,0,60));check(good,reason)
 check(m:GetAttribute("KirinUntil")==0,"empty area consumes storm")
 task.wait(2.7);check(h.WalkSpeed>0,"area cast completes")
 Dev.Execute(p,"refresh")
end,debug.traceback)
if target then target:Destroy() end
workspace:SetAttribute("AreaNagashiQA",if ok then "PASS "..count else err)
