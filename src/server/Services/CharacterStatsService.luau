--!strict
local Players = game:GetService("Players")
local CombatMetrics = require(script.Parent.CombatMetrics)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.ProgressionConfig)
local Logic = require(Shared.Game.ProgressionRules)
local Rules = Logic.configure(Config, require(Shared.Config.ItemConfig).Items)
local SasukeConfig=require(Shared.Config.SasukeStatsConfig)
local SasukeStats=Logic.configure(SasukeConfig.Progression,require(Shared.Config.ItemConfig).Items)
local NagatoProgression=require(Shared.Config.NagatoStatsConfig)
local NagatoStats=Logic.configure(NagatoProgression, require(Shared.Config.ItemConfig).Items)
local ItachiStats=Logic.configure(require(Shared.Config.ItachiStatsConfig),require(Shared.Config.ItemConfig).Items)
local NejiStats=Logic.configure(require(Shared.Config.NejiStatsConfig),require(Shared.Config.ItemConfig).Items)
local ZabuzaStats=Logic.configure(require(Shared.Config.ZabuzaStatsConfig),require(Shared.Config.ItemConfig).Items)
local GuyStats=Logic.configure(require(Shared.Config.GuyStatsConfig),require(Shared.Config.ItemConfig).Items)
local MadaraStats=Logic.configure(require(Shared.Config.MadaraStatsConfig),require(Shared.Config.ItemConfig).Items)
local ObitoStats=Logic.configure(require(Shared.Config.ObitoStatsConfig),require(Shared.Config.ItemConfig).Items)
local KakashiStats=Logic.configure(require(Shared.Config.KakashiStatsConfig), require(Shared.Config.ItemConfig).Items)
local NarutoConfig=require(Shared.Config.NarutoStatsConfig)
local NarutoStats=Logic.configure(NarutoConfig.Progression,require(Shared.Config.ItemConfig).Items)
local Progression = require(script.Parent.HeroProgressionService)
local Fighters = require(script.Parent.FighterStateService)
local Teams = require(script.Parent.TeamService)
local Layers = require(Shared.Abilities.StatLayers)
local Resource = require(Shared.Abilities.NarutoResources)
local modifiers: {[Model]: Layers.Layers} = setmetatable({}, {__mode="k"})
type AttributeLayer={strength:number,agility:number,speedMultiplier:number}
local attributeLayers:{[Model]:{[string]:AttributeLayer}}=setmetatable({}, {__mode="k"})
local function attributes(model:Model?):AttributeLayer
 local result={strength=0,agility=0,speedMultiplier=1}
 for _,layer in (if model then attributeLayers[model] else nil) or {} do
  result.strength=math.max(result.strength,layer.strength);result.agility=math.max(result.agility,layer.agility)
  result.speedMultiplier=math.max(result.speedMultiplier,layer.speedMultiplier)
 end
 return result
end
local Stats = {}
-- Equipment changes are snapshotted at the same boundary as the HUD. Periodic
-- damage can read an attacker's item bonuses without recalculating hero layers.
local equipped:{[Model]:Logic.Stats}=setmetatable({}, {__mode="k"}) :: any
function Stats.Equipment(model:Model):Logic.Stats?
 return equipped[model]
end
local connections: { [Player]: { RBXScriptConnection } } = {}
local healthConnections: { [Player]: RBXScriptConnection } = {}
local bonusConnections: { [Player]: RBXScriptConnection } = {}
local regenConnections: { [Player]: RBXScriptConnection } = {}
local applied: { [Player]: Model } = {}
local started = false
local function calculate(heroId:string,model:Model?,profile:Logic.Profile):Logic.Stats
 local bonus = if model then model:GetAttribute("StrengthBonus") else nil
 local extra=attributes(model)
 local rules=if heroId=="Itachi" then ItachiStats elseif heroId=="Neji" then NejiStats elseif heroId=="Zabuza" then ZabuzaStats elseif heroId=="Guy" then GuyStats elseif heroId=="Madara" then MadaraStats elseif heroId=="Obito" then ObitoStats elseif heroId=="Sasuke" then SasukeStats elseif heroId=="Nagato" then NagatoStats elseif heroId=="Kakashi" then KakashiStats else NarutoStats
 local values=rules.stats(profile, extra.strength+(if typeof(bonus)=="number" and bonus==bonus and math.abs(bonus)<math.huge then bonus else 0))
 values.Agility+=extra.agility;values.RawAgility+=extra.agility;values.Defense+=extra.agility*.2
 values.AttackDamageBonus+=if heroId=="Itachi" or heroId=="Neji" or heroId=="Madara" or heroId=="Obito" or heroId=="Sasuke" or heroId=="Kakashi" then values.Agility elseif heroId=="Nagato" then values.Intelligence else values.Strength
 if model and modifiers[model] then
  local m=Layers.sum(modifiers[model]); values.MaxHealth+=m.health; values.Defense+=m.armor
  values.WalkSpeed+=m.speed; values.AttackDamageBonus+=m.attack
  if heroId=="OrangeNinja" and modifiers[model].NarutoKurama then values.ManaRegen-=.01 end -- Ewar umpr=0.
  if heroId=="OrangeNinja" and modifiers[model].NarutoKcm then values.MaxMana-=600 end -- N01H/N00E umpm=700, Hpal=1300.
 end
 if model and heroId=="Guy" then
  local nunchaku=(model:GetAttribute("GuyNunchakuBonus") or 0) :: number
  values.AttackDamageBonus+=(10*values.AttackDamageMultiplier+values.AttackDamageBonus)*nunchaku
 end
 values.WalkSpeed*=extra.speedMultiplier
 if heroId=="OrangeNinja" then values.WalkSpeed=math.min(600/16,values.WalkSpeed) end
 if model then
  if ((model:GetAttribute("SasukeKatanaUntil") or 0) :: number)>workspace:GetServerTimeNow() then
   values.AttackDamageBonus+=(10*values.AttackDamageMultiplier+values.AttackDamageBonus)*.6
  end
 end
 return values
end
function Stats.Get(player: Player): Logic.Stats
 return calculate(tostring(player:GetAttribute("HeroId")),player.Character,Progression.Get(player) or Rules.new())
end
-- A bot owns a real round profile, but no Player. Bind its refresh function to
-- this body only, so effects expiring on an old life cannot buff the next one.
local bots:{[Model]:{profile:Logic.Profile,refresh:()->()}}={}
function Stats.ApplyBot(model:Model,profile:Logic.Profile,refresh:(()->())?):Logic.Stats
 if refresh and not bots[model] then bots[model]={profile=profile,refresh=refresh} end
 local values=calculate(tostring(model:GetAttribute("HeroId")),model,profile)
 equipped[model]=values
 return values
end
function Stats.BotProfile(model:Model):Logic.Profile?
 local seat=bots[model]
 return if seat then seat.profile else nil
end
function Stats.RemoveBot(model:Model)
 bots[model]=nil
 equipped[model]=nil
end
function Stats.GetForModel(model: Model): Logic.Stats?
 if model:GetAttribute("TrainingBotId") then return equipped[model] end
 local player = Players:GetPlayerFromCharacter(model)
 return if player and Progression.Get(player) then Stats.Get(player) else nil
end
-- Resolve the current life at commit time, including purchases between two casts.
local manaPool: ((Player, Model) -> Resource.Pool?)? = nil
function Stats.BindManaPool(provider: (Player, Model) -> Resource.Pool?)
 manaPool=provider
end
function Stats.RecalculateStats(player: Player, fullHealth: boolean?)
 local model = player.Character; local profile = Progression.Get(player)
 if not model or not profile then return end
 local humanoid = model:FindFirstChildOfClass("Humanoid"); if not humanoid then return end
 local values = Stats.Get(player)
 local before, previous = humanoid.Health, humanoid.MaxHealth
 equipped[model]=values
 model:SetAttribute("ItemSaving",values.Saving)
 model:SetAttribute("ItemHaste",values.Haste)
 model:SetAttribute("ItemTenacity",values.Tenacity)
 if previous~=values.MaxHealth then humanoid.MaxHealth=values.MaxHealth end
 if before>0 and (fullHealth or previous~=humanoid.MaxHealth) then
  humanoid.Health=if fullHealth then humanoid.MaxHealth else Resource.rescale(before,previous,humanoid.MaxHealth)
 end
 local pool=if manaPool then manaPool(player,model) else nil
 if pool and pool.maximum~=values.MaxMana then
  Resource.resizeMana(pool,values.MaxMana,workspace:GetServerTimeNow())
  model:SetAttribute("MaxMana",pool.maximum)
  model:SetAttribute("Mana",pool.mana)
 end
 Fighters.SetWalkSpeed(model, values.WalkSpeed)
 local folder = Progression.GetFolder(player)
 if folder then
  local fields: { [string]: number } = { Power=values.Power, Haste=values.Haste, Tempo=values.Tempo, Critical=values.Critical, Drain=values.Drain, Pierce=values.Pierce, Breach=values.Breach, Tenacity=values.Tenacity, GearArmor=values.GearArmor,
   MaxHealth = values.MaxHealth, WalkSpeed = values.WalkSpeed,
   AttackDamageMultiplier = values.AttackDamageMultiplier, AttackDamageBonus = values.AttackDamageBonus, Defense = values.Defense, MagicResistance = values.MagicResistance, Level = values.Level, Strength = values.Strength, RawStrength = values.RawStrength, Agility = values.Agility, RawAgility = values.RawAgility, Intelligence = values.Intelligence, MaxMana = values.MaxMana, ManaRegen = values.ManaRegen }
  for key, value in fields do folder:SetAttribute(key, value) end
  folder:SetAttribute("CurrentHealth", humanoid.Health)
  local regenConfig=if player:GetAttribute("HeroId")~="OrangeNinja" then SasukeConfig else NarutoConfig
  folder:SetAttribute("HealthRegen",regenConfig.BaseHealthRegen+regenConfig.HealthRegenPerStrength*values.Strength+values.Recovery)
 end
end
function Stats.RecalculateModel(model:Model)
 local seat=bots[model]
 if seat then seat.refresh();return end
 local player=Players:GetPlayerFromCharacter(model)
 if player then Stats.RecalculateStats(player) end
end
function Stats.SetLayer(model: Model,key: string,modifier: Layers.Modifier?)
 local layers=modifiers[model]
 if not layers then if not modifier then return end; layers={}; modifiers[model]=layers end
 Layers.set(layers,key,modifier)
 Stats.RecalculateModel(model)
end
function Stats.SetAttributeLayer(model:Model,key:string,modifier:AttributeLayer?)
 local layers=attributeLayers[model]
 if not layers then layers={};attributeLayers[model]=layers end
 layers[key]=modifier
 if bots[model] or Players:GetPlayerFromCharacter(model) then Stats.RecalculateModel(model)
 else
  model:SetAttribute("ChakraCloakMoveMultiplier",attributes(model).speedMultiplier)
  Fighters.RefreshWalkSpeed(model)
 end
end
local function bind(player: Player, model: Model)
 task.spawn(function()
  local humanoid = model:WaitForChild("Humanoid", 10)
  if not humanoid or not humanoid:IsA("Humanoid") or player.Character ~= model or player.Parent ~= Players or applied[player] == model then return end
  applied[player] = model
  if healthConnections[player] then healthConnections[player]:Disconnect() end
  if bonusConnections[player] then bonusConnections[player]:Disconnect() end
  if regenConnections[player] then regenConnections[player]:Disconnect() end
  local function nativeHealth(child:Instance)
   if child.Name=="Health" and child:IsA("Script") then child.Enabled=false end
  end
  regenConnections[player]=model.ChildAdded:Connect(nativeHealth)
  for _,child in model:GetChildren() do nativeHealth(child) end
  bonusConnections[player]=model:GetAttributeChangedSignal("StrengthBonus"):Connect(function()
   if player.Character==model then Stats.RecalculateStats(player) end
  end)
  -- Use the existing HUD observer. Spawns and HP rescaling are not healing.
  local previous, maximum = humanoid.Health, humanoid.MaxHealth
  healthConnections[player] = humanoid.HealthChanged:Connect(function(health)
   if player.Character ~= model then return end
   if health > previous and previous > 0 and maximum == humanoid.MaxHealth then
    CombatMetrics.heal(player.UserId, health-previous)
   end
   previous, maximum = health, humanoid.MaxHealth
   local folder = Progression.GetFolder(player); if folder then folder:SetAttribute("CurrentHealth", health) end
  end)
  -- Stats may be applied while the lobby still locks the character's movement.
  model:GetAttributeChangedSignal("CombatDisabled"):Connect(function()
   if player.Character == model then Fighters.RefreshWalkSpeed(model) end
  end)
  Stats.RecalculateStats(player, true)
  previous, maximum = humanoid.Health, humanoid.MaxHealth
 end)
end
function Stats.Start()
 if started then return end; started = true
 game:GetService("RunService").Heartbeat:Connect(function(delta:number)
  for player,model in applied do
   if player.Character~=model then continue end
   local humanoid=model:FindFirstChildOfClass("Humanoid")
   if humanoid and humanoid.Health>0 and humanoid.Health<humanoid.MaxHealth then
    local regenConfig=if player:GetAttribute("HeroId")~="OrangeNinja" then SasukeConfig else NarutoConfig
    local values=equipped[model] or Stats.Get(player)
    local regen=require(Shared.Game.HeroRecovery).health(model,values,regenConfig,workspace:GetServerTimeNow())
    humanoid.Health=math.min(humanoid.MaxHealth,humanoid.Health+regen*delta)
   end
  end
 end)
 Progression.Changed.Event:Connect(function(player: Player, reason: string, _levels: number, roundId: number?)
  local match = Teams.GetState(); if match and roundId ~= match.roundId then return end
  Stats.RecalculateStats(player, reason == "Reset")
 end)
 local function add(player: Player)
  connections[player] = {
   player.CharacterAdded:Connect(function(model) bind(player, model) end),
   player.CharacterRemoving:Connect(function(model)
    if healthConnections[player] then healthConnections[player]:Disconnect(); healthConnections[player] = nil end
    if bonusConnections[player] then bonusConnections[player]:Disconnect(); bonusConnections[player]=nil end
    if regenConnections[player] then regenConnections[player]:Disconnect(); regenConnections[player]=nil end
    equipped[model]=nil; applied[player] = nil
   end),
  }
  if player.Character then bind(player, player.Character) end
 end
 Players.PlayerAdded:Connect(add)
 Players.PlayerRemoving:Connect(function(player)
  for _, c in connections[player] or {} do c:Disconnect() end
  if healthConnections[player] then healthConnections[player]:Disconnect() end
  if bonusConnections[player] then bonusConnections[player]:Disconnect(); bonusConnections[player]=nil end
  if regenConnections[player] then regenConnections[player]:Disconnect(); regenConnections[player]=nil end
  healthConnections[player] = nil; connections[player] = nil; applied[player] = nil
 end)
 for _, player in Players:GetPlayers() do add(player) end
end
return Stats
