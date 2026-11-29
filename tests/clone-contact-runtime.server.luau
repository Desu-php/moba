--!nocheck
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local N=require(S.NarutoAbilityService);local A=require(S.AbilityService);local K=require(S.NarutoKcmService)
local Summons=require(S.NarutoSummonService);local F=require(S.FighterStateService);local Teams=require(S.TeamService)
local Dev=require(S.DeveloperCommandService);local p=game.Players:GetPlayers()[1];local serial=200000;local targets={};local count=0
local function check(ok,name) assert(ok,name);count+=1;workspace:SetAttribute("CloneContactChecks",count) end
local function cast(id,target) task.wait(.22);serial+=1;if target~=nil then return A.TryCast(p,serial,p.Character,id,target) else return A.TryCast(p,serial,p.Character,id) end end
local function waitFor(fn,seconds) local t=os.clock()+seconds;repeat if fn() then return end;task.wait(.04) until os.clock()>t;error("contact timeout") end
local function actor(name,position)
 local m=Instance.new("Model");m.Name=name;m:SetAttribute("EntityKind","Minion");m:SetAttribute("RoundId",require(S.MatchService).GetState().roundId)
 local root=Instance.new("Part");root.Name="HumanoidRootPart";root.Size=Vector3.new(2,4,2);root.Anchored=true;root.CanCollide=false;root.Position=position;root.Parent=m
 local h=Instance.new("Humanoid");h.RequiresNeck=false;h.MaxHealth=100000;h.Health=100000;h.Parent=m;m.PrimaryPart=root;m.Parent=workspace;Teams.RegisterNeutral(m);F.GetOrCreate(m);table.insert(targets,m);return m
end
 local ok,err=xpcall(function()
 for _,form in {"KCM","KuramaForm"} do
  Summons.ClearOwner(p);K.Remove(p);p:LoadCharacterAsync();task.wait(.8)
  local m=p.Character;local root=m.HumanoidRootPart;root:SetNetworkOwner(nil);m:PivotTo(CFrame.new(-800,104,-800));task.wait(.3)
  for _,v in m:GetChildren() do if v:IsA("ForceField") then v:Destroy() end end
  Dev.Execute(p,"refresh");local admitted,reason=cast(form)
  -- Remove/rebind deliberately retains form balance; refresh again after a
  -- retained cooldown creates its new record in this reusable fixture.
  if reason=="Cooldown" then Dev.Execute(p,"refresh");admitted,reason=cast(form) end
  check(admitted,"form admitted "..form..":"..tostring(reason))
  check(cast("ShadowClones"),"summon admitted");task.wait(.25);check(cast("CloneCommand","Hold"),"hold")
  local chosen
  for model,r in Summons.GetAll() do if r.owner==p then if chosen then Summons.Remove(model) else chosen=r end end end
  assert(chosen);chosen.model:PivotTo(CFrame.new(root.Position+Vector3.new(0,0,-8)))
  local target=actor("ContactEnemy",root.Position+Vector3.new(0,0,-28));local nearby=actor("ContactBystander",root.Position+Vector3.new(7,0,-28))
  check(cast("CloneCommand",target),"attack order")
  waitFor(function()return target.Humanoid.Health<100000 end,7)
  check(100000-target.Humanoid.Health>=(chosen.attackDamage+2)*.3-.01 and 100000-target.Humanoid.Health<=(chosen.attackDamage+6)*.3+.01,"form clone regular damage")
  check(nearby.Humanoid.Health==100000,"no inherited hero AoE passive")
  check(cast("CloneCommand","Hold"),"hold after contact");local hp=target.Humanoid.Health;task.wait(1.7)
  check(target.Humanoid.Health==hp,"hold actually stops attacks")
  target:Destroy();nearby:Destroy()
  if form=="KCM" then check(cast("KcmCancel"),"leave KCM before full form") end
 end
 workspace:SetAttribute("CloneContactStatus","PASS")
end,debug.traceback)
for _,target in targets do target:Destroy() end
Summons.ClearOwner(p)
if not ok then workspace:SetAttribute("CloneContactStatus","FAIL");workspace:SetAttribute("CloneContactError",tostring(err));warn(err) end
