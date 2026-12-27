--!strict
-- Local QA copy only. Start an Arena with one tester and force the first roll to RefreshScroll.
if not game:GetService("RunService"):IsStudio() then return end
local services=game.ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local function waitFor(name:string,condition:()->any)
 local deadline=os.clock()+45
 repeat
  if condition() then return end
  task.wait(.05)
 until os.clock()>deadline
 error("Timeout "..name)
end
local function run()
 local state=game.ReplicatedStorage:WaitForChild("SurvivalState")
 local teams=require(services.TeamService)
 local heroes=require(services.HeroService)
 local abilities=require(services.AbilityService)
 local naruto=require(services.NarutoAbilityService)
 local rules=require(game.ReplicatedStorage.Shared.Game.ArenaRules)
 waitFor("host",function() return teams.Host() end)
 local player=assert(teams.Host())
 assert(teams.SetLobbyMode(player,"Arena") and teams.StartLobby(player))
 waitFor("draft",function() return state:GetAttribute("Phase")=="SelectingHeroes" end)
 assert(heroes.TrySelect(player,"OrangeNinja"))
 waitFor("battle",function() return state:GetAttribute("Phase")=="InProgress" end)
 waitFor("warning",function() return state:GetAttribute("ScrollPosition") end)
 assert(state:GetAttribute("ScrollType")==rules.RefreshScroll)
 local m=assert(player.Character)
 local session=assert(naruto.Get(player))
 local now=workspace:GetServerTimeNow()
 local due=now+90
 session.q.cooldownAt=due
 session.clones.cooldownAt=due
 session.sage.cooldownAt=due
 session.gama.cooldownAt=due
 session.variants.cooldowns.Odama=due
 session.meditationRecallAt=due
 m:SetAttribute("Ready_KuramaThreeHead",due)
 m:SetAttribute("Ready_Rasengan",due)
 m:SetAttribute("Ready_GamakichiOil",due)
 m:SetAttribute("ArenaCombat",due)
 local hp=assert(m:FindFirstChildOfClass("Humanoid"))
 hp.Health=hp.MaxHealth*.5
 session.pool.mana=session.pool.maximum*.5
 local ok,reason=abilities.TryCast(player,1,m,"Rasengan")
 assert(not ok and reason=="Cooldown",reason)
 m:PivotTo(CFrame.new((state:GetAttribute("ScrollPosition") :: Vector3)+Vector3.yAxis*3))
 waitFor("pickup",function() return m:GetAttribute("ArenaRefreshAt") end)
 assert(not state:GetAttribute("ScrollPosition") and not m:GetAttribute("ArenaBuff"))
 assert(session.q.cooldownAt==0 and session.clones.cooldownAt==0 and session.sage.cooldownAt==0)
 assert(session.gama.cooldownAt==0 and session.meditationRecallAt==0 and not next(session.variants.cooldowns))
 assert(m:GetAttribute("Ready_KuramaThreeHead")==0 and m:GetAttribute("Ready_Rasengan")==0)
 assert(m:GetAttribute("Ready_GamakichiOil")==due and m:GetAttribute("ArenaCombat")==due)
 assert(hp.Health<hp.MaxHealth*.6 and session.pool.mana<session.pool.maximum*.95)
 local accepted,why=abilities.TryCast(player,2,m,"Rasengan")
 assert(accepted,why)
 local nextCast=session.q.cooldownAt
 assert(nextCast>workspace:GetServerTimeNow())
 task.wait(.4)
 assert(session.q.cooldownAt==nextCast,"refresh applied twice")
 return "PASS"
end
local success,result=pcall(run)
game.ReplicatedStorage:SetAttribute("RefreshQA",tostring(result))
warn("RefreshQA",success,result)
