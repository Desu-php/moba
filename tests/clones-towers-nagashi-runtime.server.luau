--!nocheck
-- Studio-only integration fixture; never referenced by release projects.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local Match=require(S.MatchService);local Dev=require(S.DeveloperCommandService)
local N=require(S.NarutoAbilityService);local Summons=require(S.NarutoSummonService)
local Fighters=require(S.FighterStateService);local Structures=require(S.StructureService)
local Teams=require(S.TeamService);local Stats=require(S.CharacterStatsService)
local count=0
local function check(name,ok) assert(ok,name);count+=1;workspace:SetAttribute("CloneNagashiQACount",count);print("[CloneNagashiQA] PASS "..name) end
local function waitFor(fn,timeout)
 local limit=os.clock()+timeout;repeat if fn() then return end;task.wait(.05) until os.clock()>limit;error("Timed out")
end
local ok,err=xpcall(function()
 waitFor(function()return #game.Players:GetPlayers()>0 and Match.GetState() and Match.GetState().phase=="InProgress" end,45)
 local match=Match.GetState();match.nextWaveAt=workspace:GetServerTimeNow()+10000
 require(S.MinionAIService).Reset();require(S.JungleService).Stop();require(game.ReplicatedStorage.Shared.Config.TowerConfig).Range=0;require(S.TowerService).CancelAll()
 local p=game.Players:GetPlayers()[1];Dev.Execute(p,"level 20")
 local Progress=require(S.HeroProgressionService);local Learning=require(game.ReplicatedStorage.Shared.Abilities.SkillLearning)
 local profile=Progress.Get(p);Learning.learn(profile,"Rasengan");Learning.learn(profile,"ShadowClones");Progress.Publish(p);Dev.Execute(p,"refresh")
 local m=p.Character;local root=m.HumanoidRootPart
 local floor=Instance.new("Part");floor.Name="CloneNagashiQAFloor";floor.Anchored=true;floor.Size=Vector3.new(200,2,200);floor.Position=Vector3.new(-800,100,-800);floor.Parent=workspace
 root:SetNetworkOwner(nil);m:PivotTo(CFrame.new(-800,104,-800));task.wait(.6)
 local origin=root.Position
 local enemyTeam;for _,id in Teams.GetActiveTeams() do if id~=p:GetAttribute("TeamId") then enemyTeam=id;break end end;assert(enemyTeam)
 local function actor(name,x,z,kind,team,tier)
  local model=Instance.new("Model");model.Name=name;model:SetAttribute("EntityKind",kind);model:SetAttribute("TeamId",team);model:SetAttribute("RoundId",match.roundId)
  model:SetAttribute("TowerTier",tier);model:SetAttribute("Lane","CloneQA");model:SetAttribute("IsDestroyed",false)
  local r=Instance.new("Part");r.Name="HumanoidRootPart";r.Anchored=true;r.CanCollide=kind=="Tower";r.Size=if kind=="Tower" then Vector3.new(5,6,5) else Vector3.new(2,4,2);r.Position=origin+Vector3.new(x,0,z);r.Parent=model
  local h=Instance.new("Humanoid");h.RequiresNeck=false;h.MaxHealth=10000;h.Health=10000;h.Parent=model;model.PrimaryPart=r;model.Parent=workspace
  if kind=="Tower" then Structures.Register(model) else Fighters.GetOrCreate(model) end
  return model
 end
 local tower=actor("QAEnemyTower",20,0,"Tower",enemyTeam,1)
 local protected=actor("QAProtectedTower",9,12,"Tower",enemyTeam,2)
 local allied=actor("QAAlliedTower",-9,12,"Tower",p:GetAttribute("TeamId"),1)
 local serial=100
 local function cast(id,target) serial+=1;return N.TryCast(p,id,serial,workspace:GetServerTimeNow(),target) end
 check("prepare empowered clones",cast("Rasengan"));task.wait(2.1);check("summon clones",cast("ShadowClones"))
 waitFor(function()return Summons.GetCount()>=3 end,4)
 waitFor(function()return tower.Humanoid.Health<10000 end,7)
 check("automatic tower attacks deal damage",tower.Humanoid.Health<10000)
 check("protected and allied towers untouched",protected.Humanoid.Health==10000 and allied.Humanoid.Health==10000)
 local payload=true;for _,r in Summons.GetAll() do if r.owner==p then payload=payload and r.clone.hasPayload;r.clone.expiresAt=workspace:GetServerTimeNow()+30 end end
 check("tower hits preserve Rasengan payload",payload)
 check("manual tower command",cast("CloneCommand",tower))
 check("protected command denied",not cast("CloneCommand",protected));check("allied command denied",not cast("CloneCommand",allied))
 local hp=tower.Humanoid.Health;task.wait(2.3);check("commanded tower continues taking damage",tower.Humanoid.Health<hp)
 check("Hold accepted",cast("CloneCommand","Hold"));task.wait(.15);hp=tower.Humanoid.Health;task.wait(2.2);check("Hold stops siege damage",tower.Humanoid.Health==hp)
 check("Follow accepted",cast("CloneCommand","Follow"));task.wait(.1);hp=tower.Humanoid.Health;task.wait(1);check("recall stops siege",tower.Humanoid.Health==hp)
 task.wait(1.5)
 local unit=actor("QAEnemyFighter",12,-3,"Minion",enemyTeam,nil)
 waitFor(function()for _,r in Summons.GetAll() do if r.owner==p and r.assignedTarget==unit then return true end end;return false end,3)
 check("nearby fighters preempt automatic siege",true)
 check("explicit tower overrides fighter",cast("CloneCommand",tower));task.wait(.2)
 local commanded=false;for _,r in Summons.GetAll() do if r.owner==p and r.assignedTarget==tower then commanded=true end end;check("tower command resolved outside fighter registry",commanded)
 tower:SetAttribute("IsDestroyed",true);task.wait(.4)
 local stale=false;for _,r in Summons.GetAll() do if r.owner==p and r.assignedTarget==tower then stale=true end end;check("destroyed tower released",not stale)
 Summons.ClearOwner(p)
 for _,model in {tower,protected,allied,unit} do Structures.Remove(model);Fighters.Remove(model);model:Destroy() end
 p:SetAttribute("HeroId","Sasuke");p:LoadCharacterAsync()
 waitFor(function()return p.Character and p.Character:FindFirstChild("HumanoidRootPart") and N.Get(p)end,10)
 task.wait(.5);m=p.Character;root=m.HumanoidRootPart;m:PivotTo(CFrame.new(-800,104,-800));task.wait(.5)
 Dev.Execute(p,"level 20");profile=Progress.Get(p)
 for _=1,2 do if (profile.Learned.SasukeLightning or 0)<2 then Learning.learn(profile,"SasukeLightning","Sasuke") end end
 Learning.learn(profile,"SasukeEyes","Sasuke")
 Progress.Publish(p);Dev.Execute(p,"refresh")
 local A=require(S.SasukeAbilityService);local h=m.Humanoid;local base=Stats.Get(p).WalkSpeed;local jump=h.JumpPower;local height=h.JumpHeight;local rotate=h.AutoRotate
 local function nagashi()Dev.Execute(p,"refresh");return A.TryCast(p,"ChidoriNagashi",1,workspace:GetServerTimeNow(),nil)end
 check("Nagashi starts",nagashi());local at=workspace:GetServerTimeNow();local start=root.Position
 check("immediate walk jump and turn lock",h.WalkSpeed==0 and h.JumpPower==0 and h.JumpHeight==0 and not h.AutoRotate)
 check("server controls movement",root:GetNetworkOwner()==nil)
 h:Move(Vector3.new(1,0,0),false);h.Jump=true;task.wait(.5)
 check("movement input cannot translate caster",((root.Position-start)*Vector3.new(1,0,1)).Magnitude<.15)
 Stats.SetLayer(m,"QASpeed",{health=0,armor=0,attack=0,speed=3});task.wait(.15);check("stat recalculation keeps lock",h.WalkSpeed==0)
 check("moving techniques blocked during Nagashi",not A.TryCast(p,"Chidori",2,workspace:GetServerTimeNow(),nil))
 Fighters.StunSpell(Fighters.Get(m),.25);task.wait(.4);check("short stun ending does not unlock channel",h.WalkSpeed==0)
 while workspace:GetServerTimeNow()<at+3.8 do task.wait(.05) end;check("locked for full active duration",h.WalkSpeed==0)
 task.wait(.35);check("movement restored with latest speed",math.abs(h.WalkSpeed-(base+3))<.01)
 check("jump and rotation restored",h.JumpPower==jump and h.JumpHeight==height and h.AutoRotate==rotate)
 Stats.SetLayer(m,"QASpeed",nil)
 check("Sharingan for mode exit case",A.TryCast(p,"Sharingan",3,workspace:GetServerTimeNow(),nil))
 check("second Nagashi",nagashi());task.wait(.2);check("mode exit accepted",A.TryCast(p,"SasukeModeOff",4,workspace:GetServerTimeNow(),nil));task.wait(.2)
 check("mode exit cannot unlock ongoing discharge",h.WalkSpeed==0);task.wait(3.8);check("mode exit does not leave movement stuck",h.WalkSpeed>0)
 check("third Nagashi",nagashi());local f=Fighters.Get(m);h.Health=0;task.wait(.3)
 check("death releases cast lock",not f.castLockUntil or f.castLockUntil<=workspace:GetServerTimeNow())
 p:LoadCharacterAsync();waitFor(function()return p.Character and p.Character~=m and p.Character:FindFirstChildOfClass("Humanoid")end,10);task.wait(.3)
 check("respawn can move",p.Character.Humanoid.WalkSpeed>0)
 floor:Destroy();workspace:SetAttribute("CloneNagashiQA","PASS")
end,debug.traceback)
if not ok then workspace:SetAttribute("CloneNagashiQA","FAIL");workspace:SetAttribute("CloneNagashiQAError",err);warn(err)end
