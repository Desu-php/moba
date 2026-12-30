--!strict
local Metrics=require(script.Parent.SimulationMetrics)
local CombatMetrics = require(script.Parent.CombatMetrics)
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.ProgressionConfig)
local Items = require(Shared.Config.ItemConfig)
local Logic = require(Shared.Game.ProgressionRules)
local Rules = Logic.configure(Config, Items.Items)
local Economy = require(script.Parent.EconomyService)
local Teams = require(script.Parent.TeamService)
local Learning = require(Shared.Abilities.HeroAbilityProgression)
local Progression = { Changed = Instance.new("BindableEvent") }
local records: { [Player]: Logic.Profile } = {}
local folders: { [Player]: Folder } = {}
local started = false
function Progression.Get(player: Player): Logic.Profile? return records[player] end
function Progression.GetFolder(player: Player): Folder? return folders[player] end
function Progression.Publish(player: Player, skipEquipment:boolean?)
 local data, folder = records[player], folders[player]; if not data or not folder then return end
 for _, key in { "Level", "CurrentXP", "TotalKills", "TotalDeaths", "TotalMinionKills", "Assists" } do
  folder:SetAttribute(key, (data :: any)[key])
 end
 local hero = tostring(player:GetAttribute("HeroId"))
 local heroChanged = folder:GetAttribute("ProgressionHero") ~= hero
 if heroChanged or folder:GetAttribute("ProgressionLevel") ~= data.Level then
  if heroChanged then
   for previous in data.Learned do folder:SetAttribute("Rank_"..previous, nil) end
  end
  Learning.apply(data.Learned, hero, data.Level)
  for line, rank in data.Learned do folder:SetAttribute("Rank_"..line, rank) end
  local character = player.Character
  if character then
   if hero == "Madara" then character:SetAttribute("MadaraEyeRank", data.Learned.MadaraEye or 0)
   elseif hero == "Sasuke" then character:SetAttribute("SasukeEyeRank", data.Learned.SasukeEyes or 0)
   elseif hero == "Obito" then character:SetAttribute("ObitoEyeRank", data.Learned.ObitoEye or 0) end
  end
  folder:SetAttribute("ProgressionHero", hero)
  folder:SetAttribute("ProgressionLevel", data.Level)
 end
 folder:SetAttribute("XPToNextLevel", Rules.required(data.Level)); folder:SetAttribute("Gold", Economy.GetGold(player))
 -- XP, gold ticks and scoreboard updates do not mutate inventory.
 if not skipEquipment then
  for id,item in Items.Items do
   folder:SetAttribute("Own_"..id,data.Owned[id]==true)
   local stack=data.Charges[id]
   if item.Stack then folder:SetAttribute("Count_"..id,if stack then #stack else 0) end
   if item.Stack or item.ActiveCooldown or item.PassiveCooldown then
    folder:SetAttribute("Ready_"..id,data.ReadyAt[id])
   end
   folder:SetAttribute("RefundUntil_"..id,if stack then stack[#stack] else data.RefundUntil[id])
  end
  folder:SetAttribute("NextThrow",data.NextThrow)
 end
 folder:SetAttribute("Revision", ((folder:GetAttribute("Revision") or 0) :: number) + 1)
end
function Progression.ArenaLevel(player:Player)
 local data=records[player]
 if not data then return end
 data.Level=Config.MaxLevel
 data.CurrentXP=0
 Progression.Publish(player,true)
 local match=Teams.GetState()
 Progression.Changed:Fire(player,"Arena",0,if match then match.roundId else nil)
end
function Progression.ResetPlayer(player: Player)
 if folders[player] then
  for key in folders[player]:GetAttributes() do
   if string.sub(key, 1, 5) == "Rank_" then folders[player]:SetAttribute(key, nil) end
  end
  folders[player]:SetAttribute("ProgressionLevel", nil)
 end
 records[player] = Rules.new(); Economy.ResetPlayerEconomy(player)
 local match = Teams.GetState()
 Progression.Publish(player); Progression.Changed:Fire(player, "Reset", 0, if match then match.roundId else nil)
end
function Progression.ResetMatch()
 for _, player in Players:GetPlayers() do Progression.ResetPlayer(player) end
end
function Progression.Restore(player: Player, profile: Logic.Profile, gold: number)
 assert(folders[player], "Resume requires an initialized player")
 records[player] = profile
 Economy.Restore(player, gold)
 Progression.Publish(player)
end
function Progression.AddXP(player: Player, amount: number): number
 local data = records[player]; if not data or not Economy.IsEligible(player) then return 0 end
 local levels, accepted = Rules.addXP(data, amount)
 if levels > 0 then CombatMetrics.level(player.UserId,data.Level,levels,workspace:GetServerTimeNow()) end
 if accepted > 0 then
  local match = Teams.GetState()
  Progression.Publish(player,true); Progression.Changed:Fire(player, "XP", levels, if match then match.roundId else nil)
 end
 return levels
end
function Progression.Increment(player: Player, key: string)
 local data = records[player]; if not data or not Economy.IsEligible(player) then return end
 if key == "TotalKills" then data.TotalKills += 1
 elseif key == "TotalDeaths" then data.TotalDeaths += 1
 elseif key == "TotalMinionKills" then data.TotalMinionKills += 1
 elseif key == "Assists" then data.Assists += 1 else return end
 Progression.Publish(player,true)
end
function Progression.Equip(player: Player, id: string): boolean
 local data, item = records[player], Items.Items[id]
 if not data or not item or not item.Permanent or data.Owned[id] or not Economy.IsEligible(player) then return false end
 if not Rules.hasRoom(data.Owned, id) then return false end
 Rules.recordPurchase(data, id, workspace:GetServerTimeNow())
 local match = Teams.GetState()
 Progression.Publish(player); Progression.Changed:Fire(player, "Equipment", 0, if match then match.roundId else nil); return true
end
function Progression.Unequip(player: Player, id: string)
 local data = assert(records[player])
 data.Owned[id] = nil
 data.RefundUntil[id] = nil
 local match = Teams.GetState()
 Progression.Publish(player)
 Progression.Changed:Fire(player, "Equipment", 0, if match then match.roundId else nil)
end
function Progression.Start()
 if started then return end; started = true
 local levelUp = Instance.new("RemoteEvent")
 levelUp.Name = "HeroLevelUp"
 levelUp.Parent = game:GetService("ReplicatedStorage")
 Progression.Changed.Event:Connect(function(player: Player, reason: string, levels: number, roundId: number?)
  local match, data, hero = Teams.GetState(), records[player], player.Character
  if reason ~= "XP" or levels <= 0 or not match or match.phase ~= "InProgress" or match.roundId ~= roundId then return end
  if data and hero and hero:GetAttribute("RoundId") == roundId then Metrics.calls+=1; levelUp:FireAllClients(hero, data.Level, roundId) end
 end)
 Economy.GoldChanged.Event:Connect(function(player: Player, _balance: number, _delta: number, _reason: string, roundId: number?)
  local match = Teams.GetState(); if match and roundId ~= match.roundId then return end
  Progression.Publish(player,true)
 end)
 local function add(player: Player)
  if folders[player] then return end
  local folder = Instance.new("Folder"); folder.Name = "HeroState"; folder.Parent = player; folders[player] = folder
  player:GetAttributeChangedSignal("HeroId"):Connect(function() Progression.Publish(player) end)
  -- A returning Player must never publish the starting wallet or emit Reset.
  -- TeamService validates the reservation before Restore supplies any values.
  local saved = Teams.Snapshot(player.UserId)
  local match = Teams.GetState()
  if saved and match and match.phase == "InProgress" and saved.roundId == match.roundId
   and not saved.consumed and saved.expiresAt > workspace:GetServerTimeNow() then return end
  Progression.ResetPlayer(player)
  if require(script.Parent.GameModeService).Layout().id=="Arena" then Progression.ArenaLevel(player) end
 end
 Players.PlayerAdded:Connect(add)
 local function releasePlayer(player: Player)
  records[player] = nil; Economy.Remove(player)
  if folders[player] then folders[player]:Destroy(); folders[player] = nil end
 end
 -- Give the match its snapshot before removing player-owned state.
 Players.PlayerRemoving:Connect(function(player) task.defer(releasePlayer, player) end)
 for _, player in Players:GetPlayers() do add(player) end
end
return Progression
