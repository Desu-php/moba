--!strict
-- Studio > Server only, start a fresh full match as OrangeNinja, no movement.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer())
local services = game.ServerScriptService.Server.Services
local ai = require(services.MinionAIService)
local spawner = require(services.MinionSpawnerService)
local summons = require(services.NarutoSummonService)
local state = require(game.ReplicatedStorage.Shared.Abilities.CloneState)
local config = require(game.ReplicatedStorage.Shared.Abilities.NarutoDefinitions).Clones
local rules = state.configure(config)
local match = assert(require(services.MatchService).GetState())
local player = assert(game.Players:GetPlayers()[1])
local char = assert(player.Character)
assert(match.phase == "InProgress" and player:GetAttribute("HeroId") == "OrangeNinja")
local stats = game:GetService("Stats")
local function sample(name: string, seconds: number)
 local dt, cpu, costs = {}, {}, {}
 local last = -1
 local start = os.clock()
 repeat
  table.insert(dt, run.Heartbeat:Wait()*1000)
  table.insert(cpu, stats.HeartbeatTime*1000)
  local cost = workspace:GetAttribute("SurvivalAIUpdateMs")
  if cost and cost ~= last then table.insert(costs,cost) last=cost end
 until os.clock()-start>=seconds
 local function pct(series: {number}, q: number)
  table.sort(series)
  return series[math.ceil(#series*q)] or -1
 end
 script:SetAttribute(name, string.format("frames=%d dt95/99/max=%.2f/%.2f/%.2f hb95=%.2f ai95=%.2f units=%d clones=%d instances=%d MB=%.1f",
  #dt,pct(dt,.95),pct(dt,.99),pct(dt,1),pct(cpu,.95),pct(costs,.95),ai.GetCount(),summons.GetCount(),stats.InstanceCount,stats:GetTotalMemoryUsageMb()))
end
match.nextWaveAt=workspace:GetServerTimeNow()+600
while spawner.Step() do run.Heartbeat:Wait() end
ai.Reset()
ai.SetRunning(true)
sample("Quiet",4)
local time=workspace:GetServerTimeNow()
local domain=state.new(tostring(player.UserId),match.roundId,1)
local burst=assert(rules.begin(domain,time,1,config.MassCount,0))
local total,worst,parts=0,0,0
for i=1,config.MassCount do
 repeat run.Heartbeat:Wait() until workspace:GetServerTimeNow()>=burst.nextAt
 local copy=assert(rules.spawnOne(domain,burst,workspace:GetServerTimeNow(),true,false))
 local stamp=os.clock()
 local m=assert(summons.Spawn(player,char,domain,copy,{} :: any))
 local ms=(os.clock()-stamp)*1000
 total+=ms
 worst=math.max(worst,ms)
 parts+=#m:GetDescendants()+1
end
script:SetAttribute("Spawn",string.format("sum=%.2f max=%.2f objects=%d",total,worst,parts))
sample("Pack",5)
local lanes=require(services.GameModeService).Layout().lanes
local cap=require(game.ReplicatedStorage.Shared.Config.MinionConfig).MaxActiveNPCs
for i=1,cap do
 assert(spawner.Spawn(if i%2==0 then "Blue" else "Red",lanes[math.floor((i-1)/2)%#lanes+1],if math.floor((i-1)/(2*#lanes))%4==3 then "Ranged" else "Melee",math.ceil(i/(2*#lanes))))
 if i%6==0 then run.Heartbeat:Wait() end
end
sample("Crowd",6)
sample("Cleanup",12)
assert(summons.GetCount()==0)
script:SetAttribute("Done",true)
