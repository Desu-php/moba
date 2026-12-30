--!nocheck
-- CLI regression for server teardown. The five modules under test are inserted by
-- run-round-world.ps1. Geometry, engine events, clocks and actor services are doubles.
local JungleRules = require("../src/shared/Game/JungleRules")
local Minions = require("../src/shared/Config/MinionConfig")
local function noop() end
local function require(module) return module end
local Vector3 = {new=vector.create, one=vector.one, yAxis=vector.create(0,1,0)}
local CFrame = {new=function(x) return x end, Angles=function() return vector.one end}
local Color3 = {new=noop, fromRGB=noop}
local Enum = {Material={}, SurfaceType={}, PartType={}}
local instances, connections, delayed = {}, 0, {}
local task = {
	delay=function(_,f) local t=coroutine.create(f) delayed[t]=true return t end,
	cancel=function(t) assert(delayed[t]) delayed[t]=nil end,
}
local function connect()
	connections += 1
	local c = {Connected=true}
	function c:Disconnect()
		assert(self.Connected)
		self.Connected = false
		connections -= 1
	end
	return c
end
local function event() return {Event={Connect=connect}} end
local node = {}
function node:SetAttribute(k,v) self.attributes[k]=v end
function node:GetAttribute(k) return self.attributes[k] end
function node:FindFirstChild(name)
	for child in instances do if child.Parent==self and child.Name==name then return child end end
end
function node:GetChildren()
	local list={}
	for child in instances do if child.Parent==self then table.insert(list,child) end end
	return list
end
function node:Destroy()
	for _,child in self:GetChildren() do child:Destroy() end
	self.Parent=nil
	instances[self]=nil
end
local function object(kind,parent)
	local item=setmetatable({Name=kind,attributes={},Parent=parent},{__index=node})
	instances[item]=true
	return item
end
local Instance={new=object}
local function count()
	local n=0
	for _ in instances do n+=1 end
	return n
end
local workspace=object("Workspace")
local map=object("Map",workspace)
object("Ground",map)
local keep=object("Authored",map)
local spawns=object("SpawnPoints",map)
local sides={"Blue","Red"}
for _,team in sides do object(team,spawns) end
local profiles={Viper={tier=1,poison=2},Boss={tier=4,teamBuff="Renewal"}}
local config={
	MapConfig={Origin=vector.zero,Teams={Blue={Reverse=false},Red={Reverse=true}}},
	GameModeConfig={Teams={{Id="Blue"},{Id="Red"}}},
	MinionConfig=Minions,
	JungleConfig={Profiles=profiles,ValleyCamps={
		{Id="A",Kind="Viper",Offset=vector.zero},{Id="B",Kind="Boss",Offset=vector.one},
	}},
}
local shared={Config=config,Combat={},Game={JungleRules=JungleRules,ValleyPlan={Brush={}},MatchPacingRules={elapsed=function() return 0 end}}}
local storage={Shared=shared,WaitForChild=function() return shared end}
local game={ReplicatedStorage=storage,Players={GetPlayers=function() return {} end},ServerStorage=object("ServerStorage")}
function game:GetService(id) return self[id] end
local state={roundId=1, phase="InProgress"}
local layout={id="SingleLane",lanes={"Mid"},routes={Mid={vector.zero,vector.one}}}
local bound=false
local staticBuilds,resets=0,0
local sightResets=0
shared.Combat.TeamSight={reset=function() sightResets+=1 end}
local services={
	GameModeService={Layout=function() return layout end},
	TeamService={GetState=function() return state end,GetActiveTeams=function() return sides end},
	CombatLifeService={Died=event(), Reset=noop}, CombatService={AttackStarted=event()},
	DamageService={Applied=event(),AttackAttempt=event()}, StructureService={LaneRemaining=function() return 1 end},
	MinionAIService={GetCount=function() return 0 end, Reset=function() resets+=1 end},
	TrainingBots={stop=noop},GuardService={Stop=noop},DefenseSight={Stop=noop},CloneNavigation={Reset=noop},
	TowerService={Suspend=noop},NpcStream={reset=noop},NpcStrike={reset=noop},FountainService={Reset=noop},
	BaseService={Reset=function(n) assert(n==state.roundId+1) end},
	TowerFactory={Build=function(parent) object("Towers",parent) end},
	MapScenery={RestoreTrees=noop},
	ValleyVillage={Build=function() staticBuilds+=1 end},
	ValleyGround={
		Build=function(ground) bound=true object("ShinobiScenery",ground.Parent) end,
		Suspend=function() bound=false end,Resume=function() bound=true end,
	},
}
local script={Parent=services}
services.MapBuilder=(function()
-- LOAD MapBuilder
end)()
services.ForestControl=(function()
-- LOAD ForestControl
end)()
services.JungleService=(function()
-- LOAD JungleService
end)()
services.MinionSpawnerService=(function()
-- LOAD MinionSpawnerService
end)()
local World=(function()
-- LOAD RoundWorld
end)()

local baseline=nil
local camps, waves=services.JungleService, services.MinionSpawnerService
for sequence=1,28 do
	local path=if sequence<=25 then {"SingleLane","SingleLane","Arena","SingleLane"} else {"Arena","Arena","SingleLane"}
	for index,mode in path do
		local epoch=state.roundId
		assert(waves.HasRoom() and not waves.Step(),"old pending wave")
		if mode=="SingleLane" then
			local boss=index==2
			map:SetAttribute("ValleyBossEnabled",boss)
			services.MapBuilder.Complete(map)
			camps.Start(map,true)
			camps.Start(map,true)
			assert(connections==5 and #camps.GetAll()==(if boss then 2 else 1),"duplicate listener or stale camp")
			assert(bound and map:FindFirstChild("Towers") and map:FindFirstChild("ShinobiScenery"))
			assert(map:GetAttribute("StageRoundId")==epoch)
			waves.Wave(1,1)
			assert(not waves.HasRoom())
			workspace:SetAttribute("RenewalRed",1e6)
			services.ForestControl.strike("Viper",nil,nil,1)
			assert(next(delayed)~=nil)
			camps.Stop()
			assert(connections==0 and not next(delayed) and not workspace:GetAttribute("RenewalRed"))
		else
			assert(not bound and not map:FindFirstChild("Towers") and not map:FindFirstChild("ShinobiScenery"))
			assert(not map:FindFirstChild("Waypoints") and not map:GetAttribute("StageRoundId"))
		end
		World.reset(map,epoch+1)
		assert(sightResets==epoch,"old sight frame kept")
		state.roundId+=1
		assert(#camps.GetAll()==0 and not map:FindFirstChild("Jungle") and not workspace:FindFirstChild("JungleCamps"))
		assert(not map:GetAttribute("BattlefieldReady") and not map:GetAttribute("ValleyBossEnabled"))
		assert(keep.Parent==map and staticBuilds==1 and resets==epoch and connections==0 and not bound)
		baseline=baseline or count()
		assert(count()==baseline,"world objects leaked")
	end
end
assert(resets==109)
print("PASS RoundWorld: 25 Valley/Valley/Arena/Valley + 3 Arena/Arena/Valley sequences, 109 resets, stable object count",baseline,"no listeners, poison timers or pending waves")
