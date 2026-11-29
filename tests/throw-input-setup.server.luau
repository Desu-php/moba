--!nocheck
-- Set workspace.ThrowTestMode to Normal/Sage/KCM; then inject in Studio.
local S=game.ServerScriptService.Server.Services
local N=require(S.NarutoAbilityService);local Dev=require(S.DeveloperCommandService)
local p=game.Players:GetPlayers()[1];local mode=workspace:GetAttribute("ThrowTestMode") or "Normal"
workspace:SetAttribute("ThrowInputReady",nil)
local ok,err=xpcall(function()
 repeat task.wait(.1) until p:GetAttribute("HeroChosenRound") and require(S.MatchService).GetState().phase=="InProgress" and N.Get(p)
 require(S.MatchService).GetState().nextWaveAt=workspace:GetServerTimeNow()+10000
 require(S.MinionAIService).Reset();require(S.JungleService).Stop();require(S.NarutoKcmService).Remove(p)
 p:LoadCharacterAsync();task.wait(.8)
 Dev.Execute(p,"level 30");Dev.Execute(p,"learnall");task.wait(.2);Dev.Execute(p,"refresh")
 local floor=workspace:FindFirstChild("ThrowTestFloor") or Instance.new("Part");floor.Name="ThrowTestFloor";floor.Anchored=true;floor.Size=Vector3.new(300,2,300);floor.Position=Vector3.new(-800,100,-800);floor.Parent=workspace
 local m=p.Character;local root=m.HumanoidRootPart;root:SetNetworkOwner(nil);root.CFrame=CFrame.lookAt(Vector3.new(-800,104,-800),Vector3.new(-700,104,-800));task.wait(.3)
 for _,c in m:GetChildren() do if c:IsA("ForceField") then c:Destroy() end end
 local target=workspace:FindFirstChild("ThrowInputEnemy");if target then target:Destroy() end
 target=Instance.new("Model");target.Name="ThrowInputEnemy";target:SetAttribute("EntityKind","Minion");target:SetAttribute("RoundId",require(S.MatchService).GetState().roundId)
 local r=Instance.new("Part");r.Name="HumanoidRootPart";r.Size=Vector3.new(2,4,2);r.Anchored=true;r.CanCollide=false;r.Color=Color3.fromRGB(200,50,40);r.Position=root.Position+Vector3.new(if mode=="Normal" then 4 else 35,0,0);r.Parent=target
 local h=Instance.new("Humanoid");h.RequiresNeck=false;h.MaxHealth=100000;h.Health=100000;h.Parent=target;target.PrimaryPart=r;target.Parent=workspace
 require(S.TeamService).RegisterNeutral(target);require(S.FighterStateService).GetOrCreate(target)
 local serial=if mode=="Normal" then 1000 elseif mode=="Sage" then 2000 else 3000
 local function cast(id) serial+=1;local accepted,why=N.TryCast(p,id,serial,workspace:GetServerTimeNow(),nil);assert(accepted,id..":"..why) end
 if mode=="Sage" then cast("SageMode");repeat task.wait(.1) until m:GetAttribute("SagePhase")=="Active"
 elseif mode=="KCM" then cast("KCM") end
 cast("Rasengan");task.wait(.15);cast("Rasenshuriken")
 if mode=="Sage" then task.wait(.15);cast("SageRasenshuriken") end
 task.wait(1.8)
 -- Keep only this fixture's prepared charge alive for tool-driven keyboard QA.
 N.Get(p).q.active.expiresAt=workspace:GetServerTimeNow()+120
 workspace:SetAttribute("ThrowInputReady",mode);workspace:SetAttribute("ThrowInputHealth",m.Humanoid.Health)
end,debug.traceback)
if not ok then workspace:SetAttribute("ThrowInputError",tostring(err));warn(err) end
