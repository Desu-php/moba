--!nocheck
-- Studio fixture only; restart Play afterward to remove test-world changes.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local A=require(S.AbilityService);local N=require(S.NarutoAbilityService);local Summons=require(S.NarutoSummonService)
local K=require(S.NarutoKcmService);local Kurama=require(S.NarutoKuramaService)
local Dev=require(S.DeveloperCommandService);local Progress=require(S.HeroProgressionService)
local Fighters=require(S.FighterStateService);local Teams=require(S.TeamService);local Stats=require(S.CharacterStatsService)
local count=0;local serial=100000;local floor;local enemy;local p;local m;local root
local function check(ok,name) assert(ok,name);count+=1;workspace:SetAttribute("CloneFormsChecks",count);workspace:SetAttribute("CloneFormsStage",name) end
local function waitFor(fn,seconds) local untilAt=os.clock()+seconds;repeat if fn() then return end;task.wait(.04) until os.clock()>untilAt;error("timeout: "..tostring(workspace:GetAttribute("CloneFormsStage"))) end
local function cast(id,target)
 task.wait(.21);serial+=1
 local ok,why
 if target~=nil then ok,why=A.TryCast(p,serial,m,id,target) else ok,why=A.TryCast(p,serial,m,id) end
 if id=="KuramaForm" and why=="Cooldown" then
  Dev.Execute(p,"refresh");task.wait(.22);serial+=1;ok,why=A.TryCast(p,serial,m,id)
 end -- A removed test record retains its balance until the first rebind.
 workspace:SetAttribute("CloneFormsCast",id..":"..tostring(ok)..":"..tostring(why));return ok,why
end
local function records()
 local list={};for _,r in Summons.GetAll() do if r.owner==p then table.insert(list,r) end end;return list
end
local function fresh()
 Summons.ClearOwner(p);K.Remove(p);p:LoadCharacterAsync();task.wait(.6)
 waitFor(function()return p.Character and N.Get(p).character==p.Character and p.Character:FindFirstChild("HumanoidRootPart")end,8)
 m=p.Character;root=m.HumanoidRootPart
 for _,v in m:GetChildren() do if v:IsA("ForceField") then v:Destroy() end end
 root:SetNetworkOwner(nil);m:PivotTo(CFrame.new(-800,104,-800));task.wait(.25)
 Dev.Execute(p,"refresh");task.wait(.12)
end
local function clones(expected,form,orb)
 check(cast("ShadowClones"),"clone cast "..form..":"..tostring(orb))
 waitFor(function()return #records()==expected end,3)
 check(cast("CloneCommand","Hold"),"hold group")
 for _,r in records() do
  check(r.form==form and r.model:GetAttribute("HeroVisualForm")==form,"copied appearance "..form)
  check(r.clone.hasPayload==(orb~=nil) and (orb==nil or r.model:GetAttribute("RasenganVariant")==orb),"correct clone orb")
  check(r.humanoid.MaxHealth==m.Humanoid.MaxHealth and r.model:GetAttribute("SummonArmor")==Stats.Get(p).Defense,"health and armor snapshot")
  check(r.model:GetAttribute("KcmCastId")==nil and r.model:GetAttribute("KuramaCastId")==nil and r.model:GetAttribute("Ready_KuramaBomb")==nil and r.model:GetAttribute("RasenganReadyAt")==nil,"no copied hero cast authority")
  check(r.clone.expiresAt-workspace:GetServerTimeNow()>18 and r.clone.outgoingMultiplier==.3 and r.clone.incomingMultiplier==20,"illusion lifetime and damage factors")
 end
 return records()
end
local function charge(variant)
 check(cast("Rasengan"),"prepare base charge")
 if variant~="Rasengan" then check(cast(variant),"select "..variant) end
 waitFor(function()local q=N.Get(p).q.active;return q and q.phase=="Holding" and N.Get(p).selfControlUntil<workspace:GetServerTimeNow()end,5)
end
local ok,err=xpcall(function()
 waitFor(function()p=game.Players:GetPlayers()[1];return p and p:GetAttribute("HeroChosenRound") and require(S.MatchService).GetState().phase=="InProgress" and N.Get(p)end,45)
 local match=require(S.MatchService).GetState();match.nextWaveAt=workspace:GetServerTimeNow()+10000
 require(S.MinionAIService).Reset();require(S.JungleService).Stop()
 Dev.Execute(p,"level 30");Dev.Execute(p,"learnall")
 local profile=Progress.Get(p);profile.Learned.ShadowClones=1;Progress.Publish(p)
 floor=Instance.new("Part");floor.Name="CloneFormQAFloor";floor.Anchored=true;floor.Size=Vector3.new(300,2,300);floor.Position=Vector3.new(-800,100,-800);floor.Parent=workspace
 fresh();local plain=clones(3,"Normal",nil)
 check(plain[1].speed==270/16 and math.abs(plain[1].interval-2/1.92)<.001,"ordinary movement and attack cadence")
 fresh();charge("Rasengan");local empowered=clones(3,"Normal","Rasengan")
 local chosen=empowered[1];for i=2,#empowered do Summons.Remove(empowered[i].model) end
 enemy=Instance.new("Model");enemy.Name="CloneFormEnemy";enemy:SetAttribute("EntityKind","Minion");enemy:SetAttribute("RoundId",match.roundId)
 local er=Instance.new("Part");er.Name="HumanoidRootPart";er.Size=Vector3.new(2,4,2);er.Anchored=true;er.CanCollide=false;er.Position=root.Position+Vector3.new(0,0,-12);er.Parent=enemy
 local hp=Instance.new("Humanoid");hp.RequiresNeck=false;hp.MaxHealth=100000;hp.Health=100000;hp.Parent=enemy;enemy.PrimaryPart=er;enemy.Parent=workspace;Teams.RegisterNeutral(enemy);Fighters.GetOrCreate(enemy)
 chosen.model:PivotTo(CFrame.new(er.Position+Vector3.new(-3,0,0)));task.wait(.1)
 local before=er.Position;local expected=4*Stats.Get(p).Level+.3*Stats.Get(p).Strength+chosen.attackDamage*.3
 check(cast("CloneCommand",enemy),"clone enemy order")
 waitFor(function()return not chosen.clone.hasPayload end,4)
 check((100000-hp.Health)>=expected+.6-.1 and (100000-hp.Health)<=expected+1.8+.1,"one owner-sourced Rasengan plus .3 ordinary attack")
 check(cast("CloneCommand","Hold"),"hold after payload")
 task.wait(.6);check(er.Position.X>before.X+20 and math.abs(er.Position.Z-before.Z)<2,"push direction comes from clone, not owner")
 check(chosen.model.Parent~=nil and not chosen.model:GetAttribute("RasenganHeld"),"clone survives after consuming orb")
 enemy:Destroy();enemy=nil
 fresh();charge("Rasenshuriken");local q=N.Get(p).q.active
 check(select(2,cast("RasenshurikenThrow",m))=="Form","ordinary throw rejected by server")
 check(N.Get(p).q.active==q,"rejected throw preserves held melee charge")
 clones(3,"Normal","Odama")
 fresh();check(cast("SageMode"),"Sage enters")
 waitFor(function()return m:GetAttribute("SagePhase")=="Active"end,6)
 charge("Rasengan");local sages=clones(3,"Sage","Rasengan")
 check(sages[1].speed==375/16 and sages[1].model:GetAttribute("SageAuraUntil")>workspace:GetServerTimeNow(),"Sage speed and copied aura")
 require(game.ReplicatedStorage.Shared.Abilities.RasenganState).cancel(N.Get(p).q)
 N.Get(p).sage.active.expiresAt=workspace:GetServerTimeNow()-.1;task.wait(.25)
 check(sages[1].model:GetAttribute("HeroVisualForm")=="Sage" and sages[1].clone.hasPayload,"owner expiry does not strip clone snapshot")
 for rank=1,2 do
  fresh();profile.Learned.KCM=rank;Progress.Publish(p);Dev.Execute(p,"refresh")
  check(cast("KCM"),"KCM "..rank.." enters")
  charge("Rasengan");local list=clones(3,"KCM","Rasengan")
  check(list[1].speed==(if rank==1 then 320 else 370)/16 and math.abs(list[1].interval-1.8/1.92)<.001,"KCM speed and cadence")
  check(cast("KcmCancel"),"KCM exit")
  check(list[1].model:GetAttribute("HeroVisualForm")=="KCM" and list[1].model:GetAttribute("KcmRank")==rank,"clone retains KCM snapshot")
 end
 fresh();profile.Learned.KCM=2;Progress.Publish(p);check(cast("KCM"),"KCM book form")
 charge("Odama");clones(3,"KCM",nil)
 fresh();check(cast("KuramaForm"),"full Kurama enters")
 local giants=clones(4,"Kurama",nil)
 check(giants[1].speed==375/16 and giants[1].root.Size.X==13 and giants[1].reach==150/16,"full form size movement reach")
 local expiry=workspace:GetServerTimeNow()+.2;for _,r in giants do r.clone.expiresAt=expiry end
 waitFor(function()return #records()==0 end,2);check(true,"expiry removes giant clones")
 workspace:SetAttribute("CloneFormsStatus","PASS")
end,debug.traceback)
if not ok then workspace:SetAttribute("CloneFormsStatus","FAIL");workspace:SetAttribute("CloneFormsError",tostring(err));warn(err) end
if enemy then enemy:Destroy() end
if p then Summons.ClearOwner(p) end
-- Keep the test floor until Play restarts so the current hero does not fall.
