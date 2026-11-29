--!nocheck
-- Inject as a normal Script in Studio only. Exercises the production ingress.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local N=require(S.NarutoAbilityService);local A=require(S.AbilityService);local K=require(S.NarutoKcmService)
local Dev=require(S.DeveloperCommandService);local Progress=require(S.HeroProgressionService)
local Learning=require(game.ReplicatedStorage.Shared.Abilities.SkillLearning)
local count=0;local serial=math.floor(os.clock()*1000)+10000;local target
local function check(ok,name) assert(ok,name);count+=1;workspace:SetAttribute("NarutoMenuChecks",count) end
local function waitFor(fn,seconds) local at=os.clock()+seconds;repeat if fn() then return end;task.wait(.05) until os.clock()>at;error("timeout") end
local ok,err=xpcall(function()
 local p=game.Players:GetPlayers()[1]
 waitFor(function()return require(S.MatchService).GetState().phase=="InProgress"end,35)
 local match=require(S.MatchService).GetState();match.nextWaveAt=workspace:GetServerTimeNow()+10000
 require(S.MinionAIService).Reset();require(S.JungleService).Stop()
 local function freshLife()
  p:LoadCharacterAsync();task.wait(.6)
  waitFor(function()return p.Character and N.Get(p).character==p.Character and p.Character:FindFirstChild("HumanoidRootPart")end,10)
  for _,f in p.Character:GetChildren()do if f:IsA("ForceField")then f:Destroy()end end
  Dev.Execute(p,"refresh");task.wait(.2);return p.Character
 end
 local m=freshLife();Dev.Execute(p,"level 30");Dev.Execute(p,"learnall");Dev.Execute(p,"refresh")
 local profile=Progress.Get(p);local points=profile.SkillPoints
 check(profile.Learned.KCM==2,"learnall stops at KCM II")
 check(not Learning.learn(profile,"KCM") and profile.SkillPoints==points,"rank III cannot spend skill points")
 check(not Dev.Execute(p,"rikudo") and not K.StudioEnableRikudo(p),"developer path also excludes Six Paths")
 check(not m:GetAttribute("HagoromoUnlocked") and (m:GetAttribute("KcmRank") or 0)~=3,"no Hagoromo or Rikudo grant")
 local function cast(id,value)
  task.wait(.38);serial+=1
  local accepted,why
  if value~=nil then accepted,why=A.TryCast(p,serial,p.Character,id,value) else accepted,why=A.TryCast(p,serial,p.Character,id) end
  workspace:SetAttribute("NarutoMenuLastCast",id..":"..tostring(accepted)..":"..tostring(why));return accepted,why
 end
 check(select(2,cast("RikudoHY",m.HumanoidRootPart.Position))=="Unsupported","HY denied at ingress")
 check(select(2,cast("RikudoHZ",m.HumanoidRootPart.Position))=="Unsupported","HZ denied at ingress")
 check(select(2,cast("MeditationToggle"))=="Unsupported","retired mode toggle denied")
 check(cast("ShadowClones"),"clone summon admitted")
 waitFor(function()return (m:GetAttribute("NativeCloneCount") or 0)>0 end,3)
 check(cast("CloneCommand","Hold"),"hold admitted")
 check(cast("CloneCommand","Follow"),"follow admitted")
 target=Instance.new("Model");target.Name="NarutoMenuTarget"
 target:SetAttribute("EntityKind","Minion");target:SetAttribute("RoundId",match.roundId)
 local r=Instance.new("Part");r.Name="HumanoidRootPart";r.Anchored=true;r.CanCollide=false;r.Size=Vector3.new(2,4,2);r.CFrame=m.HumanoidRootPart.CFrame*CFrame.new(0,0,-16);r.Parent=target
 local hp=Instance.new("Humanoid");hp.RequiresNeck=false;hp.MaxHealth=100000;hp.Health=100000;hp.Parent=target;target.PrimaryPart=r;target.Parent=workspace
 require(S.TeamService).RegisterNeutral(target);require(S.FighterStateService).GetOrCreate(target)
 check(cast("CloneCommand",target),"selected enemy attack admitted")
 check(not cast("CloneCommand",m),"friendly attack rejected")
 check(cast("CloneCommand","Hold"),"hold before manual summon spell test")
 check(cast("Gamakichi"),"Gamakichi admitted")
 waitFor(function()return (m:GetAttribute("GamakichiCount") or 0)>0 end,3)
 check(m:GetAttribute("GamakichiAdult")==true,"adult summon from rank ten")
 Dev.Execute(p,"refresh")
 waitFor(function()return workspace:GetServerTimeNow()>=(m:GetAttribute("SummonGestureUntil") or 0) end,2)
 check(cast("GamakichiOil",target),"manual oil admitted")
 waitFor(function()return require(S.GamakichiService).Get(p).spells.flight==nil end,3)
 local toad=require(S.GamakichiService).Get(p)
 check(cast("GamakichiChop",toad.root.Position+toad.root.CFrame.LookVector*5),"adult sword admitted")
 m=freshLife();check(cast("MeditationCast"),"meditation admitted")
 waitFor(function()return m:GetAttribute("SagePhase")=="Active" and (m:GetAttribute("MeditationCloneCount") or 0)>0 end,5)
 check(cast("MeditationRecall"),"recall admitted")
 waitFor(function()return m:GetAttribute("MeditationCloneCount")==0 end,2)
 check(m:GetAttribute("SagePhase")=="Active","recall preserves active sage")
 m=freshLife();check(cast("KCM"),"KCM admitted")
 waitFor(function()return m:GetAttribute("KcmActive")==true end,2)
 check(m:GetAttribute("KcmRank")==2 and K.RasenganGrant(p)~=nil,"KCM II owns branch grant")
 check(cast("KuramaConvert"),"chakra conversion admitted")
 check(cast("KcmCancel"),"KCM exit admitted")
 waitFor(function()return m:GetAttribute("KcmActive")==false end,2)
 check(K.RasenganGrant(p)==nil,"exit revokes charged branches")
 Dev.Execute(p,"refresh");check(cast("KuramaForm"),"full Kurama admitted")
 waitFor(function()return m:GetAttribute("KuramaActive")==true end,2)
 check(not cast("KCM"),"full Kurama cannot overlap KCM")
 m.Humanoid.Health=0;task.wait(.4)
 check(not require(S.NarutoKuramaService).IsActive(p),"death ends full form")
 m=freshLife()
 check(not m:GetAttribute("KcmActive") and not m:GetAttribute("KuramaActive") and not m:GetAttribute("RikudoActive"),"respawn restores normal kit")
 workspace:SetAttribute("NarutoMenuStatus","PASS")
end,debug.traceback)
if target then target:Destroy() end
if not ok then workspace:SetAttribute("NarutoMenuStatus","FAIL");workspace:SetAttribute("NarutoMenuError",tostring(err));warn(err)end
