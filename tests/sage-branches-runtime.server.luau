--!nocheck
-- Real production adapters in Studio; isolated arena, never packaged in releases.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local N=require(S.NarutoAbilityService);local A=require(S.AbilityService)
local Match=require(S.MatchService);local Dev=require(S.DeveloperCommandService)
local Fighters=require(S.FighterStateService);local Teams=require(S.TeamService)
local Progress=require(S.HeroProgressionService);local Learn=require(game.ReplicatedStorage.Shared.Abilities.SkillLearning)
local Rules=require(game.ReplicatedStorage.Shared.Abilities.SageRasenganRules)
local count=0
local function check(name,ok) assert(ok,name);count+=1;workspace:SetAttribute("SageQACount",count);print("[SageQA] PASS "..name) end
local function waitFor(fn,seconds)
 local endAt=os.clock()+seconds;repeat if fn() then return end;task.wait(.03) until os.clock()>endAt;error("Timed out")
end
local ok,err=xpcall(function()
 waitFor(function()return Match.GetState().phase=="InProgress" and #game.Players:GetPlayers()>0 end,45)
 local p=game.Players:GetPlayers()[1];waitFor(function()return p.Character and N.Get(p) end,10)
 Match.GetState().nextWaveAt=workspace:GetServerTimeNow()+10000;require(S.MinionAIService).Reset();require(S.JungleService).Stop()
 require(game.ReplicatedStorage.Shared.Config.TowerConfig).Range=0;require(S.TowerService).CancelAll()
 Dev.Execute(p,"level 20");Dev.Execute(p,"nocd off")
 local profile=Progress.Get(p)
 for _,id in {"Rasengan","SageMode"} do for _=1,3 do if (profile.Learned[id] or 0)<3 then Learn.learn(profile,id) end end end
 Progress.Publish(p);Dev.Execute(p,"refresh")
 local m=p.Character;local root=m.HumanoidRootPart
 local floor=Instance.new("Part");floor.Name="SageQAFloor";floor.Size=Vector3.new(200,2,200);floor.Position=Vector3.new(-800,100,-800);floor.Anchored=true;floor.Parent=workspace
 m:PivotTo(CFrame.new(-800,104,-800));task.wait(.5)
 local origin=root.Position;local enemyTeam;for _,team in Teams.GetActiveTeams() do if team~=p:GetAttribute("TeamId") then enemyTeam=team;break end end
 local function actor(name,x,z,team,kind)
  local model=Instance.new("Model");model.Name=name;model:SetAttribute("TeamId",team);model:SetAttribute("RoundId",Match.GetState().roundId);model:SetAttribute("EntityKind",kind or "Minion")
  local r=Instance.new("Part");r.Name="HumanoidRootPart";r.Size=Vector3.new(2,4,2);r.Anchored=true;r.CanCollide=false;r.Position=origin+Vector3.new(x,0,z);r.Parent=model
  local h=Instance.new("Humanoid");h.RequiresNeck=false;h.MaxHealth=100000;h.Health=100000;h.Parent=model;model.PrimaryPart=r;model.Parent=workspace;Fighters.GetOrCreate(model);return model
 end
 local target=actor("SageQAEnemy",18,0,enemyTeam);local ally=actor("SageQAAlly",18,2,p:GetAttribute("TeamId"));local tower=actor("SageQATower",18,-2,enemyTeam,"Tower")
 local serial=1000
 local function cast(id,targetValue)
  task.wait(.36) -- Exercise ingress without tripping its three requests/second limiter.
  serial+=1;local accepted,reason
  if targetValue~=nil then accepted,reason=A.TryCast(p,serial,m,id,targetValue) else accepted,reason=A.TryCast(p,serial,m,id) end
  workspace:SetAttribute("SageLastCast",id..":"..tostring(accepted)..":"..reason);return accepted,reason
 end
 local function resetQ()
  local s=N.Get(p);s.q.active=nil;s.variants.choice=nil;Dev.Execute(p,"refresh");root.CFrame=CFrame.new(origin);root.AssemblyLinearVelocity=Vector3.zero;task.wait(.1)
 end
 check("Sage III learned",profile.Learned.SageMode==3)
 check("Sage accepted through ingress",cast("SageMode"));check("preparation locks walk",m.Humanoid.WalkSpeed==0)
 check("rank III preparation is four seconds",math.abs(N.Get(p).sage.active.readyAt-workspace:GetServerTimeNow()-4)<.3)
 waitFor(function()return m:GetAttribute("SagePhase")=="Active" end,5)
 check("Sage grants techniques",N.Get(p).sageTechniquesReady);check("Sage restores movement",m.Humanoid.WalkSpeed>0)
 check("independent aura lifetime",N.Get(p).sage.active.expiresAt-N.Get(p).sage.active.auraUntil==4)
 N.Get(p).sage.active.expiresAt+=90 -- Keep subsequent branch cases independent of elapsed QA time.
 check("no direct strike without charge",not cast("SageRasenganStrike",target))
 check("prepare Sage Rasengan",cast("Rasengan"));task.wait(2.1)
 local mana=N.Get(p).pool.mana
 check("ally strike refused",not cast("SageRasenganStrike",ally));check("invalid target keeps charge",N.Get(p).q.active~=nil and N.Get(p).pool.mana>=mana)
 check("strike accepted",cast("SageRasenganStrike",target));check("strike consumes charge",N.Get(p).q.active==nil);check("strike closes distance",(root.Position-target.HumanoidRootPart.Position).Magnitude<4)
 check("strike locks caster",m.Humanoid.WalkSpeed==0);check("strike is delayed",target.Humanoid.Health==100000)
 task.wait(1.65);check("strike damages chosen enemy",target.Humanoid.Health<100000);check("strike restores walking",m.Humanoid.WalkSpeed>0)
 resetQ();check("prepare Odama source",cast("Rasengan"));check("upgrade Odama",cast("Odama"));task.wait(2.1)
 local pulses=0;local first=0
 local conn=N.Visual.Event:Connect(function(e) if e.kind=="SageChoPulse" then if e.initial then first+=1 else pulses+=1 end end end)
 check("Cho point accepted",cast("ChoOdama",origin+Vector3.new(18,0,0)));check("Cho locks caster",m.Humanoid.WalkSpeed==0)
 task.wait(5.35);conn:Disconnect()
 check("Cho impact once",first==1);check("Cho exactly eight pulses",pulses==8);check("Cho unlocks",m.Humanoid.WalkSpeed>0)
 check("area excludes allies",ally.Humanoid.Health==100000);check("area excludes towers",tower.Humanoid.Health==100000)
 check("Cho requires level16",not Rules.allowed("ChoOdama","Odama","Holding",10,9,25,15,true))
 check("Cho nine second window",not Rules.allowed("ChoOdama","Odama","Holding",18,9,25,20,true))
 resetQ();check("book source",cast("Rasengan"));check("Sage X opens book",cast("Rasenshuriken"));local s=N.Get(p)
 check("book is not prepared projectile",s.q.active.variant=="SageShurikenBook" and math.abs(s.q.active.expiresAt-s.q.active.startedAt-59)<.01)
 check("book cannot throw",not cast("RasenshurikenThrow",target))
 s.pool.mana=100;check("pair needs500",not cast("RasenRenShuriken"));check("failed pair preserves book",s.q.active.variant=="SageShurikenBook")
 s.pool.mana=1200;check("paired selection",cast("RasenRenShuriken"));check("pair debits500",s.pool.mana>=700 and s.pool.mana<705)
 check("paired preparing",s.q.active.variant=="RasenRenShuriken");check("alternative locked after selection",not cast("SageRasenshuriken"))
 task.wait(1.6);local flights=0;local areas=0;local growth=0
 conn=N.Visual.Event:Connect(function(e) if e.kind=="RasenshurikenFlight" and e.paired then flights+=1 elseif e.kind=="RasenshurikenDetonate" then areas+=1;growth=e.growthTicks end end)
 local health=target.Humanoid.Health;local selfHealth=m.Humanoid.Health
 check("paired throw",cast("RasenshurikenThrow",target));check("throw consumes pair",s.q.active==nil)
 task.wait(4.5);conn:Disconnect();check("one paired flight",flights==1);check("one shared area",areas==1 and growth==30)
 check("paired damages enemy",target.Humanoid.Health<health);check("throw has no self damage",m.Humanoid.Health==selfHealth)
 resetQ();check("normal book source",cast("Rasengan"));check("normal book",cast("Rasenshuriken"));check("normal selection",cast("SageRasenshuriken"));task.wait(1.6)
 check("normal projectile ready",s.q.active.variant=="Rasenshuriken" and s.q.active.sagePrepared==true)
 check("normal throw",cast("RasenshurikenThrow",target));task.wait(4.5)
 resetQ();check("expiry book source",cast("Rasengan"));check("expiry book",cast("Rasenshuriken"));s.sage.active.expiresAt=workspace:GetServerTimeNow();task.wait(.15)
 check("expiry removes grant",not s.sageTechniquesReady);check("expired Sage cannot select pair",not cast("RasenRenShuriken"))
 resetQ();check("ordinary Q",cast("Rasengan"));check("ordinary X remains direct",cast("Rasenshuriken"));check("ordinary has no book",s.q.active.variant=="Rasenshuriken")
 task.wait(1.6);resetQ();check("restart Sage",cast("SageMode"));task.wait(4.2);resetQ();check("death fixture Q",cast("Rasengan"));task.wait(2.1)
 check("death fixture strike",cast("SageRasenganStrike",target));health=target.Humanoid.Health;m.Humanoid.Health=0;task.wait(1.7)
 check("death cancels delayed damage",target.Humanoid.Health==health)
 for _,model in {target,ally,tower} do Fighters.Remove(model);model:Destroy() end;floor:Destroy()
end,debug.traceback)
workspace:SetAttribute("SageQA",if ok then "PASS" else "FAIL");workspace:SetAttribute("SageQAError",if ok then "" else tostring(err))
if not ok then warn(err) else print("[SageQA] PASS "..count) end
