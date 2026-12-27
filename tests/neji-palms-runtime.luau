--!nonstrict
-- Disposable Studio solo match, Blue Neji at level 30. Run as both a server
-- Script and a StarterPlayerScripts LocalScript. Never include in releases.
local run=game:GetService("RunService")
assert(run:IsStudio() and run:IsRunning())
local players=game.Players
local p=players.LocalPlayer or players:GetPlayers()[1] or players.PlayerAdded:Wait()
local rs=game.ReplicatedStorage
local function waitUntil(test,label,limit)
 local deadline=os.clock()+(limit or 5)
 repeat
  if test() then return end
  task.wait()
 until os.clock()>deadline
 error("Neji QA timeout: "..label)
end
waitUntil(function()
 return rs:FindFirstChild("SurvivalState") and rs.SurvivalState:GetAttribute("Phase")=="InProgress"
  and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
end,"solo match",60)
assert(#players:GetPlayers()==1 and p:GetAttribute("TeamId")=="Blue" and p:GetAttribute("HeroId")=="Neji")
local c=p.Character
if run:IsClient() then
 local controllers=p.PlayerScripts:WaitForChild("Client"):WaitForChild("Controllers")
 local T=require(controllers.AbilityTargeting)
 local A=require(controllers.AbilityController)
 local d=workspace:WaitForChild("PalmsTarget",20)
 waitUntil(function() return d:GetAttribute("Stage")=="Touch" end,"touch setup",12)
 task.wait(.35)
 assert(T.TouchGrab(nil)==d,"hero occluded by creep")
 A.ReleaseTouch("Neji64",nil,nil,nil)
 waitUntil(function() return d:GetAttribute("Stage")=="Click" end,"click setup",10)
 task.wait(.35)
 local v=workspace.CurrentCamera:WorldToScreenPoint(d.PrimaryPart.Position)
 assert(A.TryCast("Neji64") and A.ConfirmTarget(Vector2.new(v.X,v.Y)),A.Rejection() or "click rejected")
 return
end
task.wait(1)
local S=game.ServerScriptService.Server.Services
local Fighters=require(S.FighterStateService)
local dev=require(S.DeveloperCommandService)
local D=require(rs.Shared.Abilities.NejiDefinitions)
local service=require(S.NejiAbilityService)
local function cast(id,target)
 return service.TryCast(p,id,workspace:GetServerTimeNow(),target)
end
for _,cmd in {"level 30","refresh","nocd on"} do dev.Execute(p,cmd) end
local pos=Vector3.new(-160,130,0)
local floor=Instance.new("Part")
floor.Name="NejiFloor"
floor.Size=Vector3.new(100,2,100)
floor.Anchored=true
floor.Position=pos-Vector3.new(0,4,0)
floor.Parent=workspace
c:PivotTo(CFrame.lookAt(pos,pos+Vector3.xAxis))
local function dummy(name,kind,offset)
 local d=Instance.new("Model")
 d.Name=name
 local r=Instance.new("Part")
 r.Name="HumanoidRootPart"
 r.Size=Vector3.new(2,6,2)
 r.CFrame=CFrame.new(pos+offset)
 r.Parent=d
 d.PrimaryPart=r
 local h=Instance.new("Humanoid")
 h.RequiresNeck=false
 h.MaxHealth=100000
 h.Health=h.MaxHealth
 h.Parent=d
 d:SetAttribute("TeamId","Red")
 d:SetAttribute("EntityKind",kind)
 d:SetAttribute("RoundId",p:GetAttribute("RoundId"))
 d:SetAttribute("LifeId",1)
 d.Parent=workspace
 r:SetNetworkOwner(nil)
 Fighters.GetOrCreate(d)
 return d
end
local d=dummy("PalmsTarget","Hero",Vector3.xAxis*12)
local r,h=d.PrimaryPart,d.Humanoid
local pool=require(S.NarutoAbilityService).Get(p).pool
local mana=pool.mana
local ok,reason=cast("Neji64",d)
assert(not ok and reason=="Range" and pool.mana==mana,"range")
local history=require(S.MeleeHistory)
local strike=require(S.MeleeStrike)
local f=Fighters.Get(c)
local now=workspace:GetServerTimeNow()
-- A runner was in reach on the last replicated frame, but a blink cannot be rewound.
local runner=dummy("Runner","Hero",Vector3.xAxis*5.98)
history.record(runner,runner.PrimaryPart,now-.035)
runner.PrimaryPart.CFrame=CFrame.new(pos+Vector3.xAxis*6.45)
assert(strike.inCastRange(f,runner,now,6),"running target")
runner.PrimaryPart.CFrame=CFrame.new(pos+Vector3.xAxis*10)
assert(not strike.inCastRange(f,runner,now,6),"blink")
runner:Destroy()
r.CFrame=CFrame.new(pos+Vector3.xAxis*5.98)
local wall=floor:Clone()
wall.Size=Vector3.new(.4,10,10)
wall.Position=pos+Vector3.xAxis*3
wall.Parent=workspace
ok,reason=cast("Neji64",d)
assert(not ok and reason=="Blocked" and pool.mana==mana,"wall")
wall:Destroy()
local creep=dummy("CloserCreep","Minion",Vector3.new(3,0,1))
creep.PrimaryPart.CanCollide=false
creep.PrimaryPart.Anchored=true
local hits=0
h.HealthChanged:Connect(function() hits+=1 end)
d:SetAttribute("Stage","Touch")
waitUntil(function() return d:GetAttribute("SoulHeld") end,"touch grab",12)
assert(h.Health<h.MaxHealth and r.Anchored,"no first hit")
assert(not cast("Neji64",d),"duplicate cast")
waitUntil(function() return not c:GetAttribute("NejiCast") end,"combo")
assert(hits==16 and not r.Anchored and not d:GetAttribute("SoulHeld"),"hits="..hits)
assert(d:GetAttribute("NejiSilenceUntil")>workspace:GetServerTimeNow()+5)
assert(creep.Humanoid.Health==creep.Humanoid.MaxHealth)
creep:Destroy()
print("NEJI PASS touch, 16 pulses, blocked/outside, running target, blink, release",h.MaxHealth-h.Health)
d:SetAttribute("Stage","Click")
waitUntil(function() return d:GetAttribute("SoulHeld") end,"click grab")
Fighters.StunSpell(Fighters.Get(c),.4)
waitUntil(function() return not d:GetAttribute("SoulHeld") end,"interrupted")
assert(not r.Anchored)
task.wait(.6)
print("NEJI PASS click, interruption")
r.CFrame=CFrame.new(pos+Vector3.new(21.5,0,-20.5))
local initial=h.Health
local distance=(r.Position-pos).Magnitude
assert(cast("Neji128"))
waitUntil(function() return h.Health<initial end,"corner")
assert(math.abs((r.Position-pos).Magnitude-distance-D.Field.push)<.1,"push")
assert(math.abs((c.PrimaryPart.Position-pos).Magnitude-distance+D.Field.step)<.1,"step")
waitUntil(function() return (c.PrimaryPart.Position-pos).Magnitude<.4 end,"empty field")
local before=hits
r.CFrame=CFrame.new(pos+Vector3.xAxis*5)
r.Anchored=true
waitUntil(function() return not c:GetAttribute("NejiCast") end,"field end",9)
assert(hits-before==24,"remaining pulses="..(hits-before))
local last=h.Health
task.wait(.4)
assert(last==h.Health)
print("NEJI PASS 26 field ticks, corner, push, empty return, re-entry and expiry")
