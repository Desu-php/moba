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
local opening={{94,10,26,4},{131,12,37,5},{282,23},{305,25},{127,12,35,5},{92,10,26,4}}
for i=1,12 do
 local expected=opening[(i-1)%6+1]
 for slot,member in camps[i].members do
  local index=if slot==1 then 1 else 3
  assert(member.hp.MaxHealth==expected[index] and member.damage==expected[index+1],camps[i].id)
 end
end
for i=1,6 do kill(i) end
local profile=require(S.HeroProgressionService).Get(p)
local xp=profile.CurrentXP
for lvl=1,profile.Level-1 do xp+=100+50*(lvl-1) end
print("[ForestQA] rewards",kills,xp,profile.Level)
local shared=game.ReplicatedStorage.Shared
local rewards=require(shared.Config.ProgressionConfig).MinionRewards
local waveXP=0
for _,kind in require(shared.Config.MinionConfig).waveAt(0) do waveXP+=rewards[kind].XP end
assert(kills==340 and xp==4*waveXP)
assert(m:GetAttribute("SpiritUntil") and m:GetAttribute("VitalityUntil"))
local t=workspace:GetServerTimeNow()
assert(require(game.ReplicatedStorage.Shared.Config.JungleConfig).cooldown(m,t,10)==9)
local state=match.GetState()
state.startedAt=t-725
for i=13,14 do camps[i].logic.respawnAt=t end
task.wait(.7)
assert(camps[13].members[1].hp.MaxHealth==3200 and camps[13].members[1].damage==64)
assert(camps[14].members[1].hp.MaxHealth==6400 and camps[14].members[1].damage==105)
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
