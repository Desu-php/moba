--!strict
local Metrics=require(script.Parent.SimulationMetrics)
local CombatMetrics = require(script.Parent.CombatMetrics)
local Training = require(game:GetService("ReplicatedStorage").Shared.Game.TrainingRules)
local Balance = require(game:GetService("ReplicatedStorage").Shared.Config.BalanceConfig)
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.ProgressionConfig)
local Rules = require(Shared.Game.RewardRules)
local Life = require(script.Parent.CombatLifeService)
local Teams = require(script.Parent.TeamService)
local Progression = require(script.Parent.HeroProgressionService)
local Economy = require(script.Parent.EconomyService)
local JungleRules=require(Shared.Game.JungleRules)
local Minions=require(Shared.Config.MinionConfig)
local Mode=require(script.Parent.GameModeService)
local Equipment=require(script.Parent.EquipmentEffects)
local Reward = {}
local started = false
local nextPassive = 0
-- Match scoreboard projection survives individual profile removal/reconnect.
local teamKills: { [string]: number } = {}
function Reward.GetTeamKills(id: string): number return teamKills[id] or 0 end
local awarded: { [Model]: number } = setmetatable({}, { __mode = "k" })
local function death(event: Life.Death, heroKill: RemoteEvent, lastHitGold: RemoteEvent)
 if awarded[event.model] == event.lifeId then return end
 awarded[event.model] = event.lifeId
 local state = Teams.GetState()
 if not state or event.roundId ~= state.roundId or state.phase ~= "InProgress" or not (Teams.IsActive(event.teamId) or Teams.IsNeutral(event.model)) then return end
 -- Elimination and match shutdown never turn into bounty events.
 if event.killer and not Teams.IsActive(event.killer.teamId) then event.killer = nil end
 local samples: { Rules.PlayerSample } = {}
 local recipients: { [number]: Player } = {}
 for _, player in Players:GetPlayers() do
  recipients[player.UserId] = player
  local model = player.Character
  local humanoid = if model then model:FindFirstChildOfClass("Humanoid") else nil
  local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
  table.insert(samples, { userId = player.UserId, teamId = tostring(player:GetAttribute("TeamId") or ""),
   active = Economy.IsEligible(player), alive = humanoid ~= nil and humanoid.Health > 0,
   inRange = root ~= nil and root:IsA("BasePart") and (root.Position - event.position).Magnitude <= Config.XPRange })
 end
 local bots=if workspace:GetAttribute("TrainingSize") then require(script.Parent.TrainingBots) else nil
 if bots then bots.samples(samples,event.position) end
 local minion = (Config.MinionRewards :: { [string]: Rules.Reward })[event.minionType]
 if event.kind == "Minion" and not Teams.IsNeutral(event.model) then
  minion = Config.laneRewards((event.model:GetAttribute("WaveElapsed") or 0) :: number)[event.minionType]
 end
 if Teams.IsNeutral(event.model) then
  local rewards = Config.laneRewards(workspace:GetServerTimeNow()-state.startedAt)
  local gold,xp=0,0
  for _,kind in Minions.WaveComposition do
   local bounty=rewards[kind]
   gold+=bounty.Gold;xp+=bounty.XP
  end
  minion=JungleRules.reward((event.model:GetAttribute("CampTier") or 1) :: number,gold,xp,
   (event.model:GetAttribute("PackSlot") or 1) :: number,(event.model:GetAttribute("PackSize") or 1) :: number,
   Mode.Layout().id=="SingleLane")
  -- Lane proximity never pays a second copy of camp XP.
  for _,sample in samples do sample.inRange=sample.inRange and event.killer~=nil and event.killer.userId==sample.userId end
 end
 local plan = Rules.plan(event, samples, minion, Config.HeroReward, Config.AssistReward, true)
 if event.kind=="Minion" and minion and not Teams.IsNeutral(event.model) then
  Rules.shareLane(plan,minion.Gold,if Mode.Layout().id=="Classic" then Config.ClassicShare else Config.SingleLaneShare)
 end
 local arena=Mode.Layout().id=="Arena"
 local final=false
 if arena then
  local arenaRules=require(Shared.Game.ArenaRules)
  if event.kind~="Hero" or not event.victimUserId or event.at>=state.startedAt+arenaRules.Duration then return end
  final=event.at>=state.startedAt+arenaRules.Duration-arenaRules.Final
  require(script.Parent.ArenaService).death(event,plan,recipients)
 elseif event.kind=="Hero" and event.victimUserId then
  -- PlayerRemoving may have taken the snapshot in the same frame as
  -- lethal damage, before the ledger claimed this life. Arena uses its board.
  local saved=Teams.Snapshot(event.victimUserId)
  if saved and not saved.consumed and saved.roundId==event.roundId then
   saved.profile.TotalDeaths+=1
  end
 end
 local killer = event.killer
 if event.kind=="Hero" and event.victimUserId and recipients[event.victimUserId] then
  CombatMetrics.death(event.victimUserId,event.at,final)
 elseif event.kind=="Minion" and event.minionType=="Guard" then
  CombatMetrics.objective(state.roundId,"Guard",event.at)
 end
 if event.kind == "Hero" and killer and killer.teamId ~= event.teamId then
  local attacker = if killer.userId then recipients[killer.userId] else nil
  local victim = if event.victimUserId then recipients[event.victimUserId] else nil
  local attackerName = if attacker then attacker.DisplayName else killer.sourceName or killer.teamId
  Metrics.calls+=1
  heroKill:FireAllClients(attackerName, killer.teamId, if victim then victim.DisplayName else event.model.Name,
   event.teamId, event.roundId, bots ~= nil and killer.userId ~= nil and killer.userId <= Training.id(1), event.model:GetAttribute("TrainingBotId") ~= nil)
 end
 for id, grant in plan do
  local player = recipients[id]
  local model=if player then player.Character elseif bots then bots.character(id) else nil
  local profile=if player then Progression.Get(player) elseif model then require(script.Parent.CharacterStatsService).BotProfile(model) else nil
  if model and profile and profile.Owned.HarvestCrystal then
   local gain=if event.kind=="Hero" then (if grant.Kills>0 then 200 elseif grant.Assists>0 then 80 else 0)
    elseif event.kind=="Minion" and grant.MinionKills>0 and event.minionType~="Guard" then (if Teams.IsNeutral(event.model) then 40 else 20) else 0
   if gain>0 then Equipment.restore(model,gain) end
  end
  if not player then
   local teamId=if bots then bots.grant(id,grant) else nil
   if teamId and grant.Kills>0 then teamKills[teamId]=(teamKills[teamId] or 0)+grant.Kills end
   continue
  end
  if event.kind=="Hero" and event.victimUserId and (grant.Kills>0 or grant.Assists>0) then
   CombatMetrics.takedown(id,event.victimUserId,event.at,grant.Kills>0,final)
  elseif grant.MinionKills>0 and event.minionType~="Guard" then
   CombatMetrics.lastHit(id,event.model:GetAttribute("CampTier") :: number?)
  end
  if not arena and grant.XP > 0 then Progression.AddXP(player, grant.XP) end
  if not arena and grant.Gold > 0 then
   local credited = Economy.AddGold(player, grant.Gold, if grant.Assists > 0 then "Assist" elseif event.kind=="Minion" and grant.MinionKills==0 then "LaneShare" else "Kill")
   if grant.MinionKills > 0 and credited > 0 then
    Metrics.calls+=1; lastHitGold:FireClient(player, event.position, credited, event.roundId)
   end
  end
  if grant.Kills > 0 then
   Progression.Increment(player, "TotalKills")
   local teamId = tostring(player:GetAttribute("TeamId") or "")
   teamKills[teamId] = (teamKills[teamId] or 0) + grant.Kills
  end
  if grant.Deaths > 0 then Progression.Increment(player, "TotalDeaths") end
  if grant.MinionKills > 0 then Progression.Increment(player, "TotalMinionKills") end
  if grant.Assists > 0 then Progression.Increment(player, "Assists") end
 end
end
function Reward.Update(now: number)
 local state = Teams.GetState()
 if not state or state.phase ~= "InProgress" then nextPassive = 0; return end
 if nextPassive == 0 then nextPassive = state.startedAt + Config.PassiveInterval end
 if now < nextPassive then return end
 nextPassive = now + Config.PassiveInterval
 local amount = if Mode.Layout().id=="Classic" then Config.PassiveGold else Config.SingleLanePassive
 for _, player in Players:GetPlayers() do Economy.AddGold(player, amount, "Passive") end
 if workspace:GetAttribute("TrainingSize") then require(script.Parent.TrainingBots).pay(nil,amount) end
end
function Reward.Reset() nextPassive = 0; table.clear(awarded); table.clear(teamKills); Life.ResetHistory() end
function Reward.Start(heroKill: RemoteEvent, lastHitGold: RemoteEvent)
 if started then return end; started = true
 Life.SummonKilled.Event:Connect(function(player: Player?, victim: Model, botId: number?)
  local state=Teams.GetState()
  if not state or state.roundId~=victim:GetAttribute("RoundId") then return end
  local bots=if botId and workspace:GetAttribute("TrainingSize") and Mode.Layout().id=="SingleLane"
   then require(script.Parent.TrainingBots) else nil
  local killer: Instance?=if player then player elseif bots and botId then bots.character(botId) else nil
  if not killer or killer:GetAttribute("TeamId")==victim:GetAttribute("TeamId") then return end
  local large=victim:HasTag("MadaraWoodDragon") or victim:GetAttribute("NagatoSummonKind")=="RinneStatue"
  local amount=Balance.summonGold(victim:GetAttribute("NativeNarutoClone")==true,victim:HasTag("MadaraWoodClone"),large)
  if player and Economy.IsEligible(player) then
   Economy.AddGold(player,amount,"Summon")
  elseif bots and state.phase=="InProgress" and killer:GetAttribute("RoundId")==state.roundId then
   bots.pay(tostring(killer:GetAttribute("TeamId")),amount)
  end
 end)
 Life.Died.Event:Connect(function(event: Life.Death) death(event, heroKill, lastHitGold) end)
end
return Reward
