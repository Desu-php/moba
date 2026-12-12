--!nocheck
-- Run as a temporary Script in Studio Play; restart Play after this fixture.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local Shared=game.ReplicatedStorage.Shared
local Progress=require(S.HeroProgressionService)
local Learning=require(Shared.Abilities.SkillLearning)
local Sasuke=require(S.SasukeAbilityService)
local Native=require(S.NarutoAbilityService)
local Dev=require(S.DeveloperCommandService)
local p=game.Players:GetPlayers()[1]
local checks=0
local function check(ok,message) assert(ok,message);checks+=1 end
local function now() return workspace:GetServerTimeNow() end
local dummy
local ok,err=xpcall(function()
 assert(p and p:GetAttribute("HeroId")=="Sasuke","select Sasuke first")
 local match=require(S.MatchService).GetState()
 assert(match.phase=="InProgress")
 match.nextWaveAt=now()+10000
 require(S.MinionAIService).Reset();require(S.JungleService).Stop()
 require(Shared.Config.TowerConfig).Range=0;require(S.TowerService).CancelAll()
 Dev.Execute(p,"level 30");Dev.Execute(p,"refresh")
 local profile=Progress.Get(p);profile.Learned.SasukeEyes=0;profile.SkillPoints=30
 local m=p.Character;local pool=Native.Get(p).pool
 for _,item in m:GetChildren() do if item:IsA("ForceField") then item:Destroy() end end
 dummy=Instance.new("Model");dummy.Name="EyesQA_Target"
 local root=Instance.new("Part");root.Name="HumanoidRootPart";root.Size=Vector3.new(2,4,2);root.Anchored=true;root.CanCollide=false;root.CFrame=m:GetPivot()*CFrame.new(0,0,-4);root.Parent=dummy
 local h=Instance.new("Humanoid");h.RequiresNeck=false;h.MaxHealth=100000;h.Health=100000;h.Parent=dummy
 dummy.PrimaryPart=root;dummy:SetAttribute("TeamId",if p:GetAttribute("TeamId")=="Blue" then "Red" else "Blue")
 dummy:SetAttribute("RoundId",match.roundId);dummy:SetAttribute("EntityKind","Minion");dummy.Parent=workspace
 require(S.FighterStateService).GetOrCreate(dummy)
 local function cast(id,target) return Sasuke.TryCast(p,id,0,now(),target) end
 check(not cast("Sharingan"),"unlearned toggle denied")
 for rank=1,4 do
  check(Learning.learn(profile,"SasukeEyes","Sasuke"),"learn eye rank "..rank)
  Progress.Publish(p);Dev.Execute(p,"refresh");task.wait(.15)
  if rank==1 then check(cast("Sharingan"),"activate rank I") end
  check(m:GetAttribute("SasukeMode")== (if rank>=3 then 2 else 1),"active eyes upgrade automatically")
  if rank>=2 then
   check(cast("SasukeGenjutsu",dummy),"cast genjutsu at rank "..rank)
   local duration=dummy:GetAttribute("SleepUntil")-now()
   check(math.abs(duration-(if rank>=3 then 4 else 3))<.1,"genjutsu duration follows active eyes")
  end
 end
 check(not Learning.learn(profile,"SasukeEyes","Sasuke") and profile.Learned.SasukeEyes==4,"Eternal cap")
 for _,id in {"Mangekyo","Amenotejikara","ChibakuTensei","PerfectSusanoo","EntonPull","OnyxChidori"} do check(not cast(id,root.Position),"retired path denied "..id) end
 Dev.Execute(p,"refresh")
 check(cast("Amaterasu",root.Position),"Amaterasu allowed with Mangekyo")
 local cd=Sasuke.Ready(p).Amaterasu
 check(cast("SusanooRibs"),"ribs enabled");check(m:GetAttribute("SusanooForm")==1,"ribs state")
 check(cast("SusanooRibs") and m:GetAttribute("SusanooForm")==0,"ribs toggle off without cooldown cost")
 check(cast("Susanoo"),"Susanoo allowed")
 check(cast("Sharingan"),"eye toggle off")
 check(m:GetAttribute("SasukeMode")==0 and m:GetAttribute("SusanooForm")==0,"off clears Susanoo")
 check(not cast("SasukeGenjutsu",dummy) and m:GetAttribute("SasukeMode")==0,"eye cooldown blocks automatic opening")
 task.wait(.55)
 check(not cast("Amaterasu",root.Position) and m:GetAttribute("SasukeMode")==0,"cooling technique leaves eyes closed")
 local before=pool.mana
 check(cast("SasukeGenjutsu",dummy) and m:GetAttribute("SasukeMode")==2,"genjutsu opens Eternal automatically")
 check(before-pool.mana==110,"charge technique plus eye once")
 check(Sasuke.Ready(p).Amaterasu==cd,"eye toggles cannot reset technique cooldown")
 Dev.Execute(p,"refresh")
 check(cast("CompleteSusanoo"),"complete form begins preparation")
 task.wait(3.2)
 check(m:GetAttribute("SusanooForm")==3,"complete form activates")
 check(cast("Sharingan") and m:GetAttribute("SusanooForm")==0,"off clears complete form")
 task.wait(.55);check(cast("Sharingan"),"reactivate for resource depletion")
 pool.mana=0;task.wait(.2)
 check(m:GetAttribute("SasukeMode")==0 and m:GetAttribute("SusanooForm")==0,"empty chakra turns eyes off")
 Dev.Execute(p,"refresh")
 profile.Learned.SasukeEyes=2;Progress.Publish(p)
end,debug.traceback)
if dummy then dummy:Destroy() end
workspace:SetAttribute("SasukeEyesQAStatus",if ok then "PASS" else "FAIL")
workspace:SetAttribute("SasukeEyesQAChecks",checks)
workspace:SetAttribute("SasukeEyesQAError",if ok then "" else tostring(err))
print("[SasukeEyesQA]",if ok then "PASS" else "FAIL",checks,err or "")
