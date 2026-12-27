--!strict
if not game:GetService("RunService"):IsStudio() then return end
local storage=game.ReplicatedStorage
local state=storage:WaitForChild("SurvivalState")
local services=game.ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local teams=require(services.TeamService)
local heroes=require(services.HeroService)
local prog=require(services.HeroProgressionService)
local function waitFor(key:string,test:()->any)
 local stop=os.clock()+40
 repeat
  if test() then return end
  task.wait(.05)
 until os.clock()>stop
 error("timeout "..key)
end
local function run()
 waitFor("host",function() return teams.Host() end)
 local p=assert(teams.Host())
 assert(teams.SetLobbyMode(p,"Arena") and teams.StartLobby(p))
 waitFor("draft",function() return state:GetAttribute("Phase")=="SelectingHeroes" end)
 assert(heroes.TrySelect(p,"OrangeNinja"))
 waitFor("battle",function() return state:GetAttribute("Phase")=="InProgress" end)
 local folder=state:WaitForChild("ArenaLoot")
 local data=assert(prog.Get(p))
 local function get(id:string):Vector3Value?
  for _,node in folder:GetChildren() do
   if node:IsA("Vector3Value") and node:GetAttribute("Item")==id then return node end
  end
  return nil
 end
 local function move(id:string)
  waitFor(id,function() return get(id) end)
  local point=assert(get(id)).Value
  assert(p.Character):PivotTo(CFrame.new(point+Vector3.yAxis*3))
 end
 move("Mirror")
 waitFor("auto",function() return data.Owned.Mirror end)
 local m=assert(p.Character)
 assert(not m:GetAttribute("ArenaShield"))
 waitFor("active",function() return data.ReadyAt.Mirror end)
 local cd=data.ReadyAt.Mirror
 assert(cd-workspace:GetServerTimeNow()>30)
 move("JoninVest")
 waitFor("swap",function() return data.Owned.JoninVest end)
 assert(not data.Owned.Mirror and assert(get("Mirror")):GetAttribute("Ready")==cd)
 assert(not m:GetAttribute("MirrorUntil"))
 waitFor("swap back",function() return data.Owned.Mirror end)
 assert(data.ReadyAt.Mirror==cd and not data.Owned.JoninVest)
 assert(m:FindFirstChildOfClass("Humanoid")).Health=0
 waitFor("death",function() return not data.Owned.Mirror and get("Mirror") end)
 assert(assert(get("Mirror")):GetAttribute("Ready")==cd)
 waitFor("respawn",function() return p.Character and p.Character~=m end)
 task.wait(1)
 local legendaries={}
 waitFor("two legends",function()
  for _,node in folder:GetChildren() do
   local id=node:GetAttribute("Item")
   if id=="SixPaths" or id=="AsuraBlade" or id=="RikudoArmor" then legendaries[id]=true end
  end
  local first=next(legendaries)
  return first and next(legendaries,first)
 end)
 waitFor("finish",function() return state:GetAttribute("Phase")=="Finished" end)
 assert(not folder.Parent)
 return "PASS"
end
local ok,result=pcall(run)
storage:SetAttribute("LootQA",tostring(result))
warn("LootQA",ok,result)
