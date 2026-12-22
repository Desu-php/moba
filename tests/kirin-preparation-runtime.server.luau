--!nocheck
-- Studio-only regression; inject into Play, never the release place.
local S=game.ServerScriptService.Server.Services
local A=require(S.SasukeAbilityService)
local Combat=require(S.CombatService)
local Fighters=require(S.FighterStateService)
local Dev=require(S.DeveloperCommandService)
local p=game.Players:GetPlayers()[1]
local count=0
-- Requests on the same Play server must remain monotonic across repeated runs.
local request=workspace:GetAttribute("KirinQARequest") or 1000010
workspace:SetAttribute("KirinQARequest",request+10)
local function now() return workspace:GetServerTimeNow() end
local function check(ok,message) assert(ok,message);count+=1 end
local ok,err=xpcall(function()
 local good,reason=Dev.Execute(p,"level 30");check(good,reason)
 good,reason=Dev.Execute(p,"learnall");check(good,reason)
 A.Reset();Dev.Execute(p,"refresh")
 local m=p.Character;local f=Fighters.GetOrCreate(m)
 local speed=m.Humanoid.WalkSpeed
 check(speed>0,"mobile before M1")
 check(Combat.TryAttack(p,request+1,m)=="Started","baseline M1")
 local nextAttack=f.logic.nextAttackAt
 local at=now();check(f.logic.mode=="Attacking" and at<f.logic.active.hitAt,"inside M1 windup")
 local swing=f.logic.active
 good,reason=A.TryCast(p,"KirinPrepare",1,at,nil);check(good,reason)
 check(f.logic.nextAttackAt==nextAttack,"Kirin preserves the M1 timer")
 check(math.abs(A.Ready(p).SasukeFireball-at-35)<.01,"full Katon cooldown")
 check(math.abs(A.Ready(p).KirinPrepare-at-100)<.01,"full preparation cooldown")
 check(math.abs(m:GetAttribute("SasukeCastPoseUntil")-at-4.5)<.01,"full animation length")
 check(not f.castLockUntil or f.castLockUntil<=at,"preparation does not lock movement")
 -- FighterStateService plants the hero until the entire swing ends, including follow-through.
 check(f.logic.active==swing and m.Humanoid.WalkSpeed==0,"Kirin preserves M1 planting")
 repeat task.wait() until not f.logic.active or now()>=swing.endsAt+.5
 check(not f.logic.active and now()<m:GetAttribute("KirinReadyAt"),"M1 ends during preparation")
 check(math.abs(m.Humanoid.WalkSpeed-speed)<.01,"walking speed restored during preparation")
 for i=1,4 do
  task.wait(math.max(0,at+i*.8-now()))
  check(Combat.TryAttack(p,request+1+i,m)=="Rejected","M1 blocked throughout preparation")
 end
 good=A.TryCast(p,"Kirin",3,now(),nil);check(not good,"no early Kirin")
 task.wait(1.5)
 check(Combat.TryAttack(p,request+6,m)=="Started","M1 restored after preparation")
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
 check(Combat.TryAttack(p,request+7,m)=="Started","M1 restored after interrupted cast and stun")
 A.Reset();Dev.Execute(p,"refresh")
 good,reason=A.TryCast(p,"KirinPrepare",6,now(),nil);check(good,reason)
 check(m:GetAttribute("SasukeCastPoseUntil")>now(),"new preparation has a pose")
 -- The current command card has no SasukeModeOff slot. A round reset
 -- goes through the same off() path while preparation is pending.
 A.Reset()
 check(m:GetAttribute("SasukeCastPoseUntil")<=now(),"reset stops the breath pose with the sky shots")
 check(m:GetAttribute("KirinReadyAt")==0,"reset clears preparation readiness")
end,debug.traceback)
workspace:SetAttribute("KirinPreparationQA",if ok then "PASS "..count else err)
