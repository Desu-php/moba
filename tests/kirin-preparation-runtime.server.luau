--!nocheck
-- Studio-only regression; inject into Play, never the release place.
local S=game.ServerScriptService.Server.Services
local A=require(S.SasukeAbilityService)
local Combat=require(S.CombatService)
local Fighters=require(S.FighterStateService)
local Dev=require(S.DeveloperCommandService)
local p=game.Players:GetPlayers()[1]
local count=0
local function now() return workspace:GetServerTimeNow() end
local function check(ok,message) assert(ok,message);count+=1 end
local ok,err=xpcall(function()
 local good,reason=Dev.Execute(p,"level 30");check(good,reason)
 good,reason=Dev.Execute(p,"learnall");check(good,reason)
 A.Reset();Dev.Execute(p,"refresh")
 local m=p.Character;local f=Fighters.GetOrCreate(m)
 check(Combat.TryAttack(p,1000001,m)=="Started","baseline M1")
 local nextAttack=f.logic.nextAttackAt
 local at=now();check(f.logic.mode=="Attacking" and at<f.logic.active.hitAt,"inside M1 windup")
 good,reason=A.TryCast(p,"KirinPrepare",1,at,nil);check(good,reason)
 check(f.logic.nextAttackAt==nextAttack,"Kirin preserves the M1 timer")
 check(math.abs(A.Ready(p).SasukeFireball-at-35)<.01,"full Katon cooldown")
 check(math.abs(A.Ready(p).KirinPrepare-at-100)<.01,"full preparation cooldown")
 check(math.abs(m:GetAttribute("SasukeCastPoseUntil")-at-4.5)<.01,"full animation length")
 check(not f.castLockUntil or f.castLockUntil<=at,"preparation does not lock movement")
 check(m.Humanoid.WalkSpeed>0,"walking speed retained")
 for i=1,4 do
  task.wait(.8)
  check(Combat.TryAttack(p,1000001+i,m)=="Rejected","M1 blocked throughout preparation")
 end
 good=A.TryCast(p,"Kirin",3,now(),nil);check(not good,"no early Kirin")
 task.wait(1.5)
 check(Combat.TryAttack(p,1000006,m)=="Started","M1 restored after preparation")
 check(m:GetAttribute("KirinUntil")>now(),"storm ready after preparation")
 for _,id in {"SasukeFireball","PhoenixFlowers"} do
  good,reason=A.TryCast(p,id,4,now(),m.HumanoidRootPart.Position+Vector3.new(0,0,-20))
  check(not good and reason=="Способность восстанавливается","Katon remains on cooldown: "..id)
 end
 task.wait(2.2)
 A.Reset();Dev.Execute(p,"refresh")
 good,reason=A.TryCast(p,"KirinPrepare",5,now(),nil);check(good,reason)
 task.wait(.6);Fighters.StunSpell(f,1);task.wait(.2)
 check(m:GetAttribute("KirinUntil")==0,"stun cancels storm")
 check(m:GetAttribute("SasukeCastUntil")==0,"stun clears preparation lock")
 check(A.Ready(p).SasukeFireball>now()+30,"cancellation preserves cooldown")
 task.wait(1.2)
 check(Combat.TryAttack(p,1000007,m)=="Started","M1 restored after interrupted cast and stun")
end,debug.traceback)
workspace:SetAttribute("KirinPreparationQA",if ok then "PASS "..count else err)
