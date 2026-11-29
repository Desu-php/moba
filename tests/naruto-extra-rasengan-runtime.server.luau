--!nocheck
-- Run as a real server Script in Studio; never included by a release project.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local N=require(S.NarutoAbilityService);local A=require(S.AbilityService)
local Extra=require(S.NarutoExtraRasenganService);local K=require(S.NarutoKcmService)
local Dev=require(S.DeveloperCommandService);local Match=require(S.MatchService)
local F=require(S.FighterStateService);local Teams=require(S.TeamService)
local Menu=require(game.ReplicatedStorage.Shared.Abilities.NarutoMenu)
local count=0;local player;local floor;local actors={};local connections={}
local events={};local source;local root;local session;local basePosition
local serial=math.max(2000000,workspace:GetAttribute("NarutoQARequestSerial") or 0)
workspace:SetAttribute("ExtraRasenganStatus","RUNNING");workspace:SetAttribute("ExtraRasenganChecks",0);workspace:SetAttribute("ExtraRasenganError","")
local function now()return workspace:GetServerTimeNow()end
local function check(name,value)
 assert(value,name);count+=1;workspace:SetAttribute("ExtraRasenganChecks",count);print("[ExtraRasenganQA] PASS "..name)
end
local function waitFor(fn,seconds,label)
 local limit=os.clock()+seconds;repeat if fn() then return end;task.wait(.03)until os.clock()>limit;error("Timeout: "..(label or "condition"))
end
local function cast(id,target)
 task.wait(.36) -- Use the production ingress and its rate limiter.
 serial+=1;workspace:SetAttribute("NarutoQARequestSerial",serial)
 if session then require(game.ReplicatedStorage.Shared.Abilities.NarutoResources).update(session.pool,now())end
 local before=session and session.pool.mana or 0
 local ok,reason
 if target~=nil then ok,reason=A.TryCast(player,serial,source,id,target)else ok,reason=A.TryCast(player,serial,source,id)end
 workspace:SetAttribute("ExtraRasenganLastCast",id..":"..tostring(ok)..":"..tostring(reason))
 return ok,reason,before-(session and session.pool.mana or before)
end
local origin=Vector3.new(-1150,144,-1150)
local function spawnFresh()
 K.Remove(player);player:SetAttribute("HeroId","OrangeNinja");player:LoadCharacterAsync()
 waitFor(function()
  local m=player.Character;local s=N.Get(player)
  return m and s and s.character==m and m:FindFirstChild("HumanoidRootPart") and F.Get(m)
 end,15,"Naruto life bound")
 source=player.Character;root=source.HumanoidRootPart;session=N.Get(player)
 if not basePosition then basePosition=root.CFrame end
 check("level30",Dev.Execute(player,"level 30"));check("learn all non-Six-Paths ranks",Dev.Execute(player,"learnall"))
 Dev.Execute(player,"nocd off");Dev.Execute(player,"refresh")
 for _,v in source:GetChildren()do if v:IsA("ForceField")then v:Destroy()end end
 root:SetNetworkOwner(nil);root.CFrame=CFrame.lookAt(origin,origin+Vector3.new(1,0,0));root.AssemblyLinearVelocity=Vector3.zero
 task.wait(.5);origin=root.Position
end
local function actor(name,offset,ally)
 local m=Instance.new("Model");m.Name=name;m:SetAttribute("RoundId",Match.GetState().roundId);m:SetAttribute("EntityKind","Minion")
 local part=Instance.new("Part");part.Name="HumanoidRootPart";part.Size=Vector3.new(2,4,2);part.Anchored=true;part.CanCollide=false;part.Position=origin+offset;part.Parent=m
 local hp=Instance.new("Humanoid");hp.RequiresNeck=false;hp.MaxHealth=100000;hp.Health=100000;hp.Parent=m
 m.PrimaryPart=part;m.Parent=workspace
 if ally then m:SetAttribute("TeamId",player:GetAttribute("TeamId"))else Teams.RegisterNeutral(m)end
 F.GetOrCreate(m);table.insert(actors,m);return m
end
local function move(m,offset)
 m.HumanoidRootPart.Anchored=true;m.HumanoidRootPart.AssemblyLinearVelocity=Vector3.zero;m:PivotTo(CFrame.new(root.Position+offset))
end
local function freshQ()
 -- Only dispose this fixture's previous charge. New admissions still use real preparation.
 session.q.active=nil;session.variants.choice=nil;session.target=nil
 Dev.Execute(player,"refresh")
 waitFor(function()local f=F.Get(source);return f and f.logic.mode=="Idle" and session.selfControlUntil<=now() and not Extra.Busy(player)end,4,"caster free")
 root.CFrame=CFrame.lookAt(root.Position,root.Position+Vector3.new(1,0,0));task.wait(.15)
end
local function prepareBase()
 freshQ();check("prepare ordinary charge through ingress",cast("Rasengan"))
 waitFor(function()return session.q.active and session.q.active.phase=="Holding"end,3,"Rasengan ready")
end
local function enterKcm()
 Dev.Execute(player,"refresh");check("KCM II entry",cast("KCM"))
 waitFor(function()return K.ActiveRank(player)==2 and K.RasenganGrant(player)~=nil end,2,"KCM II grant")
end
local function eventCount(kind)
 local n=0;for _,e in events do if e.kind==kind then n+=1 end end;return n
end
local function noQThrow()
 local entries=Menu.entries(1,{rasengan=3,clones=4,gama=10,sageRank=3,kcmRank=2,level=30,sage=session.sageTechniquesReady,kcm=K.ActiveRank(player)>0,
  kurama=false,held=true,variant="Rasenshuriken",adult=false,meditation=0,phase="Holding",enlarged=true,headReady=false,cloakCount=0,threeHead=false})
 for _,entry in entries do if entry.key=="Q" or entry.id=="RasenshurikenThrow" then return false end end
 return true
end
local ok,err=xpcall(function()
 waitFor(function()return #game.Players:GetPlayers()>0 and Match.GetState() and Match.GetState().phase=="InProgress"end,50,"active match")
 player=game.Players:GetPlayers()[1]
 floor=Instance.new("Part");floor.Name="ExtraRasenganQAFloor";floor.Anchored=true;floor.Size=Vector3.new(330,2,330);floor.Position=Vector3.new(-1150,140,-1150);floor.Parent=workspace
 spawnFresh()
 local target=actor("ExtraQASelected",Vector3.new(70,0,0));local blocker=actor("ExtraQAInterceptor",Vector3.new(20,0,0));local ally=actor("ExtraQAAlly",Vector3.new(20,0,3),true)
 table.insert(connections,N.Visual.Event:Connect(function(e)if e.source==source or e.kind=="RasenshurikenFlight" then table.insert(events,e)end end))
 enterKcm();prepareBase()
 local charge=session.q.active
 local accepted,_,spent=cast("MiniRasenshuriken",target.HumanoidRootPart.Position)
 check("mini rejects ground point",not accepted);check("invalid mini costs no mana",math.abs(spent)<.01);check("invalid mini preserves charge",session.q.active==charge)
 local hp=blocker.Humanoid.Health;local chosenHp=target.Humanoid.Health;local allyHp=ally.Humanoid.Health;local speed=F.GetWalkSpeed(blocker)
 accepted,_,spent=cast("MiniRasenshuriken",target)
 check("mini accepted",accepted);check("mini exact120 debit",math.abs(spent-120)<.01);check("mini retains prepared book charge",session.q.active==charge)
 check("mini CD60",Extra.Ready(player).MiniRasenshuriken>now()+59)
 waitFor(function()return blocker.Humanoid.Health<hp end,3,"mini first interceptor hit")
 local strength=select(2,N.GetStats(player))
 check("mini publishes slow",(blocker:GetAttribute("MiniRasenshurikenSlowUntil")or 0)>now())
 check("mini movement multiplier",math.abs(blocker.Humanoid.WalkSpeed-speed*.6)<.05)
 check("mini burst event once",eventCount("ExtraRasenganBurst")==1)
 waitFor(function()return eventCount("ExtraRasenganEnd")>=1 end,3,"mini damage complete")
 check("mini exact20 pulse damage",math.abs((hp-blocker.Humanoid.Health)-(200+2*strength))<.2)
 check("mini intercepted before distant chosen target",target.Humanoid.Health==chosenHp)
 check("mini excludes ally",ally.Humanoid.Health==allyHp)
 accepted,_,spent=cast("MiniRasenshuriken",target)
 check("mini cooldown rejects second cast",not accepted);check("cooldown failure no debit",math.abs(spent)<.01)
 -- A0HQ's charge is converted to ACf3 rather than manufacturing a second hit.
 move(blocker,Vector3.new(0,0,70));move(target,Vector3.new(20,0,0))
 check("prepare planetary from retained charge",cast("PlanetaryRasengan"))
 waitFor(function()return session.q.active and session.q.active.variant=="PlanetaryRasengan" and session.q.active.phase=="Holding"end,2,"planetary ready")
 charge=session.q.active;accepted,_,spent=cast("PlanetaryRasenganAim",ally)
 check("directed planetary rejects ally",not accepted and math.abs(spent)<.01 and session.q.active==charge)
 target.HumanoidRootPart.CanCollide=true;target.HumanoidRootPart.Anchored=false;target.HumanoidRootPart:SetNetworkOwner(nil)
 hp=target.Humanoid.Health;local start=target.HumanoidRootPart.Position
 accepted,_,spent=cast("PlanetaryRasenganAim",target)
 check("directed planetary accepted",accepted);check("directed planetary consumes charge",session.q.active==nil)
 check("directed planetary mana0 CD10",math.abs(spent)<.01 and Extra.Ready(player).PlanetaryRasenganAim>now()+9)
 check("planetary damage delayed",target.Humanoid.Health==hp)
 waitFor(function()return target.Humanoid.Health<hp end,2,"planetary impact")
 check("planetary exact delayed formula",math.abs((hp-target.Humanoid.Health)-(350+4*select(2,N.GetStats(player))))<.2)
 check("planetary moves victim forward",target.HumanoidRootPart.Position.X-start.X>18)
 move(target,Vector3.new(110,0,0));target.HumanoidRootPart.CanCollide=false
 -- The exit must invalidate the already-released projectile.
 prepareBase();table.clear(events);hp=target.Humanoid.Health
 check("mini before form exit",cast("MiniRasenshuriken",target));task.wait(.55)
 check("exit KCM through ingress",cast("KcmCancel"));waitFor(function()return K.ActiveRank(player)==0 end,2,"KCM ended")
 task.wait(.2);check("form exit cancels mini",eventCount("ExtraRasenganEnd")==1 and eventCount("ExtraRasenganBurst")==0 and target.Humanoid.Health==hp)
 -- Ordinary enlargement: debit once, retain same charge, no implicit throw.
 freshQ();check("ordinary RS source",cast("Rasengan"));check("ordinary RS selection",cast("Rasenshuriken"))
 waitFor(function()return session.q.active and session.q.active.phase=="Holding"end,2,"ordinary RS ready")
 charge=session.q.active;local expires=charge.expiresAt;session.pool.mana=100
 accepted,_,spent=cast("RasenshurikenEnlarge")
 check("enlarge rejects insufficient mana",not accepted and charge.shurikenUpgradeBase==nil and math.abs(spent)<.01)
 session.pool.mana=600;table.clear(events);accepted,_,spent=cast("RasenshurikenEnlarge")
 check("ordinary enlarge accepted",accepted);check("enlarge exactly200 debit",math.abs(spent-200)<.01)
 check("ordinary enlargement snapshot520",charge.shurikenUpgradeBase==520)
 check("enlarge retains object and deadline",session.q.active==charge and charge.expiresAt==expires and charge.variant=="Rasenshuriken")
 check("enlarge no automatic throw",eventCount("RasenshurikenFlight")==0)
 check("holding menu has no Q throw",noQThrow())
 task.wait(.6);accepted,_,spent=cast("RasenshurikenEnlarge")
 check("second enlarge refused without debit",not accepted and math.abs(spent)<.01)
 -- Real rankIII Sage entry and its book's ordinary A0I3 selection.
 freshQ();check("Sage entry",cast("SageMode"))
 waitFor(function()return session.sageTechniquesReady end,5,"Sage ready")
 session.sage.active.expiresAt=now()+60 -- Only keep the admitted Sage grant alive through this fixture.
 freshQ();check("Sage RS source",cast("Rasengan"));check("Sage RS book",cast("Rasenshuriken"))
 check("Sage ordinary shuriken choice",cast("SageRasenshuriken"))
 waitFor(function()return session.q.active and session.q.active.phase=="Holding"end,2,"Sage shuriken ready")
 charge=session.q.active;expires=charge.expiresAt;accepted,_,spent=cast("RasenshurikenEnlarge")
 check("Sage enlarge accepted",accepted);check("Sage enlarge exactly200",math.abs(spent-200)<.01)
 check("Sage enlargement snapshot600",charge.shurikenUpgradeBase==600)
 check("Sage upgrade retains original charge",session.q.active==charge and charge.expiresAt==expires)
 check("Sage held menu no Q throw",noQThrow())
 task.wait(.6);accepted,_,spent=cast("RasenshurikenEnlarge")
 check("Sage enlargement single-use",not accepted and math.abs(spent)<.01)
 -- New life clears Sage/KCM identities; kill after release and check no late damage.
 spawnFresh();enterKcm();prepareBase();move(target,Vector3.new(110,0,0));move(blocker,Vector3.new(0,0,70));table.clear(events)
 hp=target.Humanoid.Health;check("mini before death",cast("MiniRasenshuriken",target));task.wait(.55)
 source.Humanoid.Health=0;task.wait(1.4)
 check("death cancels mini damage",target.Humanoid.Health==hp and eventCount("ExtraRasenganBurst")==0)
 check("death ends owned visual",eventCount("ExtraRasenganEnd")==1)
end,debug.traceback)
for _,connection in connections do connection:Disconnect()end
for _,actorModel in actors do F.Remove(actorModel);Teams.RemoveNeutral(actorModel);actorModel:Destroy()end
if player then
 pcall(function()
  K.Remove(player);Extra.Remove(player);player:LoadCharacterAsync()
  waitFor(function()return player.Character and player.Character:FindFirstChild("HumanoidRootPart")end,10,"cleanup respawn")
  if basePosition then player.Character:PivotTo(basePosition)end
 end)
end
if floor then floor:Destroy()end
workspace:SetAttribute("ExtraRasenganStatus",if ok then "PASS" else "FAIL")
workspace:SetAttribute("ExtraRasenganError",if ok then "" else tostring(err))
if not ok then warn(err)else print("[ExtraRasenganQA] PASS "..count)end
