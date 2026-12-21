--!nocheck
-- Fresh solo Studio match, after hero selection. Run in ServerScriptService.
assert(game:GetService("RunService"):IsStudio() and game:GetService("RunService"):IsServer())
local S=game.ServerScriptService.Server.Services
local A=require(S.SasukeAbilityService);local Summons=require(S.SasukeSummonService)
local Strike=require(S.NpcStrike)
local F=require(S.FighterStateService)
local Match=require(S.MatchService)
assert(#game.Players:GetPlayers()==1 and Match.GetState().phase=="InProgress")
local p=game.Players:GetPlayers()[1]
local m=assert(p.Character)
assert(not Summons.Get(m),"Start with no active Aoda")
local original,originalHealth=m:GetPivot(),m.Humanoid.Health
local created={};local count=0
workspace:SetAttribute("AodaModelQA",nil)
local function now()return workspace:GetServerTimeNow()end
local function check(name,value)assert(value,name);count+=1;print("[AodaModelQA] PASS "..name)end
local function waitFor(fn,seconds)local untilAt=os.clock()+seconds;repeat if fn()then return end;task.wait()until os.clock()>untilAt;error("Wait timed out")end
local ok,err=xpcall(function()
 local slab=Instance.new("Part")
 slab.Anchored=true;slab.Size=Vector3.new(180,1,100);slab.Position=Vector3.new(0,149,0);slab.Parent=workspace
 table.insert(created,slab)
 local r=m.HumanoidRootPart
 m:PivotTo(CFrame.new(0,153,0));task.wait(.8)
 local home=r.CFrame
 local function body(name,offset,allied)
  local t=Instance.new("Model");t.Name=name
  local tr=Instance.new("Part");tr.Name="HumanoidRootPart";tr.Anchored=true;tr.CanCollide=false;tr.Size=Vector3.new(2,4,2);tr.CFrame=home*CFrame.new(offset);tr.Parent=t;t.PrimaryPart=tr
  local h=Instance.new("Humanoid");h.RequiresNeck=false;h.MaxHealth=50000;h.Health=50000;h.Parent=t
  t:SetAttribute("TeamId",if allied then p:GetAttribute("TeamId") else if p:GetAttribute("TeamId")=="Blue" then "Red" else "Blue")
  t:SetAttribute("EntityKind","Minion");t:SetAttribute("RoundId",Match.GetState().roundId);t.Parent=workspace;F.GetOrCreate(t);table.insert(created,t);return t
 end
 check("Aoda summoned",Summons.Spawn(m,p,6,r.Position+Vector3.new(8,0,0),A.Visual,function() return p.Character==m end))
 waitFor(function()return Summons.Get(m)~=nil end,3)
 local snake=Summons.Get(m)
 snake.nextTarget=math.huge;snake.poisonAt=math.huge;snake.attackAt=math.huge
 local ally=body("AodaQA_Ally",Vector3.new(8,0,0),true)
 local enemy=body("AodaQA_Enemy",Vector3.new(8,0,-8),false)
 snake.target=enemy
 check("single skinned mesh",snake.model:FindFirstChild("AodaSkin") and not snake.model:FindFirstChild("SerpentBody"))
 local bones=0;for _,v in snake.model.AodaSkin:GetDescendants()do if v:IsA("Bone")then bones+=1 end end
 check("31 deform bones",bones==31)
 check("skin cannot block combat",not snake.model.AodaSkin.CanQuery and not snake.model.AodaSkin.CanCollide)
 local hitboxes=require(S.HitboxService)
 local profile=require(game.ReplicatedStorage.Shared.Config.CombatConfig).Profiles.Sasuke
 enemy:SetAttribute("HeroId","Sasuke")
 local function flankHits(attacker,z,side,away)
  local original=attacker:GetPivot()
  local target=snake.root.CFrame:PointToWorldSpace(Vector3.new(0,1,z))
  local origin=target+snake.root.CFrame.RightVector*side
  attacker:PivotTo(CFrame.lookAt(origin,if away then 2*origin-target else target))
  local hits=hitboxes.GetTargets(attacker,attacker.PrimaryPart,profile)
  attacker:PivotTo(original)
  return table.find(hits,snake.h)~=nil
 end
 check("enemy Sasuke can hit the flank",flankHits(enemy,10,3.4,false))
 check("enemy Sasuke can hit the tail",flankHits(enemy,21,3.4,false))
 check("tail outside melee reach",not flankHits(enemy,21,11,false))
 check("tail behind attacker",not flankHits(enemy,21,3.4,true))
 check("friendly Aoda takes no melee hit",not flankHits(ally,21,3.4,false))
 local function beginBite()
  waitFor(function() return not Strike.busy(snake.model) end,2)
  local previous=snake.model:GetAttribute("AodaStrikeAt")
  enemy:PivotTo(snake.root.CFrame*CFrame.new(0,0,-14))
  snake.attackAt=now()+.15
  waitFor(function()return Strike.busy(snake.model) and snake.model:GetAttribute("AodaStrikeAt")~=previous end,3)
 end
 local health=enemy.Humanoid.Health
 beginBite()
 check("strike carries visual reach",(snake.model:GetAttribute("AodaStrikeDistance") or 0)>0)
 check("bite windup has no instant damage",enemy.Humanoid.Health==health)
 local planted=snake.root.Position
 local start=enemy:GetPivot()
 local started=snake.model:GetAttribute("AodaStrikeAt")
 task.wait(.08);check("bite still winds up",enemy.Humanoid.Health==health)
 waitFor(function()
  enemy:PivotTo(start*CFrame.new(0,0,-math.min(.3,now()-started)*14))
  return enemy.Humanoid.Health<health
 end,.55)
 check("bite lands on runner outside reach",(enemy.PrimaryPart.Position-planted).Magnitude>230/16)
 check("bite keeps recovery after contact",Strike.busy(snake.model))
 health=enemy.Humanoid.Health
 waitFor(function()
  if not Strike.busy(snake.model) then return true end
  assert((snake.root.Position-planted).Magnitude<.05 and not snake.model:GetAttribute("SummonMoving"),"moving during recovery")
  return false
 end,1)
 check("bite deals damage once",enemy.Humanoid.Health==health)
 beginBite()
 snake.model:SetAttribute("CombatStunUntil",now()+1)
 task.wait(.3);check("stun cancels pending bite",enemy.Humanoid.Health==health and not Strike.busy(snake.model))
 task.wait(.8)
 beginBite()
 enemy:PivotTo(enemy.PrimaryPart.CFrame*CFrame.new(0,0,-1000))
 task.wait(.3);check("escaped victim is not hit",enemy.Humanoid.Health==health)
 snake.poisonAt=0
 beginBite()
 m.Humanoid.Health=m.Humanoid.MaxHealth*.3
 snake.nextTarget=now()
 waitFor(function() return snake.channel and snake.channel.allied end,.4)
 check("autonomous guard protects owner",snake.channel.target==m)
 task.wait(.25)
 check("guard cancels bite windup and poison",not Strike.busy(snake.model) and enemy.Humanoid.Health==health and not enemy:GetAttribute("SnakePoisonUntil"))
end,debug.traceback)
Summons.Reset()
if m.Parent then m:PivotTo(original);m.Humanoid.Health=originalHealth end
for _,item in created do item:Destroy()end
workspace:SetAttribute("AodaModelQA",if ok then "PASS" else tostring(err));workspace:SetAttribute("AodaModelChecks",count)
print("[AodaModelQA]",if ok then "PASS" else "FAIL",count,err);script:Destroy()
