--!nocheck
-- Studio-only production-ingress integration fixture; restart Play after running.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local A=require(S.AbilityService);local N=require(S.NarutoAbilityService)
local B=require(S.KuramaBombService);local K=require(S.NarutoKuramaService)
local Dev=require(S.DeveloperCommandService);local Fighters=require(S.FighterStateService);local Teams=require(S.TeamService)
local targets={};local checks=0;local serial=10000
local function check(ok,name) assert(ok,name);checks+=1;workspace:SetAttribute("BombChecks",checks) end
local function waitFor(fn,seconds) local t=os.clock()+seconds;repeat if fn() then return end;task.wait(.05) until os.clock()>t;error("timeout") end
local ok,err=xpcall(function()
 local p=game.Players:GetPlayers()[1]
 waitFor(function()return p and p:GetAttribute("HeroId")=="OrangeNinja" and p:GetAttribute("HeroChosenRound")~=nil and N.Get(p) and require(S.MatchService).GetState().phase=="InProgress"end,45)
 local match=require(S.MatchService).GetState();match.nextWaveAt=workspace:GetServerTimeNow()+10000
 require(S.MinionAIService).Reset();require(S.JungleService).Stop()
 Dev.Execute(p,"level 30");Dev.Execute(p,"learnall");task.wait(.3);Dev.Execute(p,"refresh")
 local m=p.Character;local root=m.HumanoidRootPart
 for _,v in m:GetChildren() do if v:IsA("ForceField") then v:Destroy() end end
 local dir=Vector3.new(1,0,0);local point=root.Position+dir*45
 local function cast(id,target)
  task.wait(.38);serial+=1
  local accepted,why
  if target~=nil then accepted,why=A.TryCast(p,serial,p.Character,id,target) else accepted,why=A.TryCast(p,serial,p.Character,id) end
  workspace:SetAttribute("BombLastCast",id..":"..tostring(accepted)..":"..tostring(why));return accepted,why
 end
 check(select(2,cast("KuramaBomb",point))=="Form","ordinary form denied")
 check(cast("KCM"),"KCM starts")
 check(select(2,cast("KuramaBomb",point))=="Form","KCM cannot use full-form bomb")
 check(cast("KcmCancel"),"KCM exits");Dev.Execute(p,"refresh")
 check(cast("KuramaForm"),"full form starts");task.wait(.2)
 check(K.ActiveCastId(p)~=nil,"private form grant")
 local function target(name,maxHp,kind,ally)
  local model=Instance.new("Model");model.Name=name;model:SetAttribute("EntityKind",kind);model:SetAttribute("RoundId",match.roundId)
  local r=Instance.new("Part");r.Name="HumanoidRootPart";r.Size=Vector3.new(2,4,2);r.Anchored=true;r.CanCollide=false;r.Position=root.Position+dir*40;r.Parent=model
  local hp=Instance.new("Humanoid");hp.RequiresNeck=false;hp.MaxHealth=maxHp;hp.Health=maxHp;hp.Parent=model;model.PrimaryPart=r;model.Parent=workspace
  if ally then model:SetAttribute("TeamId",Teams.GetId(m)) else Teams.RegisterNeutral(model) end
  Fighters.GetOrCreate(model);table.insert(targets,model);return model
 end
 local victim=target("BombEnemy",100000,"Minion",false)
 local ally=target("BombAlly",100000,"Minion",true)
 local small=target("BombSmall",200,"Minion",false)
 local tower=target("BombTower",100000,"Tower",false)
 local pool=N.Get(p).pool;pool.mana=0
 check(select(2,cast("KuramaBomb",point))=="Mana","insufficient mana rejected")
 Dev.Execute(p,"refresh");local before=pool.mana
 check(select(2,cast("KuramaBomb",root.Position+dir*300))=="Range","out of range denied")
 check(B.Ready(p)==0 and pool.mana>=before,"invalid cast spends nothing")
 check(cast("KuramaBomb",point),"ground-directed bomb accepted")
 check(math.abs(pool.mana-(pool.maximum-300))<1,"exact 300 mana debit")
 local ready=B.Ready(p);check(ready-workspace:GetServerTimeNow()>99,"100 second cooldown")
 check(B.Busy(p) and Fighters.Get(m).castLockUntil~=nil and m.Humanoid.WalkSpeed==0,"preparation locks movement and attacks")
 check(require(S.CombatService).TryAttack(p,50000,m)=="Rejected","M1 rejected during bomb preparation")
 check(select(2,cast("KuramaConvert"))=="Busy","preparation blocks other casts")
 local hp=m.Humanoid.Health;local expected=200+m.Humanoid.MaxHealth/10
 waitFor(function()return victim.Humanoid.Health<100000 end,5)
 check(math.abs((100000-victim.Humanoid.Health)-expected)<.01,"one source damage application")
 check(ally.Humanoid.Health==100000 and small.Humanoid.Health==200 and tower.Humanoid.Health==100000,"ally structure low-health-unit filters")
 check(m.Humanoid.Health>=hp,"caster not hit")
 check(not B.Busy(p) and m.Humanoid.WalkSpeed>0,"movement restored")
 check(select(2,cast("KuramaBomb",point))=="Cooldown","cooldown enforced")
 Dev.Execute(p,"refresh");local remaining=victim.Humanoid.Health
 check(cast("KuramaBomb",point),"second preparation starts")
 m.Humanoid.Health=0;task.wait(3.5)
 check(victim.Humanoid.Health==remaining and not B.Busy(p),"death cancels pending explosion")
 check(not K.IsActive(p),"death removes private form grant")
 p:LoadCharacterAsync();task.wait(.8)
 check(not p.Character:GetAttribute("KuramaActive"),"respawn restores ordinary form")
 check(B.Ready(p)>workspace:GetServerTimeNow() and p.Character:GetAttribute("Ready_KuramaBomb")==B.Ready(p),"death preserves cooldown")
 for _,v in p.Character:GetChildren() do if v:IsA("ForceField") then v:Destroy() end end
 Dev.Execute(p,"refresh");root=p.Character.HumanoidRootPart;point=root.Position+dir*45
 check(cast("KuramaForm"),"full form reentry")
 check(cast("KuramaBomb",point),"preparation before form exit")
 K.Remove(p);task.wait(3.5)
 check(not B.Busy(p) and not p.Character:GetAttribute("KuramaBombPreparingUntil"),"form exit cancels preparation")
 workspace:SetAttribute("BombStatus","PASS")
end,debug.traceback)
for _,model in targets do model:Destroy() end
if not ok then workspace:SetAttribute("BombStatus","FAIL");workspace:SetAttribute("BombError",tostring(err));warn(err) end
