--!strict
-- Run in the isolated --duel place. Both clients arrive at the same item together.
if not game:GetService("RunService"):IsStudio() then return end
local Test=game:GetService("StudioTestService")
local state=game.ReplicatedStorage:WaitForChild("SurvivalState")
local services=game.ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local teams=require(services.TeamService)
local heroes=require(services.HeroService)
local prog=require(services.HeroProgressionService)
local effects=require(services.EquipmentEffects)
local damage=require(services.DamageService)
local function waitFor(key:string,test:()->any)
 local stop=os.clock()+50
 repeat
  if test() then return end
  task.wait(.05)
 until os.clock()>stop
 error("timeout "..key)
end
local function run()
 waitFor("join",function() return teams.Count()==2 end)
 local host=assert(teams.Host())
 assert(teams.SetLobbyMode(host,"Arena") and teams.StartLobby(host))
 waitFor("draft",function() return state:GetAttribute("Phase")=="SelectingHeroes" end)
 local a,b=table.unpack(game:GetService("Players"):GetPlayers())
 for _,p in {a,b} do assert(heroes.TrySelect(p,"OrangeNinja")) end
 waitFor("battle",function() return state:GetAttribute("Phase")=="InProgress" end)
 local folder=state:WaitForChild("ArenaLoot")
 local function find(id:string?):Vector3Value?
  for _,node in folder:GetChildren() do
   if node:IsA("Vector3Value") then
    local item=node:GetAttribute("Item")
    if (id and item==id) or (not id and require(game.ReplicatedStorage.Shared.Game.ArenaLoot).Tier[item]==5) then return node end
   end
  end
  return nil
 end
 waitFor("mirror",function() return find("Mirror") end)
 local pos=assert(find("Mirror")).Value+Vector3.yAxis*3
 local pa,pb=assert(prog.Get(a)),assert(prog.Get(b))
 a.Character:PivotTo(CFrame.new(pos+Vector3.xAxis*1.6))
 b.Character:PivotTo(CFrame.new(pos-Vector3.xAxis*1.6))
 waitFor("claim",function() return pa.Owned.Mirror or pb.Owned.Mirror end)
 assert(pa.Owned.Mirror~=pb.Owned.Mirror and not find("Mirror"))
 if pb.Owned.Mirror then a,b=b,a;pa,pb=pb,pa end
 assert(effects.startCooldown(a.Character,"Mirror",workspace:GetServerTimeNow()))
 local due=pa.ReadyAt.Mirror
 assert(damage.Apply(b.Character,a.Character.Humanoid,100000,"Pure")>0)
 waitFor("transfer",function() return pb.Owned.Mirror end)
 assert(not pa.Owned.Mirror and pb.ReadyAt.Mirror==due)
 assert(not effects.startCooldown(b.Character,"Mirror",workspace:GetServerTimeNow()))
 waitFor("respawn",function() return a.Character and a.Character.Humanoid.Health>0 end)
 waitFor("legend",function() return find(nil) end)
 local node=assert(find(nil))
 local id=node:GetAttribute("Item")
 a.Character:PivotTo(CFrame.new(node.Value+Vector3.yAxis*3))
 waitFor("legendary equipped",function() return pa.Owned[id] end)
 task.wait(1.1)
 assert(damage.Apply(b.Character,a.Character.Humanoid,100000,"Pure")>0)
 waitFor("legendary dropped",function() return find(id) end)
 local rows=game:GetService("HttpService"):JSONDecode(state:GetAttribute("Standings"))
 for _,row in rows do
  if row.id==a.UserId then assert(row.collected==2 and row.guardTime>=1 and row.item==nil)
  else assert(row.id==b.UserId and row.treasure==1 and row.item=="Mirror") end
 end
 return "PASS single claim, death transfer, cooldown, legendary and awards"
end
local ok,result=pcall(run)
warn("DuelLoot",ok,result)
if Test:GetTestArgs()=="LootDuel" then Test:EndTest(if ok then result else "FAIL "..tostring(result)) end
