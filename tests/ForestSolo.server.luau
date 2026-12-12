-- Studio-only acceptance test. Inject into a fresh Play server, never into the release.
assert(game:GetService("RunService"):IsStudio())
local deadline=os.clock()+40
local p=game.Players:GetPlayers()[1] or game.Players.PlayerAdded:Wait() local S=game.ServerScriptService.Server.Services local match=require(S.MatchService) local heroes=require(S.HeroService) local dev=require(S.DeveloperCommandService)
repeat assert(os.clock()<deadline,"Start timed out");dev.Execute(p,"solo") heroes.TrySelect(p,"OrangeNinja") task.wait(.25) until match.GetState().phase=="InProgress"
task.wait(.7)
local m=p.Character local root=m.HumanoidRootPart root:SetNetworkOwner(nil)
local camps=require(S.JungleService).GetAll()
local function go(v)
 root.CFrame=CFrame.new(v);root.AssemblyLinearVelocity=Vector3.zero;task.wait(.45)
end
go(camps[1].home+Vector3.new(0,0,8))
local dmg=require(S.DamageService)
local gold=require(S.EconomyService)
local kills=0
local conn=gold.GoldChanged.Event:Connect(function(user,_,delta,why) if p==user and why=="Kill" then kills+=delta end end)
local function kill(i)
 local c=camps[i]
 go(c.home+Vector3.new(6,0,0))
 for _,member in c.members do assert(dmg.Apply(m,member.hp,50000)>0,"failed on "..i) end
 task.wait(.3)
end
assert(#workspace.JungleCamps:GetChildren()==32)
for i=1,6 do kill(i) end
local profile=require(S.HeroProgressionService).Get(p)
local xp=profile.CurrentXP
for lvl=1,profile.Level-1 do xp+=100+50*(lvl-1) end
print("[ForestQA] rewards",kills,xp,profile.Level)
assert(kills==340 and xp==2600)
assert(m:GetAttribute("SpiritUntil") and m:GetAttribute("VitalityUntil"))
local t=workspace:GetServerTimeNow()
assert(require(game.ReplicatedStorage.Shared.Config.JungleConfig).cooldown(m,t,10)==9)
local state=match.GetState()
state.startedAt=t-725
for i=13,14 do camps[i].logic.respawnAt=t end
task.wait(.7)
kill(13);kill(14)
local team=p:GetAttribute("TeamId")
assert(workspace:GetAttribute("Renewal"..team)>t and workspace:GetAttribute("Siege"..team)>t)
print("[ForestQA] Boss buffs passed")
go(Vector3.new(18,36,-100));task.wait(3)
assert(workspace.Map.ShinobiScenery.Scroll1:GetAttribute("Owner")==team)
go(Vector3.new(-18,36,100));task.wait(3)
assert(workspace.Map.ShinobiScenery.Scroll2:GetAttribute("Owner")==team)
print("[ForestQA] Scrolls passed")
go(Vector3.new(-58,36,-165))
assert(m:GetAttribute("BrushHidden"))
conn:Disconnect()
print("[ForestQA] COMPLETE")
