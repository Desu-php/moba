--!strict
-- StudioTestService fixture. Inject only into a local QA copy alongside Arena.client.luau.
local Test=game:GetService("StudioTestService")
if not game:GetService("RunService"):IsStudio() or Test:GetTestArgs()~="ArenaQA" then return end
local players=game.Players
local s=game.ServerScriptService.Server.Services
local t0=os.clock()
local function waitFor(label:string,fn:()->any)
 local stop=os.clock()+45
 repeat
  if fn() then return end
  task.wait(.1)
 until os.clock()>stop
 error("Timeout: "..label)
end
local function run()
 local f=game.ReplicatedStorage:WaitForChild("SurvivalState")
 f:SetAttribute("ArenaQA",true)
 local teams=require(s.TeamService)
 local heroes=require(s.HeroService)
 local damage=require(s.DamageService)
 local pool=require(s.NarutoAbilityService)
 waitFor("join",function()return teams.Count()>=3 end)
 local host=assert(teams.Host())
 assert(teams.SetLobbyMode(host,"Arena") and teams.StartLobby(host))
 waitFor("draft",function()return f:GetAttribute("Phase")=="SelectingHeroes" end)
 local a,b,c=table.unpack(players:GetPlayers())
 for _,p in {a,b,c} do assert(heroes.TrySelect(p,"Madara")) end
 waitFor("battle",function()return f:GetAttribute("Phase")=="InProgress" end)
 local function ordered(p:Player):any
  for _,row in game:GetService("HttpService"):JSONDecode(f:GetAttribute("Standings") :: string) do if row.id==p.UserId then return row end end
 end
 for i,p in {a,b,c} do
  assert(p.HeroState:GetAttribute("Level")==30)
  assert(p:GetAttribute("TeamId")=="Arena_"..p.UserId)
  assert(not require(s.ItemShopService).Availability(p))
  p.Character:PivotTo(CFrame.new(i*6,37,0))
 end
 assert(teams.IsEnemy(a.Character,b.Character) and teams.IsEnemy(a.Character,c.Character))
 assert(damage.Apply(a.Character,b.Character.Humanoid,100,"Pure")==0,"shield")
 task.wait(2.2)
 local hp=c.Character.Humanoid
 for _,p in {a,b} do
  local h=p.Character.Humanoid
  h.Health=h.MaxHealth*.4
  pool.Get(p).pool.mana=0
 end
 assert(damage.Apply(b.Character,hp,hp.MaxHealth*.4,"Pure")>0,"assist hit")
 assert(damage.Apply(a.Character,hp,100000,"Pure")>0,"kill hit")
 waitFor("score",function()return ordered(a).k==1 end)
 assert(ordered(b).a==1 and ordered(c).d==1 and ordered(a).damage>0)
 assert(pool.Get(a).pool.mana>=pool.Get(a).pool.maximum*.39 and pool.Get(b).pool.mana>=pool.Get(b).pool.maximum*.14,"mana")
 assert(a.Character.Humanoid.Health>=a.Character.Humanoid.MaxHealth*.64 and b.Character.Humanoid.Health>=b.Character.Humanoid.MaxHealth*.49,"heal")
 waitFor("respawn",function() return c.Character and c.Character~=hp.Parent and c.Character:FindFirstChild("Humanoid") and c.Character.Humanoid.Health>0 end)
 assert(c.HeroState:GetAttribute("Level")==30 and c.HeroState:GetAttribute("TotalDeaths")==1)
 assert(f:GetAttribute("Wave")==0 and not workspace.Map:FindFirstChild("Towers"))
 waitFor("finish",function()return f:GetAttribute("Phase")=="Finished" end)
 assert(f:GetAttribute("Winner")==a:GetAttribute("TeamId"))
 waitFor("replay",function()return f:GetAttribute("RoundId")==2 and f:GetAttribute("Phase")=="SelectingHeroes" end)
 for _,p in {a,b,c} do assert(heroes.TrySelect(p,"Neji")) end
 waitFor("second battle",function()return f:GetAttribute("Phase")=="InProgress" end)
 assert(ordered(a).k==0 and ordered(c).d==0 and a.HeroState:GetAttribute("Level")==30)
 assert(teams.Host()==host)
 waitFor("lobby",function()return f:GetAttribute("RoundId")==3 and f:GetAttribute("Phase")=="WaitingForPlayers" end)
 assert(teams.Host()==host and teams.SetLobbyMode(host,"SingleLane") and teams.StartLobby(host))
 waitFor("lane draft",function()return f:GetAttribute("Phase")=="SelectingHeroes" end)
 for _,p in {a,b,c} do assert(heroes.TrySelect(p,"Neji")) end
 waitFor("lane",function()return f:GetAttribute("Phase")=="InProgress" end)
 assert(not f:GetAttribute("Standings") and not workspace.Map:GetAttribute("ArenaRadius"))
 assert(a.HeroState:GetAttribute("Level")<30 and not a.Character:GetAttribute("Arena"))
 assert(workspace.Map:FindFirstChild("Towers") and workspace.Map:FindFirstChild("Bases"),"lane structures")
 task.wait(2)
 return "PASS 3 clients, FFA, shield, assist, damage, healing, mana, death, respawn, winner, replay, level 30, lobby, SingleLane ("..math.round(os.clock()-t0).."s)"
end
local ok,msg=pcall(run)
Test:EndTest(if ok then msg else "FAIL "..tostring(msg))
