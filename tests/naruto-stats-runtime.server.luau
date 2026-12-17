--!nocheck
-- Inject as a normal Script into a fresh Studio Play. Never included in releases.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local N=require(S.NarutoAbilityService);local Stats=require(S.CharacterStatsService)
local Progress=require(S.HeroProgressionService);local Dev=require(S.DeveloperCommandService)
local K=require(S.NarutoKcmService);local Kurama=require(S.NarutoKuramaService)
local Fighters=require(S.FighterStateService);local Combat=require(S.CombatService)
local Damage=require(S.DamageService);local Teams=require(S.TeamService)
local count=0;local serial=50000;local p;local m;local h;local enemy
local function check(ok,label) assert(ok,label);count+=1;workspace:SetAttribute("NarutoStatsChecks",count);workspace:SetAttribute("NarutoStatsStage",label) end
local function near(a,b) return math.abs(a-b)<.002 end
local function waitFor(fn,seconds) local untilAt=os.clock()+seconds;repeat if fn() then return end;task.wait(.04) until os.clock()>untilAt;error("timeout after "..tostring(workspace:GetAttribute("NarutoStatsStage"))) end
local function cast(id) task.wait(.22);serial+=1;local ok,why=N.TryCast(p,id,serial,workspace:GetServerTimeNow());check(ok,id..":"..tostring(why)) end
local function snapshot(hp,mp,attack,armor,speed,profile)
 task.wait(.2);local s=Stats.Get(p);local f=Fighters.Get(m)
 check(h.MaxHealth==hp and s.MaxHealth==hp,"actual capacity "..hp)
 check(s.MaxMana==mp and N.Get(p).pool.maximum==mp and m:GetAttribute("MaxMana")==mp,"mana capacity "..mp)
 check(near(s.Defense,armor) and near(s.WalkSpeed,speed/16) and near(h.WalkSpeed,speed/16),"armor and actual movement")
 check(f.profileId==profile and near(f.profile.Damage+s.AttackDamageBonus,attack),"attack ledger "..profile)
 check(p.HeroState:GetAttribute("MaxHealth")==hp and p.HeroState:GetAttribute("MaxMana")==mp and near(p.HeroState:GetAttribute("Defense"),armor),"HUD agrees")
end
local function regen(seconds,mpRate)
 h.Health=500;N.Get(p).pool.mana=400
 local start=os.clock();task.wait(seconds);local elapsed=os.clock()-start
 check(math.abs((h.Health-500)/elapsed-3.8)<.2,"measured HP regeneration")
 check(math.abs((N.Get(p).pool.mana-400)/elapsed-mpRate)<.25,"measured mana regeneration")
end
local function expireSage()
 local sage=N.Get(p).sage.active;if sage then sage.expiresAt=workspace:GetServerTimeNow()-.1 end
 waitFor(function()return N.Get(p).sage.active==nil end,2)
end
local ok,err=xpcall(function()
 waitFor(function()p=game.Players:GetPlayers()[1];return p and p:GetAttribute("HeroId")=="OrangeNinja" and p:GetAttribute("HeroChosenRound") and N.Get(p) and require(S.MatchService).GetState().phase=="InProgress"end,45)
 local match=require(S.MatchService).GetState();match.nextWaveAt=workspace:GetServerTimeNow()+10000
 require(S.MinionAIService).Reset();require(S.JungleService).Stop()
 local floor=Instance.new("Part");floor.Name="NarutoStatsQAFloor";floor.Anchored=true;floor.Size=Vector3.new(300,2,300);floor.Position=Vector3.new(-800,100,-800);floor.Parent=workspace
 m=p.Character;h=m.Humanoid;m.HumanoidRootPart:SetNetworkOwner(nil);m:PivotTo(CFrame.new(-800,104,-800));task.wait(.3)
 for _,v in m:GetChildren()do if v:IsA("ForceField")then v:Destroy()end end
 check(Progress.Get(p).Level==1,"fresh level1")
 for level=1,30 do
  check(Dev.Execute(p,"level "..level),"level command");task.wait(.12)
  local str=math.floor((160+14*(level-1))/10);local mp=1300+15*(13+level)
  check(h.MaxHealth==300+20*str,"live HP level "..level)
  check(N.Get(p).pool.maximum==mp and m:GetAttribute("MaxMana")==mp,"live mana level "..level)
 end
 Dev.Execute(p,"learnall");Dev.Execute(p,"refresh")
 snapshot(1420,1945,66,7.2,270,"OrangeNinja")
 check(Stats.Get(p).Strength==56 and Stats.Get(p).Agility==46 and Stats.Get(p).Intelligence==43,"source attributes")
 check(not m:FindFirstChild("Health") or not m.Health.Enabled,"percentage regeneration disabled")
 regen(2,2.16)
 -- Real admitted M1 into an unarmored enemy, including weapon random roll.
 enemy=Instance.new("Model");enemy.Name="NarutoStatEnemy";enemy:SetAttribute("EntityKind","Minion");enemy:SetAttribute("RoundId",match.roundId)
 local root=Instance.new("Part");root.Name="HumanoidRootPart";root.Size=Vector3.new(2,4,2);root.Anchored=true;root.CanCollide=false;root.Parent=enemy
 local hp=Instance.new("Humanoid");hp.RequiresNeck=false;hp.MaxHealth=100000;hp.Health=100000;hp.Parent=enemy;enemy.PrimaryPart=root;enemy.Parent=workspace
 root.CFrame=m.HumanoidRootPart.CFrame*CFrame.new(0,0,-3);Teams.RegisterNeutral(enemy);Fighters.GetOrCreate(enemy)
 for hit=1,3 do
  waitFor(function()return Fighters.Get(m).logic.nextAttackAt<workspace:GetServerTimeNow()end,3)
  local before=hp.Health;check(Combat.TryAttack(p,60000+hit,m)=="Started","real M1 admitted")
  local f=Fighters.Get(m);check(near(f.logic.nextAttackAt-f.logic.lastAttackAt,2/1.92),"server M1 source cadence")
  waitFor(function()return hp.Health<before end,2);local dealt=before-hp.Health
  check(dealt>=68-.01 and dealt<=72+.01,"real M1 68–72 damage")
 end
 local dealt=Damage.ApplyAttack(enemy,h,100)
 check(math.abs(dealt-100/1.432)<.01,"actual native armor reduction")
 enemy:Destroy();enemy=nil;task.wait(1.2)
 local profile=Progress.Get(p)
 for rank=1,3 do
  profile.Learned.SageMode=rank;Progress.Publish(p);Dev.Execute(p,"refresh");cast("SageMode")
  waitFor(function()return m:GetAttribute("SagePhase")=="Active"end,12)
  snapshot(({1570,1620,1720})[rank],1945,({76,96,116})[rank],({10.2,14.2,22.2})[rank],375,"OrangeNinja")
  expireSage();snapshot(1420,1945,66,7.2,270,"OrangeNinja")
 end
 for rank=1,2 do
  profile.Learned.KCM=rank;Progress.Publish(p);Dev.Execute(p,"refresh");cast("KCM")
  snapshot(1420,1345,({91,116})[rank],({12.2,17.2})[rank],({320,370})[rank],"NarutoKcm")
  check(near(N.Get(p).pool.mana,1345),"KCM keeps full chakra full")
  check(Fighters.Get(m).profile.AttackCooldown==1.8,"KCM native base cadence")
  if rank==2 then
   cast("SageMode");waitFor(function()return m:GetAttribute("SagePhase")=="Active"end,6)
   snapshot(1720,1345,166,32.2,475,"NarutoKcm")
  end
  N.Get(p).pool.mana=400;cast("KcmCancel")
  waitFor(function()return not m:GetAttribute("KcmActive")end,3)
  check(math.abs(N.Get(p).pool.mana-400*1945/1345)<4,"KCM exit keeps chakra percentage plus elapsed regeneration")
  if rank==2 then snapshot(1720,1945,116,22.2,375,"OrangeNinja");expireSage()end
  snapshot(1420,1945,66,7.2,270,"OrangeNinja")
 end
 Dev.Execute(p,"refresh");cast("KuramaForm")
 snapshot(3920,1945,156,27.2,375,"Kurama")
 check(near(N.Get(p).pool.regen,2.15),"full form base mana regeneration")
 cast("SageMode");waitFor(function()return m:GetAttribute("SagePhase")=="Active"end,6)
 snapshot(4220,1945,206,42.2,480,"Kurama")
 expireSage();snapshot(3920,1945,156,27.2,375,"Kurama")
 local beforeHP=h.Health;local beforeMP=N.Get(p).pool.mana
 check(Kurama.ObserveBuffRemoved(p,m:GetAttribute("LifeId"),m:GetAttribute("RoundId"),m:GetAttribute("KuramaCastId")),"native-style full form expiry")
 waitFor(function()return not m:GetAttribute("KuramaActive")end,2)
 snapshot(1420,1945,66,7.2,270,"OrangeNinja")
 check(math.abs(h.Health-beforeHP*1420/3920)<3 and N.Get(p).pool.mana<=beforeMP+3,"expiry preserves HP fraction")
 K.Remove(p);task.wait(.15);Dev.Execute(p,"refresh")
 -- Bind retained full-form balance, then explicitly reset development cooldown.
 serial+=1;local admitted,why=N.TryCast(p,"KuramaForm",serial,workspace:GetServerTimeNow())
 if not admitted then check(why=="Cooldown","retained form cooldown");Dev.Execute(p,"refresh");cast("KuramaForm")end
 check(Kurama.IsActive(p),"full form before death")
 h.Health=0;local old=m
 waitFor(function()return p.Character~=old and p.Character and p.Character:FindFirstChildOfClass("Humanoid") and N.Get(p) and N.Get(p).character==p.Character end,14)
 m=p.Character;h=m.Humanoid;m:PivotTo(CFrame.new(-800,104,-800));task.wait(.3)
 snapshot(1420,1945,66,7.2,270,"OrangeNinja")
 check(not m:GetAttribute("KuramaActive") and not m:GetAttribute("KcmActive") and m:GetAttribute("SagePhase")~="Active","respawn clears all form bonuses")
 regen(1.2,2.16);Dev.Execute(p,"refresh")
end,debug.traceback)
if enemy then enemy:Destroy()end
workspace:SetAttribute("NarutoStatsStatus",if ok then "PASS" else "FAIL")
workspace:SetAttribute("NarutoStatsError",if ok then "" else tostring(err))
print("[NarutoStatsQA]",if ok then "PASS" else "FAIL",count,err or "")
