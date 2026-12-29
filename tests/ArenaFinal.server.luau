--!nonstrict
-- Isolated Studio test for two human slots, run with the ArenaFinal argument.
local test=game:GetService("StudioTestService")
if not game:GetService("RunService"):IsStudio() or test:GetTestArgs()~="ArenaFinal" then return end
local function now() return workspace:GetServerTimeNow() end
local notes={}
local function record(msg)
 table.insert(notes,msg)
 print("[ArenaFinal]",msg)
end
local function waitFor(label,fn,timeout)
 local limit=now()+(timeout or 55)
 repeat
  if fn() then return end
  task.wait(.04)
 until now()>limit
 error("timeout "..label)
end
local function run()
 local rs=game.ReplicatedStorage
 local f=rs:WaitForChild("SurvivalState",45)
 local s=game.ServerScriptService.Server.Services
 local teams=require(s.TeamService)
 local heroes=require(s.HeroService)
 local damage=require(s.DamageService)
 local rules=require(rs.Shared.Game.ArenaRules)
 local loot=require(rs.Shared.Game.ArenaLoot)
 local village=require(rs.Shared.Config.VillageLobby)
 local origin=require(rs.Shared.Config.MapConfig).Origin+Vector3.yAxis
 local function rows()
  local byId={}
  for _,r in game:GetService("HttpService"):JSONDecode(f:GetAttribute("Standings")) do byId[r.id]=r end
  return byId
 end
 waitFor("visitors",function()
  local group=game.Players:GetPlayers()
  if #group~=2 then return false end
  for _,p in group do
   if not p:GetAttribute("InVillage") or not teams.IsSpawnReady(p) then return false end
  end
  return true
 end)
 local a,b=table.unpack(game.Players:GetPlayers())
 for i,p in {a,b} do p.Character:PivotTo(CFrame.new(village.Origin+village.Pads["Arena2_"..i].Offset+4*Vector3.yAxis)) end
 waitFor("draft",function() return f:GetAttribute("Phase")=="SelectingHeroes" end)
 assert(heroes.TrySelect(a,"Obito"))
 assert(heroes.TrySelect(b,"Kakashi"))
 waitFor("battle",function() return f:GetAttribute("Phase")=="InProgress" end)
 local started=teams.GetState().startedAt
 local finish=f:GetAttribute("ArenaEnds")
 local function at(t) waitFor(t,function()return now()>=started+t end) end
 local m=a.Character
 local h=m.Humanoid
 local function move(pos)
  m:PivotTo(CFrame.new(pos+Vector3.yAxis*3))
  m.HumanoidRootPart.AssemblyLinearVelocity=Vector3.zero
 end
 local seen={}
 f.ArenaLoot.ChildAdded:Connect(function(node)
  if loot.Tier[node:GetAttribute("Item")]==5 then
   table.insert(seen,node:GetAttribute("Item"))
   record(string.format("%s @%.2f",seen[#seen],now()-started))
  end
 end)
 for i=1,6 do
  waitFor("scroll "..i,function()return f:GetAttribute("ScrollPosition") and f:GetAttribute("ScrollType")==i end,6)
  local due=f:GetAttribute("ScrollAt")
  if i==3 then h.Health=h.MaxHealth*.4;m:SetAttribute("ArenaCombat",finish) end
  if i==6 then m:SetAttribute("Ready_ObitoVortex",finish) end
  move(f:GetAttribute("ScrollPosition"))
  waitFor("pickup "..i,function()return f:GetAttribute("ScrollAt")>due end,4)
  assert(now()>=due,"early pickup")
  if i==3 then assert(math.abs(h.Health/h.MaxHealth-.8)<.02,"heal")
  elseif i==6 then assert((m:GetAttribute("Ready_ObitoVortex") or 0)<=now() and m:GetAttribute("ArenaRefreshAt")>=due,"refresh")
  else
   assert(rules.active(m,i,now()) and m:GetAttribute("ArenaBuffUntil")>now()+11,"buff "..i)
  end
  move(origin+Vector3.xAxis*14)
 end
 record("6 scrolls")
 local old=b.Character
 assert(damage.Apply(m,old.Humanoid,100000,"Pure")>0)
 waitFor("kill and respawn",function() return rows()[a.UserId].k==1 and b.Character and b.Character~=old and teams.IsSpawnReady(b) end,7)
 assert(rows()[b.UserId].d==1 and rows()[b.UserId].k==0)
 at(25.3)
 assert(#seen==2 and seen[1]~=seen[2],"distinct legends")
 local guest=b.Character
 local guestHp=guest.Humanoid
 local release=assert(require(s.ObitoKamuiRoom).sendGuest(m,guest,12,function() end))
 assert(require(s.ObitoAbilityService).TryCast(a,"ObitoDimension",now(),nil))
 waitFor("Obito",function()return m:GetAttribute("ObitoDimension") end,3)
 local hp0,guest0=h.Health,guestHp.Health
 at(31)
 local loss=(hp0-h.Health)/h.MaxHealth
 record(string.format("1-0, loss %.1f%% / %.1f%%",loss*100,(guest0-guestHp.Health)*100/guestHp.MaxHealth))
 assert(guestHp.Health==guest0 and guest:GetAttribute("ObitoRealm"),"forced target")
 release()
 assert(not guest:GetAttribute("ObitoRealm"),"guest return")
 assert(require(s.KakashiField).dimension(guest,guest),"Kakashi self")
 at(34)
 local kakashiLoss=(guest0-guestHp.Health)/guestHp.MaxHealth
 record(string.format("self shelter %.1f%%",kakashiLoss*100))
 waitFor("finish",function()return f:GetAttribute("Phase")=="Finished" end,15)
 assert(f:GetAttribute("FinishReason")=="Time" and f:GetAttribute("Winner")==a:GetAttribute("TeamId"))
 local final=rows()
 record(string.format("Time winner 1-0, deaths %d/%d",final[a.UserId].d,final[b.UserId].d))
 assert(loss>.25 and loss<.49 and kakashiLoss>.15 and kakashiLoss<.4,"voluntary Kamui missed final zone")
 assert(final[a.UserId].k==1 and final[b.UserId].k==0 and final[a.UserId].d==1,"zone death")
end
local ok,msg=pcall(run)
test:EndTest((if ok then "PASS" else "FAIL "..tostring(msg)).." | "..table.concat(notes," | "))
