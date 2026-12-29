--!nonstrict
-- Single-client HUD fixture. All stimuli stay inside the disposable Studio copy.
if not game:GetService("RunService"):IsStudio() then return end
local rs=game:GetService("ReplicatedStorage")
local p=game.Players:GetPlayers()[1] or game.Players.PlayerAdded:Wait()
local f=rs:WaitForChild("SurvivalState")
local s=game.ServerScriptService.Server.Services
local teams=require(s.TeamService)
local village=require(rs.Shared.Config.VillageLobby)
local function await(check)
 local due=os.clock()+45
 repeat task.wait(.1) until check() or os.clock()>due
 assert(check(),"Valley HUD setup")
end
await(function()return p.Character and p:GetAttribute("InVillage") and teams.IsSpawnReady(p) end)
p.Character:PivotTo(CFrame.new(village.Origin+village.Pads.SingleLaneTraining.Offset+4*Vector3.yAxis))
await(function()return f:GetAttribute("Phase")=="SelectingHeroes" end)
assert(require(s.HeroService).TrySelect(p,"Madara"))
await(function()return f:GetAttribute("Phase")=="InProgress" and teams.IsSpawnReady(p) end)
-- Run in the server VM that owns CombatService. Do not tick or unlock
-- fighters manually. Both units should finish the slow on the way to Mid.
task.spawn(function()
 local fighters=require(s.FighterStateService)
 local units=workspace:WaitForChild("NPCs",10):WaitForChild("SurvivalMinions",10)
 for _,name in {"BlueMelee","RedRanged"} do
  local m=assert(units:WaitForChild(name,20),name)
  local h=m:WaitForChild("Humanoid",3)
  local start=m:GetPivot().Position
  local speed=h.WalkSpeed
  local actor=assert(fighters.GetOrCreate(m))
  fighters.StunSpell(actor,.3)
  m:SetAttribute("GuySlowUntil",workspace:GetServerTimeNow()+2)
  m:SetAttribute("GuySlowFactor",.65)
  fighters.RefreshWalkSpeed(m)
  local stunned=h.WalkSpeed
  task.wait(.65)
  local slowed=h.WalkSpeed
  task.wait(1.4)
  m:SetAttribute("GuySlowFactor",nil)
  m:SetAttribute("GuySlowUntil",nil)
  fighters.RefreshWalkSpeed(m)
  task.wait(.3)
  local distance=(m:GetPivot().Position-start).Magnitude
  print("[ValleyHud]", name, speed, stunned, slowed, h.WalkSpeed, distance)
  assert(speed>0 and stunned==0 and math.abs(slowed-speed*.65)<.01 and h.WalkSpeed==speed and distance>1,name)
 end
 print("[ValleyHud] PASS stun, slow, recovery and movement")
end)
local enemy=if p:GetAttribute("TeamId")=="Blue" then "Red" else "Blue"
local tower=assert(require(s.StructureService).FrontTower(enemy,"Mid"))
-- Repeat the attention signal so a device switch need not restart the match.
-- Target selection itself is tested in ValleyPace and the tower suites.
for _=1,40 do
 if not tower.model.Parent or f:GetAttribute("Phase")~="InProgress" then break end
 tower.model:SetAttribute("TowerFocus",p.UserId)
 task.wait(3.5)
 tower.model:SetAttribute("TowerFocus",nil)
 task.wait(.55)
end
