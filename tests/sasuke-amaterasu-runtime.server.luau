--!nocheck
-- Temporary Studio Play fixture. Restart Play after running.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local D=require(S.DamageService)
local A=require(S.SasukeAbilityService)
local Dev=require(S.DeveloperCommandService)
local Match=require(S.MatchService)
local p=game.Players:GetPlayers()[1]
local created={};local checks=0
local function check(value,label) assert(value,label);checks+=1 end
local function now() return workspace:GetServerTimeNow() end
local ok,err=xpcall(function()
 local deadline=os.clock()+30
 while Match.GetState().phase~="InProgress" and os.clock()<deadline do task.wait(.1) end
 check(p and p:GetAttribute("HeroId")=="Sasuke","Sasuke selected")
 Match.GetState().nextWaveAt=now()+10000
 require(S.MinionAIService).Reset();require(S.JungleService).Stop()
 require(game.ReplicatedStorage.Shared.Config.TowerConfig).Range=0;require(S.TowerService).CancelAll()
 Dev.Execute(p,"level 30");Dev.Execute(p,"learnall");Dev.Execute(p,"refresh")
 local m=p.Character;local origin=m.HumanoidRootPart.Position
 for _,v in m:GetChildren() do if v:IsA("ForceField") then v:Destroy() end end
 local function actor(name,z,team,kind)
  local model=Instance.new("Model");model.Name=name
  local root=Instance.new("Part");root.Name="HumanoidRootPart";root.Anchored=true;root.CanCollide=false;root.Size=Vector3.new(2,4,2);root.Position=origin+Vector3.new(0,0,-z);root.Parent=model
  local h=Instance.new("Humanoid");h.RequiresNeck=false;h.MaxHealth=10000;h.Health=10000;h.Parent=model
  model.PrimaryPart=root;model:SetAttribute("TeamId",team);model:SetAttribute("EntityKind",kind or "Minion");model:SetAttribute("RoundId",Match.GetState().roundId);model.Parent=workspace
  table.insert(created,model);return model
 end
 local team=p:GetAttribute("TeamId");local enemy=actor("BurnEnemy",16,if team=="Blue" then "Red" else "Blue")
 local ally=actor("BurnAlly",8,team)
 local protected=actor("BurnProtected",8,team);Instance.new("ForceField",protected)
 local structure=actor("BurnStructure",8,team,"Tower")
 local distant=actor("BurnDistant",60,team)
 check(D.Apply(m,ally.Humanoid,100)==0 and D.ApplyAttack(m,ally.Humanoid,100)==0,"normal spell and M1 still reject allies")
 check(D.Apply(m,m.Humanoid,100)==0,"normal self damage rejected")
 check(not D.CanAmaterasuDamage(m,protected) and not D.CanAmaterasuDamage(m,structure),"protected units and structures excluded")
 check(A.TryCast(p,"Sharingan",0,now()),"activate eyes")
 check(not A.TryCast(p,"AmaterasuWall",0,now()),"removed wall cannot be cast")
 local before=m.Humanoid.Health
 check(A.TryCast(p,"Amaterasu",0,now(),origin-Vector3.zAxis*24),"cast Amaterasu away from allies and self")
 task.wait(.7)
 check(enemy.Humanoid.Health==10000 and ally.Humanoid.Health==10000,"one-second warning precedes ignition")
 task.wait(1.6)
 check(enemy.Humanoid.Health<10000,"initial enemy burns")
 check(ally.Humanoid.Health<10000,"burn spreads to ally outside initial area")
 check(m.Humanoid.Health<before-5,"chain reaches Sasuke outside initial area")
 check(protected.Humanoid.Health==10000 and structure.Humanoid.Health==10000 and distant.Humanoid.Health==10000,"no spread beyond range, through forcefield or to buildings")
 check(A.TryCast(p,"Extinguish",0,now(),origin),"extinguish all three victims and patch")
 local a,b=enemy.Humanoid.Health,ally.Humanoid.Health
 task.wait(.6)
 check(enemy.Humanoid.Health==a and ally.Humanoid.Health==b,"extinguish stops contagion damage")
 Dev.Execute(p,"refresh")
 check(A.TryCast(p,"CompleteSusanoo",0,now()),"prepare Susanoo for real input regression")
 task.wait(3.2)
 check(m:GetAttribute("SusanooForm")==3,"complete Susanoo ready")
 workspace:SetAttribute("EyesAttackCount",0)
 require(S.CombatService).AttackStarted.Event:Connect(function(f)
  if f.player==p then workspace:SetAttribute("EyesAttackCount",workspace:GetAttribute("EyesAttackCount")+1) end
 end)
end,debug.traceback)
for _,m in created do m:Destroy() end
workspace:SetAttribute("AmaterasuQAStatus",if ok then "PASS" else "FAIL")
workspace:SetAttribute("AmaterasuQAChecks",checks)
workspace:SetAttribute("AmaterasuQAError",if ok then "" else tostring(err))
print("[AmaterasuQA]",if ok then "PASS" else "FAIL",checks,err or "")
