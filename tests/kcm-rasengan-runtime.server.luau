--!nocheck
-- Inject into a Studio play session only; never included in release projects.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local N=require(S.NarutoAbilityService);local A=require(S.AbilityService);local K=require(S.NarutoKcmService)
local Dev=require(S.DeveloperCommandService);local Match=require(S.MatchService);local F=require(S.FighterStateService)
local Throw=require(S.RasenshurikenThrowService);local Teams=require(S.TeamService)
local count=0
local function check(name,ok) assert(ok,name);count+=1;print("[KcmRasenganQA] PASS "..name);workspace:SetAttribute("KcmRasenganQAChecks",count) end
local function waitFor(fn,seconds) local untilAt=os.clock()+seconds;repeat if fn() then return end;task.wait(.03) until os.clock()>untilAt;error("QA wait timeout") end
local ok,err=xpcall(function()
 waitFor(function()return Match.GetState() and #game.Players:GetPlayers()>0 end,20)
 workspace:SetAttribute("DeveloperSoloMode",true);waitFor(function()return Match.GetState().phase=="InProgress"end,45)
 local match=Match.GetState();match.nextWaveAt=workspace:GetServerTimeNow()+10000
 require(S.MinionAIService).Reset();require(S.JungleService).Stop();require(game.ReplicatedStorage.Shared.Config.TowerConfig).Range=0;require(S.TowerService).CancelAll()
 local p=game.Players:GetPlayers()[1]
 K.Remove(p);p:SetAttribute("HeroId","OrangeNinja");p:LoadCharacterAsync()
 waitFor(function()return p.Character and N.Get(p) and p.Character:FindFirstChild("HumanoidRootPart") and require(S.HeroProgressionService).Get(p)end,20)
 check("level20",Dev.Execute(p,"level 20"))
 local profile=require(S.HeroProgressionService).Get(p);local Learning=require(game.ReplicatedStorage.Shared.Abilities.SkillLearning)
 check("learn KCM I",Learning.learn(profile,"KCM"));check("learn KCM II",Learning.learn(profile,"KCM"))
 for i=1,3 do check("learn Rasengan "..i,Learning.learn(profile,"Rasengan")) end
 require(S.HeroProgressionService).Publish(p);Dev.Execute(p,"nocd off");task.wait(.5)
 local m=p.Character;local root=m.HumanoidRootPart;local session=N.Get(p)
 local floor=Instance.new("Part");floor.Name="KcmQAFloor";floor.Anchored=true;floor.Size=Vector3.new(300,2,300);floor.Position=Vector3.new(-800,100,-800);floor.Parent=workspace
 root:SetNetworkOwner(nil);root.CFrame=CFrame.lookAt(Vector3.new(-800,104,-800),Vector3.new(-700,104,-800));task.wait(.5)
 for _,v in m:GetChildren() do if v:IsA("ForceField") then v:Destroy() end end
 local origin=root.Position
 local function dummy(name,x,z)
  local model=Instance.new("Model");model.Name=name;model:SetAttribute("EntityKind","Minion");model:SetAttribute("RoundId",match.roundId)
  local r=Instance.new("Part");r.Name="HumanoidRootPart";r.Anchored=true;r.CanCollide=false;r.Size=Vector3.new(2,4,2);r.Position=origin+Vector3.new(x,0,z);r.Color=Color3.fromRGB(198,70,64);r.Parent=model
  local h=Instance.new("Humanoid");h.RequiresNeck=false;h.MaxHealth=100000;h.Health=100000;h.Parent=model;model.PrimaryPart=r;model.Parent=workspace
  Teams.RegisterNeutral(model);F.GetOrCreate(model);return model
 end
 local target=dummy("KcmQAChosenTarget",55,0);local bystander=dummy("KcmQAOtherEnemy",20,0)
 local serial=1000
 local function cast(id,targetValue)
  serial+=1;local accepted,reason
  if targetValue~=nil then accepted,reason=A.TryCast(p,serial,m,id,targetValue) else accepted,reason=A.TryCast(p,serial,m,id) end
  if not accepted then print("[KcmRasenganQA] rejected "..id..": "..tostring(reason)) end;return accepted,reason
 end
 local function fresh()
  require(game.ReplicatedStorage.Shared.Abilities.RasenganState).cancel(session.q)
  require(game.ReplicatedStorage.Shared.Abilities.RasenganVariants).cancel(session.variants)
  session.target=nil;session.selfControlUntil=0;session.preparationStunned=false
  local f=F.Get(m);f.logic=require(game.ReplicatedStorage.Shared.Combat.CombatState).new();m:SetAttribute("AbilityId","")
  Dev.Execute(p,"refresh");task.wait(.12)
 end
 Dev.Execute(p,"refresh");check("KCM II real entry",cast("KCM"));check("private KCM grant",K.RasenganGrant(p)~=nil)
 fresh();check("Q available in KCM",cast("Rasengan"));check("Q to KCM branch",cast("Odama"));check("book not melee Odama",session.q.active.variant=="KcmRasenganBook")
 task.wait(1.1);check("planetary selection",cast("PlanetaryRasengan"));check("planetary 100s cooldown",N.Ready(p).PlanetaryRasengan>workspace:GetServerTimeNow()+99)
 task.wait(1.15);check("planetary held",session.q.active and session.q.active.phase=="Holding" and m:GetAttribute("RasenganVariant")=="PlanetaryRasengan")
 check("sibling blocked after selection",not cast("RasenRangan",target))
 target:PivotTo(CFrame.new(root.Position+root.CFrame.LookVector*4));local planetaryHp=target.Humanoid.Health
 check("planetary real melee attack",require(S.CombatService).TryAttack(p,1,m)=="Started")
 task.wait(1.1)
 check("planetary exact damage without extra M1",math.abs((planetaryHp-target.Humanoid.Health)-(350+4*select(2,N.GetStats(p))))<.1)
 check("planetary charge consumed",session.q.active==nil)
 fresh();check("Q for clone",cast("Rasengan"));task.wait(2.15)
 local hp=target.Humanoid.Health;target:PivotTo(CFrame.new(origin+Vector3.new(25,0,0)))
 check("clone target cast",cast("RasenRangan",target));check("clone consumes held charge",session.q.active==nil)
 task.wait(2);check("clone deals source formula",math.abs((hp-target.Humanoid.Health)-(350+4*select(2,N.GetStats(p))))<.1)
 fresh();check("Q for pull",cast("Rasengan"));task.wait(2.15)
 target:PivotTo(CFrame.new(origin+Vector3.new(20,0,0)));hp=target.Humanoid.Health
 check("pull cast",cast("RasenKyugan"));task.wait(1.75);check("pull damage",target.Humanoid.Health<hp)
 check("shared pull wave cooldown",N.Ready(p).RasenKyugan==N.Ready(p).RasenRampage)
 local events={};local connection=Throw.Visual.Event:Connect(function(msg)table.insert(events,msg)end)
 local function eventCount(kind) local n=0;for _,e in events do if e.kind==kind then n+=1 end end;return n end
 local function prepare()
  fresh();check("Q for RS",cast("Rasengan"));check("RS upgrade in KCM",cast("Rasenshuriken"));task.wait(1.65)
  check("RS ready",session.q.active and session.q.active.phase=="Holding");table.clear(events)
 end
 prepare();local mana=session.pool.mana
 check("point target rejected",not cast("RasenshurikenThrow",origin+Vector3.new(60,0,0)))
 check("invalid target keeps charge",session.q.active~=nil and session.pool.mana>=mana)
 target:PivotTo(CFrame.new(origin+Vector3.new(70,0,0)));bystander:PivotTo(CFrame.new(origin+Vector3.new(20,0,0)))
 check("unit throw accepted",cast("RasenshurikenThrow",target));check("throw CD30",N.Ready(p).RasenshurikenThrow>workspace:GetServerTimeNow()+29)
 check("repeat blocked",not cast("RasenshurikenThrow",target));task.wait(.45)
 check("bystander does not detonate",eventCount("RasenshurikenDetonate")==0)
 task.wait(.6);check("chosen target detonates once",eventCount("RasenshurikenDetonate")==1)
 local health=m.Humanoid.Health;task.wait(.4);check("ranged no self damage",m.Humanoid.Health>=health)
 Throw.Reset()
 prepare();target:PivotTo(CFrame.new(origin+Vector3.new(90,0,0)));check("miss throw",cast("RasenshurikenThrow",target));task.wait(.26)
 target:PivotTo(CFrame.new(origin+Vector3.new(90,0,90)));task.wait(2.1)
 check("KCM miss returns without explosion",eventCount("RasenshurikenDetonate")==0 and eventCount("RasenshurikenFlightEnd")==1)
 prepare();target:PivotTo(CFrame.new(origin+Vector3.new(90,0,0)));check("return hit throw",cast("RasenshurikenThrow",target));task.wait(.26)
 target:PivotTo(CFrame.new(origin+Vector3.new(90,0,90)));task.wait(1.05);target:PivotTo(CFrame.new(origin+Vector3.new(55,0,0)));task.wait(.8)
 check("return path can hit chosen target",eventCount("RasenshurikenDetonate")==1);Throw.Reset()
 prepare();target:PivotTo(CFrame.new(origin+Vector3.new(90,0,0)));check("throw before exit",cast("RasenshurikenThrow",target));check("exit KCM",cast("KcmCancel"));task.wait(.4)
 check("exit cancels pending flight",eventCount("RasenshurikenDetonate")==0 and K.RasenganGrant(p)==nil)
 fresh();m:SetAttribute("KcmActive",true);m:SetAttribute("KcmRank",2)
 check("fake attributes do not grant branches",not cast("PlanetaryRasengan"));m:SetAttribute("KcmActive",false);m:SetAttribute("KcmRank",0)
 -- Non-KCM adapter retains endpoint detonation, and caster state is not global.
 Throw.Reset();table.clear(events);target:PivotTo(CFrame.new(origin+Vector3.new(90,0,0)))
 check("non KCM flight",Throw.Begin(m,target,workspace:GetServerTimeNow(),function()return 100 end,function()return true end,false))
 task.wait(.26);target:PivotTo(CFrame.new(origin+Vector3.new(90,0,90)));task.wait(1.05)
 check("non KCM miss endpoint blast",eventCount("RasenshurikenDetonate")==1)
 for _,e in events do if e.kind=="RasenshurikenDetonate" then check("A0I3 radius250",e.radius==250/16) end end
 Throw.Reset();table.clear(events)
 local peer=dummy("KcmQAPeerCaster",0,45);Teams.RemoveNeutral(peer);peer:SetAttribute("TeamId",p:GetAttribute("TeamId"))
 local peerTarget=dummy("KcmQAPeerTarget",65,45);target:PivotTo(CFrame.new(origin+Vector3.new(65,0,0)))
 local firstValid=true
 check("concurrent first",Throw.Begin(m,target,workspace:GetServerTimeNow(),function()return 100 end,function()return firstValid end,true))
 check("concurrent second",Throw.Begin(peer,peerTarget,workspace:GetServerTimeNow(),function()return 100 end,function()return true end,true))
 firstValid=false;task.wait(1.05)
 check("one cancellation does not cancel peer",eventCount("RasenshurikenFlightEnd")==1 and eventCount("RasenshurikenDetonate")==1)
 Throw.Reset();peer:Destroy();peerTarget:Destroy()
 connection:Disconnect();fresh();check("reenter KCM",cast("KCM"));task.wait(.2);check("prepare visual Q",cast("Rasengan"));task.wait(2.1);check("prepare visual planetary",cast("PlanetaryRasengan"));task.wait(1.1)
 -- Review-only hold extension; the production duration was checked above.
 if session.q.active then session.q.active.expiresAt=workspace:GetServerTimeNow()+90 end
 workspace:SetAttribute("KcmRasenganQA","PASS")
end,debug.traceback)
if not ok then workspace:SetAttribute("KcmRasenganQA","FAIL");workspace:SetAttribute("KcmRasenganQAError",err);warn(err)end
