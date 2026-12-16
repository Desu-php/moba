--!strict
-- Run on the Server in a fresh Studio match. No bots or forged player sessions.
-- Choose OrangeNinja for the summon stress case. Other heroes can join the central fight.
local run=game:GetService("RunService")
assert(run:IsStudio() and run:IsServer())
local players=game:GetService("Players")
local s=game.ServerScriptService.Server.Services
local match=assert(require(s.MatchService).GetState())
assert(match.phase=="InProgress")
local dev=require(s.DeveloperCommandService)
local ability=require(s.AbilityService)
local summons=require(s.NarutoSummonService)
local cfg=require(game.ReplicatedStorage.Shared.Abilities.NarutoDefinitions).Clones
local rounds=script:GetAttribute("Cycles") or 2
local group=players:GetPlayers()
local gather=script:GetAttribute("Gather")==true
local cooldown=math.max(cfg.Lifetime+3,41)
local stats=game:GetService("Stats")
local log={}
local function record(case:string)
 local state=game.ReplicatedStorage.SurvivalState
 local sample=string.format("%s players=%d frame=%s jobs=%s NPC=%s traffic=%s MB=%.1f instances=%d",
  case,#players:GetPlayers(),tostring(state:GetAttribute("ServerFrame")),tostring(state:GetAttribute("ServerJobs")),
  tostring(state:GetAttribute("ServerUnits")),tostring(state:GetAttribute("ServerTraffic")),stats:GetTotalMemoryUsageMb(),stats.InstanceCount)
 table.insert(log,sample)
 if #log>10 then table.remove(log,1) end
 script:SetAttribute("Samples",table.concat(log,"\n"))
 print(sample)
end
for i,p in group do
 local m=assert(p.Character)
 if gather then
  local a=i*2*math.pi/#group
  local origin=require(game.ReplicatedStorage.Shared.Config.MapConfig).Origin
  m:PivotTo(CFrame.lookAt(origin+Vector3.new(math.cos(a)*10,6,math.sin(a)*10),origin+Vector3.yAxis*6))
 end
end
task.wait(6)
record("idle")
local total=0
for cycle=1,rounds do
 for _,p in group do
  if p:GetAttribute("HeroId")=="OrangeNinja" then assert(dev.Execute(p,"level 30")) end
 end
 task.wait(.5)
 local start=os.clock()
 local expected=0
 for _,p in group do
  if p:GetAttribute("HeroId")~="OrangeNinja" then continue end
  assert(dev.Execute(p,"refresh"))
  local ok,reason=ability.TryCast(p,100000+cycle,p.Character,"ShadowClones")
  assert(ok,reason)
  expected+=cfg.MassCount
 end
 assert(expected>0,"select OrangeNinja")
 local peak=0
 repeat run.Heartbeat:Wait() peak=math.max(peak,summons.GetCount()) until os.clock()-start>3
 script:SetAttribute("Peak",peak)
 if not gather then assert(peak==expected,"summon count mismatch") end
 record("cast "..cycle)
 task.wait(cfg.Lifetime)
 record("expiry "..cycle)
 assert(summons.GetCount()==0,"clones still registered")
 total+=1
 script:SetAttribute("Completed",total)
 if cycle<rounds then task.wait(math.max(0,cooldown-(os.clock()-start))) end
end
