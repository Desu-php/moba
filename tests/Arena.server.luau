--!strict
-- StudioTestService fixture. Inject only into a local QA copy alongside Arena.client.luau.
local Test=game:GetService("StudioTestService")
if not game:GetService("RunService"):IsStudio() or Test:GetTestArgs()~="ArenaQA" then return end
local players=game:GetService("Players")
local s=game.ServerScriptService.Server.Services
local t0=os.clock()
local function waitFor(label:string,fn:()->any)
 -- Studio may spend more than a minute launching four separate processes.
 local stop=os.clock()+(if label=="join four clients" then 150 else 45)
 repeat
  if fn() then return end
  task.wait(.1)
 until os.clock()>stop
 error("Timeout: "..label)
end
local function run()
 local f=assert(game.ReplicatedStorage:WaitForChild("SurvivalState",45),"server initialization")
 local lobby=assert(f:WaitForChild("HostLobby",45),"lobby initialization")
 local map=assert(workspace:WaitForChild("Map",45),"map initialization")
 f:SetAttribute("ArenaQA",true)
 local teams=require(s.TeamService)
 local heroes=require(s.HeroService)
 local damage=require(s.DamageService)
 local pool=require(s.NarutoAbilityService)
 waitFor("join four clients",function()return teams.Count()==4 end)
 local village=require(game.ReplicatedStorage.Shared.Config.VillageLobby)
 local group=players:GetPlayers()
 local a,b,c,d=group[1],group[2],group[3],group[4]
 local function rig(p:Player): Model return assert(p.Character) end
 local function humanoid(p:Player): Humanoid return assert(rig(p):FindFirstChildOfClass("Humanoid")) end
 local function queue(mode:string)
  for i,p in group do
   local pad=assert(village.Pads[mode..#group.."_"..i])
   assert(pad.Mode==mode and pad.Size==#group and not pad.Training)
   waitFor("village avatar",function()
    return p:GetAttribute("InVillage") and p.Character and p.Character:GetAttribute("VillageVisitor")
      and teams.IsSpawnReady(p) and not p:GetAttribute("QueueStatus")
   end)
   -- Check the incomplete roster before allowing the fourth visitor in.
   if i==4 then
    waitFor("3/4 searching",function()
     for index,member in {a,b,c} do
      local key=mode..#group.."_"..index
      if member:GetAttribute("QueueStatus")~="Searching" or member:GetAttribute("QueueCount")~=3
        or member:GetAttribute("QueuePad")~=key or member:GetAttribute("QueueSide")~=village.Pads[key].Side
        or member:GetAttribute("QueueMode")~=pad.Mode or member:GetAttribute("QueueSize")~=4 then return false end
     end
     return true
    end)
    assert(f:GetAttribute("Phase")=="WaitingForPlayers" and not lobby:GetAttribute("Started"))
   end
   rig(p):PivotTo(CFrame.new(village.Origin+pad.Offset+Vector3.new(0,4,0)))
  end
  waitFor("complete roster enters draft",function()return f:GetAttribute("Phase")=="SelectingHeroes" end)
  assert(teams.MatchMode()==mode and teams.ExpectedPlayers()==4 and not workspace:GetAttribute("TrainingSize"))
  for i,p in group do
   assert(not p:GetAttribute("QueueStatus") and not p:GetAttribute("InVillage"))
   if mode=="SingleLane" then assert(p:GetAttribute("TeamId")==(if i%2==1 then "Blue" else "Red")) end
  end
 end
 queue("Arena")
 -- Compare the replay with the match roster, which can differ from village arrival order.
 local host=assert(teams.Host())
 assert(lobby:GetAttribute("Host")==host.UserId)
 for _,p in group do assert(heroes.TrySelect(p,"Madara")) end
 waitFor("battle",function()return f:GetAttribute("Phase")=="InProgress" end)
 local function ordered(p:Player):any
  for _,row in game:GetService("HttpService"):JSONDecode(f:GetAttribute("Standings") :: string) do if row.id==p.UserId then return row end end
  error("Missing arena standing for "..p.Name)
 end
 for i,p in group do
  assert(p:WaitForChild("HeroState"):GetAttribute("Level")==30)
  assert(p:GetAttribute("TeamId")=="Arena_"..p.UserId)
  assert(not require(s.ItemShopService).Availability(p))
  rig(p):PivotTo(CFrame.new(i*6,37,0))
 end
 assert(teams.IsEnemy(rig(a),rig(b)) and teams.IsEnemy(rig(a),rig(c)) and teams.IsEnemy(rig(a),rig(d)))
 assert(damage.Apply(rig(a),humanoid(b),100,"Pure")==0,"shield")
 task.wait(2.2)
 local hp=humanoid(c)
 for _,p in {a,b} do
  local h=humanoid(p)
  h.Health=h.MaxHealth*.4
  assert(pool.Get(p)).pool.mana=0
 end
 assert(damage.Apply(rig(b),hp,hp.MaxHealth*.4,"Pure")>0,"assist hit")
 assert(damage.Apply(rig(a),hp,100000,"Pure")>0,"kill hit")
 waitFor("score",function()return ordered(a).k==1 end)
 assert(ordered(b).a==1 and ordered(c).d==1 and ordered(a).damage>0)
 local poolA,poolB=assert(pool.Get(a)).pool,assert(pool.Get(b)).pool
 assert(poolA.mana>=poolA.maximum*.39 and poolB.mana>=poolB.maximum*.14,"mana")
 assert(humanoid(a).Health>=humanoid(a).MaxHealth*.64 and humanoid(b).Health>=humanoid(b).MaxHealth*.49,"heal")
 waitFor("respawn",function() return c.Character and c.Character~=hp.Parent and teams.IsSpawnReady(c) end)
 local stateC=c:WaitForChild("HeroState")
 assert(stateC:GetAttribute("Level")==30 and stateC:GetAttribute("TotalDeaths")==1)
 assert(f:GetAttribute("Wave")==0 and not map:FindFirstChild("Towers"))
 waitFor("finish",function()return f:GetAttribute("Phase")=="Finished" end)
 assert(f:GetAttribute("Winner")==a:GetAttribute("TeamId"))
 waitFor("replay",function()return f:GetAttribute("RoundId")==2 and f:GetAttribute("Phase")=="SelectingHeroes" end)
 assert(heroes.TrySelect(a,"OrangeNinja"))
 for _,p in {b,c,d} do assert(heroes.TrySelect(p,"Neji")) end
 waitFor("second battle",function()return f:GetAttribute("Phase")=="InProgress" end)
 assert(ordered(a).k==0 and ordered(c).d==0 and a:WaitForChild("HeroState"):GetAttribute("Level")==30)
 assert(teams.Host()==host and lobby:GetAttribute("Host")==host.UserId,"arena replay host")
 local ack=Instance.new("RemoteEvent")
 ack.Name="BadgeQA"
 local confirmed={}
 ack.OnServerEvent:Connect(function(p,step) if p==b then confirmed[step]=true end end)
 ack.Parent=f
 f:SetAttribute("ViewerQA",b.UserId)
 f:SetAttribute("OwnerQA",a.UserId)
 task.wait(2.2)
 for i,p in group do rig(p):PivotTo(CFrame.new(i*5,37,0)) end
 local now=workspace:GetServerTimeNow()
 assert(pool.TryCast(a,"ShadowClones",1,now,nil))
 assert(math.abs((rig(a):GetAttribute("Ready_ShadowClones")::number)-now-19)<.01,"shadow clone cooldown")
 local arena=require(s.ArenaService)
 local function score(killer,victim,count)
  for _=1,count do
   arena.death({at=workspace:GetServerTimeNow(),kind="Hero",victimUserId=victim.UserId,model=victim.Character},
    {[killer.UserId]={Kills=1}}, {})
  end
 end
 waitFor("clones on enemy screen",function()return confirmed[1] end)
 score(a,c,10)
 waitFor("legend badges",function()return confirmed[2] end)
 score(a,c,5)
 waitFor("upgraded badges",function()return confirmed[3] end)
 score(b,a,1)
 score(b,c,14)
 waitFor("cleared badges",function()return confirmed[4] end)
 require(s.AbilityService).ResetCooldowns(a)
 assert(assert(pool.Get(a)).clones.cooldownAt==0 and rig(a):GetAttribute("Ready_ShadowClones")==0,"refresh clone cooldown")
 ack:Destroy()
 waitFor("lobby",function()return f:GetAttribute("RoundId")==3 and f:GetAttribute("Phase")=="WaitingForPlayers" end)
 -- Visitors are assigned on arrival in Konoha. A full replay must retain
 -- the match host (checked above), but a new queue has its own first visitor.
 waitFor("four returning visitors and published host",function()
  local visitor=teams.Host()
  if not visitor or not table.find(group,visitor) or teams.Count()~=4 or teams.LobbyStarted()
    or teams.ExpectedPlayers()~=0 or lobby:GetAttribute("Host")~=visitor.UserId then return false end
  for _,p in group do
   if not p:GetAttribute("InVillage") or p:GetAttribute("TeamId") or teams.IsParticipant(p) then return false end
  end
  return true
 end)
 queue("SingleLane")
 local match=assert(teams.GetState())
 assert(match.teams.Blue.count==2 and match.teams.Red.count==2,"Expected balanced 2v2 after replay")
 for _,p in group do assert(heroes.TrySelect(p,"Neji")) end
 waitFor("lane",function()return f:GetAttribute("Phase")=="InProgress" end)
 assert(require(game.ReplicatedStorage.Shared.Config.JungleConfig).cooldown(rig(a),workspace:GetServerTimeNow(),38)==38)
 assert(not f:GetAttribute("Standings") and not map:GetAttribute("ArenaRadius"))
 assert((a:WaitForChild("HeroState"):GetAttribute("Level")::number)<30 and not rig(a):GetAttribute("Arena"))
 assert(map:FindFirstChild("Towers") and map:FindFirstChild("Bases"),"lane structures")
 task.wait(2)
 return "PASS 4 clients, full queues, clone badges + cooldown, FFA, shield, assist, damage, healing, mana, death, respawn, winner, replay, level 30, lobby, 2v2 ("..math.round(os.clock()-t0).."s)"
end
local ok,msg=pcall(run)
print("[ArenaQA]",if ok then msg else "FAIL "..tostring(msg))
Test:EndTest(if ok then msg else "FAIL "..tostring(msg))
