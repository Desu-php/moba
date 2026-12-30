--!nocheck
-- Temporary Studio Play fixture; includes real expiry and normal delayed respawn.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local A=require(S.SasukeAbilityService)
local Dev=require(S.DeveloperCommandService)
local Kit=require(game.ReplicatedStorage.Shared.Abilities.SimpleAbilityKit)
local p=game.Players:GetPlayers()[1]
local checks=0
local function now() return workspace:GetServerTimeNow() end
local function check(value,label) assert(value,label);checks+=1;workspace:SetAttribute("CompleteKitQAChecks",checks) end
local function waitFor(fn,limit)
 local endAt=os.clock()+limit
 repeat if fn() then return end;task.wait(.05) until os.clock()>endAt
 error("Timed out waiting for complete form / respawn")
end
local function stage(value) workspace:SetAttribute("CompleteKitQAStage",value) end
local ok,err=xpcall(function()
 assert(p and p:GetAttribute("HeroId")=="Sasuke")
 waitFor(function() return require(S.MatchService).GetState().phase=="InProgress" end,30)
 require(S.MatchService).GetState().nextWaveAt=now()+10000
 require(S.MinionAIService).Reset();require(S.JungleService).Stop()
 require(game.ReplicatedStorage.Shared.Config.TowerConfig).Range=0;require(S.TowerService).CancelAll()
 Dev.Execute(p,"level 30");Dev.Execute(p,"learnall");task.wait(.3);Dev.Execute(p,"refresh")
 local m=p.Character
 local function cast(id,target) return A.TryCast(p,id,0,now(),target) end
 if (m:GetAttribute("SusanooForm") or 0)>=3 then cast("SusanooEnd") end
 if (m:GetAttribute("SasukeMode") or 0)==0 then check(cast("Sharingan"),"eyes activated") end
 local function transform()
  Dev.Execute(p,"refresh");check(cast("CompleteSusanoo"),"preparation accepted")
  check((m:GetAttribute("SusanooForm") or 0)<3,"no early kit during preparation")
  waitFor(function() return m:GetAttribute("SusanooForm")==3 end,4)
  check(m:GetAttribute("CombatProfileId")=="SasukeSusanoo","form attack profile")
  Dev.Execute(p,"refresh")
 end
 local function visibleNormal(model)
  for _,v in model:GetChildren() do if v:IsA("BasePart") and v.Name~="HumanoidRootPart" and v.Name~="Head" and v.Transparency<1 then return true end end
  return false
 end
 local shell=assert(m:FindFirstChild("HeroAppearance"))
 stage("ManualExit");transform()
 -- SasukeAvatar renders and masks the suit on the client. The server keeps
 -- the same skeleton and marker across all forms.
 check(visibleNormal(m) and shell==m.HeroAppearance,"R15 retained during complete form")
 check(shell:GetAttribute("CostumeKey")=="Sasuke" and shell:HasTag("RosterR15Costume"),"local outfit marker")
 check(#shell:GetChildren()==0 and not m:FindFirstChild("SasukeAvatar"),"no replicated armor")
 for _,id in {"Aoda","Sharingan","ChidoriNagashi","SasukeFireball","SasukeGenjutsu","Amaterasu","Susanoo","CompleteSusanoo","PerfectSusanoo","IndraArrow"} do
  check(not cast(id,m:GetPivot().Position),"ordinary action rejected: "..id)
 end
 check(cast("SusanooChidori"),"form Chidori accepted")
 check((m:GetAttribute("SasukeCastUntil") or 0)<=now(),"form charge leaves movement available")
 local cooldown=A.Ready(p).CompleteSusanoo
 check(cast("SusanooEnd"),"manual exit accepted")
 check(m:GetAttribute("SusanooForm")==0 and m:GetAttribute("CombatProfileId")=="Sasuke","normal state restored")
 check(visibleNormal(m),"normal body restored")
 check(m:GetAttribute("ChidoriHeld")==false,"form charge cleared")
 check(A.Ready(p).CompleteSusanoo==cooldown,"exit preserves cooldown")
 check(not cast("SusanooEnd"),"stale exit rejected in normal form")
 stage("CancelKirin");transform()
 check(cast("KirinPrepare"),"form Kirin preparation accepted")
 task.wait(.3)
 check(cast("SusanooEnd"),"exit during Kirin preparation")
 task.wait(.2)
 check(m:GetAttribute("KirinUntil")==0 and m:GetAttribute("SasukeCastUntil")==0,"form preparation cleared on exit")
 stage("Expiry");transform()
 waitFor(function() return m:GetAttribute("SusanooForm")==0 end,32)
 check(visibleNormal(m) and m:GetAttribute("CombatProfileId")=="Sasuke","real timer restores body and attacks")
 check(Kit.slots("Sasuke",m:GetAttribute("SusanooForm"))==Kit.Sasuke,"expiry restores normal kit")
 stage("Death");transform()
 local old=m;old.Humanoid.Health=0
 waitFor(function() return p.Character~=old and p.Character and p.Character:FindFirstChildOfClass("Humanoid") and p.Character.Humanoid.Health>0 end,12)
 m=p.Character
 waitFor(function() return m:FindFirstChild("HeroAppearance") and require(S.NarutoAbilityService).Get(p) end,5)
 stage("Respawn")
 check((m:GetAttribute("SusanooForm") or 0)==0,"respawn has no complete form")
 check(visibleNormal(m),"respawn has visible Sasuke")
 check(m:GetAttribute("CombatProfileId")=="Sasuke","respawn has normal attack profile")
 check(Kit.slots("Sasuke",m:GetAttribute("SusanooForm"))==Kit.Sasuke,"respawn has ordinary abilities")
 check(not cast("SusanooChidori") and not cast("SusanooEnd"),"old form actions rejected after respawn")
 Dev.Execute(p,"refresh")
 local combat=require(S.CombatService)
 local fighter=require(S.FighterStateService).Get(m)
 local h=m.Humanoid
 local speed,rotate=h.WalkSpeed,h.AutoRotate
 local start=now()
 check(A.TryCast(p,"Chidori",0,start),"ordinary Chidori works after respawn")
 check(m:GetAttribute("ChidoriVariant")=="Chidori","no old form charge survives")
 local ready=m:GetAttribute("ChidoriReadyAt")
 check(ready==start+.8 and m:GetAttribute("SasukeCastUntil")==ready and fighter.castLockUntil==ready,"one deadline for movement, casts and Chidori")
 check(speed>0 and h.WalkSpeed==0 and not h.AutoRotate and h.JumpPower==0 and h.JumpHeight==0,"charge plants Sasuke")
 check(not combat.CanThrow(m) and not cast("ChidoriKatana"),"charge blocks attacks and unrelated techniques")
 check(not cast("ChidoriSenbon",m:GetPivot().Position) and m:GetAttribute("ChidoriHeld"),"early follow-up preserves charge")
 waitFor(function() return now()>=ready and not fighter.castLockUntil end,1.5)
 check(h.WalkSpeed==speed and h.AutoRotate==rotate and combat.CanThrow(m),"charge releases movement and attacks")
 check(m:GetAttribute("ChidoriHeld") and cast("ChidoriKatana"),"ready charge permits another technique")
 check(require(S.HeroProgressionService).Get(p).Learned.SasukeEyes==4,"learned ranks preserved")
end,debug.traceback)
workspace:SetAttribute("CompleteKitQAStatus",if ok then "PASS" else "FAIL")
workspace:SetAttribute("CompleteKitQAError",if ok then "" else tostring(err))
print("[CompleteKitQA]",if ok then "PASS" else "FAIL",checks,err or "")
