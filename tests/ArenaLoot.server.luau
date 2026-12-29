--!nonstrict
-- Isolated copy only. All fixtures use the real two-player village queue.
local test=game:GetService("StudioTestService")
if not game:GetService("RunService"):IsStudio() or test:GetTestArgs()~=script.Name then return end
local players=game:GetService("Players")
local rs=game:GetService("ReplicatedStorage")
local marks={}
local function mark(text)
 table.insert(marks,text)
 print("[LootDuel]",text)
end
local function waitFor(label,check,timeout)
 local deadline=os.clock()+(timeout or 12)
 repeat
  if check() then return end
  task.wait(.04)
 until os.clock()>=deadline
 error("timeout "..label)
end
local function place(player,pos)
 local m=assert(player.Character)
 m.HumanoidRootPart.AssemblyLinearVelocity=Vector3.zero
 m:PivotTo(CFrame.new(pos+Vector3.yAxis*3))
end
local function run()
 local state=assert(rs:WaitForChild("SurvivalState",60))
 local s=game.ServerScriptService.Server.Services
 local teams=require(s.TeamService)
 local heroes=require(s.HeroService)
 local village=require(rs.Shared.Config.VillageLobby)
 waitFor("two village visitors",function()
  local group=players:GetPlayers()
  if #group~=2 then return false end
  for _,p in group do
   if not p:GetAttribute("InVillage") or not p.Character or not teams.IsSpawnReady(p) then return false end
  end
  return true
 end,75)
 local group=players:GetPlayers()
 for i,p in group do
  local pad=assert(village.Pads["Arena2_"..i])
  p.Character:PivotTo(CFrame.new(village.Origin+pad.Offset+Vector3.yAxis*4))
 end
 waitFor("draft",function() return state:GetAttribute("Phase")=="SelectingHeroes" end,40)
 assert(teams.MatchMode()=="Arena" and not workspace:GetAttribute("TrainingSize"))
 for _,p in group do assert(heroes.TrySelect(p,"OrangeNinja")) end
 waitFor("battle",function() return state:GetAttribute("Phase")=="InProgress" end,40)
 local center=require(rs.Shared.Config.MapConfig).Origin+Vector3.yAxis
 local env={s=s,state=state,group=group,mark=mark,waitFor=waitFor,place=place,center=center,mode=script.Name}
 local function park()
  for i,p in group do place(p,center+Vector3.zAxis*(if i==1 then 12 else -12)) end
 end
 env.park=park
 park()
 mark("2 village pads -> Arena")
 require(script.Parent.CheckRefresh)(env)
 if script.Name~="RefreshQA" then require(script.Parent.CheckDuel)(env) end
end
local ok,err=xpcall(run,debug.traceback)
local result=(if ok then "PASS" else "FAIL "..tostring(err)).." | "..table.concat(marks," | ")
rs:SetAttribute(script.Name,result)
print("[LootDuel]",result)
test:EndTest(result)
