--!nocheck
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local A=require(S.SasukeAbilityService);local Dev=require(S.DeveloperCommandService)
local R=require(S.NarutoAbilityService);local F=require(S.FighterStateService)
local Kit=require(game.ReplicatedStorage.Shared.Abilities.SimpleAbilityKit)
local p=game.Players:GetPlayers()[1];local count=0;local events={};local enemy;local connection
local function now() return workspace:GetServerTimeNow() end
local function check(v,name) assert(v,name);count+=1;workspace:SetAttribute("CompleteEntonChecks",count) end
local function waitFor(fn,limit) local at=os.clock()+limit;repeat if fn() then return end;task.wait(.05) until os.clock()>at;error("timeout") end
local function projectiles(spell) local n=0;for _,e in events do if e.id=="Projectile" and e.extra.spell==spell then n+=1 end end;return n end
local ok,err=xpcall(function()
 waitFor(function() return p:GetAttribute("HeroId")=="Sasuke" and R.Get(p) and require(S.MatchService).GetState().phase=="InProgress" end,35)
 local match=require(S.MatchService).GetState();match.nextWaveAt=now()+10000
 require(S.MinionAIService).Reset();require(S.JungleService).Stop();require(game.ReplicatedStorage.Shared.Config.TowerConfig).Range=0;require(S.TowerService).CancelAll()
 Dev.Execute(p,"level 30");Dev.Execute(p,"learnall");Dev.Execute(p,"nocd off");task.wait(.2);Dev.Execute(p,"refresh")
 local m=p.Character;local root=m.HumanoidRootPart
 for _,x in m:GetChildren() do if x:IsA("ForceField") then x:Destroy() end end
 root:SetNetworkOwner(nil);root.CFrame=CFrame.new(-275,36,0);root.AssemblyLinearVelocity=Vector3.zero;task.wait(.4)
 local home=root.CFrame
 connection=A.Visual.Event:Connect(function(e) if e.character==p.Character then table.insert(events,e) end end)
 local function cast(id,point) return A.TryCast(p,id,0,now(),point) end
 local function transform()
  Dev.Execute(p,"refresh")
  if (m:GetAttribute("SasukeMode") or 0)==0 then check(cast("Sharingan"),"eyes active") end
  check(cast("CompleteSusanoo"),"complete cast")
  waitFor(function() return m:GetAttribute("SusanooForm")==3 end,4)
  Dev.Execute(p,"refresh")
 end
 transform()
 check(m:GetAttribute("SasukeMode")==2 and m:GetAttribute("SasukeBijuu")==0,"no Rinnegan or beast chakra needed")
 check(Kit.slots("Sasuke",3)[3].id=="Enton" and Kit.slots("Sasuke",3)[4].id=="EntonMagatama","form has both slots")
 enemy=Instance.new("Model");enemy.Name="CompleteEntonTarget"
 local part=Instance.new("Part");part.Name="HumanoidRootPart";part.Anchored=true;part.CanCollide=false;part.Size=Vector3.new(2,4,2);part.CFrame=home*CFrame.new(0,0,-25);part.Parent=enemy;enemy.PrimaryPart=part
 local hp=Instance.new("Humanoid");hp.RequiresNeck=false;hp.MaxHealth=50000;hp.Health=50000;hp.Parent=enemy
 enemy:SetAttribute("TeamId",if p:GetAttribute("TeamId")=="Blue" then "Red" else "Blue");enemy:SetAttribute("RoundId",match.roundId);enemy:SetAttribute("EntityKind","Minion");enemy.Parent=workspace;F.GetOrCreate(enemy)
 root.CFrame=home;table.clear(events);local mana=R.Get(p).pool.mana
 check(cast("Enton",part.Position),"arrow accepted in complete form")
 check(math.abs(mana-R.Get(p).pool.mana-120)<.01,"arrow cost120")
 check(m:GetAttribute("Ready_Enton")==m:GetAttribute("Ready_EntonMagatama") and m:GetAttribute("Ready_Enton")>now()+79,"shared80 second cooldown published")
 task.wait(1)
 check(projectiles("EntonArrow")==1 and projectiles("EntonWeapon")==0,"arrow variant launched")
 check(hp.Health<=50000-(300+3*56),"arrow deals source direct damage")
 check(part.Position.Z<home.Position.Z-25,"arrow carries target")
 mana=R.Get(p).pool.mana;check(not cast("EntonMagatama",part.Position),"shared cooldown blocks magatama")
 check(R.Get(p).pool.mana==mana,"denied cast consumes no mana")
 check(cast("SusanooEnd"),"exit after arrow")
 check(not cast("Enton",part.Position),"normal eyes menu retains same cooldown")
 require(S.SasukeFireService).Reset();enemy:Destroy();enemy=nil
 transform();root.CFrame=home;table.clear(events);mana=R.Get(p).pool.mana
 check(cast("EntonMagatama",root.Position+root.CFrame.LookVector*40),"magatama accepted in complete form")
 check(math.abs(mana-R.Get(p).pool.mana-120)<.01,"magatama cost120")
 task.wait(.15);check(projectiles("EntonMagatama")==8,"eight projectiles launched")
 task.wait(1);check(not cast("Enton",root.Position+root.CFrame.LookVector*40),"reverse shared cooldown blocks arrow")
 check(cast("SusanooEnd"),"exit after magatama")
 require(S.SasukeFireService).Reset();transform();root.CFrame=home;table.clear(events)
 check(cast("Enton",root.Position+root.CFrame.LookVector*40),"arrow begins preparation")
 check(cast("SusanooEnd"),"exit cancels preparation")
 task.wait(.35);check(projectiles("EntonArrow")==0,"no delayed arrow after exit")
 check((m:GetAttribute("SasukeCastUntil") or 0)==0 and (m:GetAttribute("SasukeCastPoseUntil") or 0)<=now(),"cast lock and pose clear")
 transform();m.Humanoid.Health=0
 waitFor(function() return p.Character~=m and p.Character and R.Get(p) and R.Get(p).character==p.Character and p.Character:FindFirstChildOfClass("Humanoid") and p.Character.Humanoid.Health>0 end,12)
 m=p.Character;task.wait(.2)
 check((m:GetAttribute("SusanooForm") or 0)==0,"respawn no complete form")
 check(Kit.slots("Sasuke",0)[3].id=="Aoda" and Kit.slots("Sasuke",0)[4].id=="Sharingan","respawn normal slots")
 check(m.Humanoid.MaxHealth==1120 and m:GetAttribute("MaxMana")==1020,"base stats preserved")
end,debug.traceback)
if connection then connection:Disconnect() end
if enemy then enemy:Destroy() end
workspace:SetAttribute("CompleteEntonStatus",if ok then "PASS" else "FAIL")
workspace:SetAttribute("CompleteEntonError",if ok then "" else tostring(err))
print("[CompleteEntonQA]",if ok then "PASS" else "FAIL",count,err or "")
