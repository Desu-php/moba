--!strict
local Metrics=require(script.Parent.SimulationMetrics)
local CombatMetrics = require(script.Parent.CombatMetrics)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.ProgressionConfig)
local Items = require(Shared.Config.ItemConfig)
local Rules = require(Shared.Game.ProgressionRules).configure(Config, Items.Items)
local ShopZone = require(Shared.Game.ShopZone)
local Gear = require(Shared.Game.EquipmentRules)
local Progression = require(script.Parent.HeroProgressionService)
local Economy = require(script.Parent.EconomyService)
local Stats = require(script.Parent.CharacterStatsService)
local Limiter = require(script.Parent.RequestLimiter)
local Teams = require(script.Parent.TeamService)
local RoundProtocol = require(Shared.Game.RoundProtocol)
type Session = { bucket: Limiter.Bucket, lastId: number, busy: boolean }
local Shop = {}
local sessions: { [Player]: Session } = {}
local started = false
function Shop.Availability(player: Player, requiresBase: boolean?): (Humanoid?, string?)
 if Teams.MatchMode()=="Arena" or not Economy.IsEligible(player) then return nil, "Unavailable" end
 local model = player.Character
 local match = Teams.GetState()
 if not model or not model:IsDescendantOf(workspace) or not match or model:GetAttribute("RoundId") ~= match.roundId
  or model:GetAttribute("ObitoPhase") or model:GetAttribute("CombatDisabled") == true then return nil, "Unavailable" end
 local humanoid = model:FindFirstChildOfClass("Humanoid")
 local root = model:FindFirstChild("HumanoidRootPart")
 if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then return nil, "Dead" end
 if requiresBase and not ShopZone.contains(player:GetAttribute("TeamId"), root.Position) then return nil, "BaseOnly" end
 return humanoid, nil
end
local function trade(player: Player, ...: any): (boolean, string)
 if player.Parent ~= Players then return false, "Unavailable" end
 local now = workspace:GetServerTimeNow()
 local session = sessions[player]
 if not session then session = { bucket = Limiter.new(Config.ShopBurst, Config.ShopRequestsPerSecond, now), lastId = 0, busy = false }; sessions[player] = session end
 if not Limiter.Consume(session.bucket, now) then return false, "RateLimited" end
 local requestId, itemId, action, quote = ...
 local selling = action == "Sell" and select("#", ...) == 4 and typeof(quote) == "number"
 if (select("#", ...) ~= 2 and not selling) or typeof(requestId) ~= "number" or requestId ~= requestId or requestId < 1
  or requestId > Config.MaxRequestId or requestId % 1 ~= 0 or typeof(itemId) ~= "string" or #itemId > 48 then return false, "Malformed" end
 if requestId <= session.lastId then return false, "Replay" end
 session.lastId = requestId
 local item = Items.Items[itemId]
 if not item then return false, "UnknownItem" end
 if session.busy then return false, "Busy" end
 session.busy = true
 -- Entire transaction is non-yielding, including all server validation and mutations.
 local function transaction(): (boolean, string)
  local humanoid, reason = Shop.Availability(player, not selling and not item.Permanent)
  if not humanoid then return false, reason or "Unavailable" end
  local profile = Progression.Get(player); if not profile then return false, "Unavailable" end
  if selling then
   local stack = profile.Charges[itemId]
   if not profile.Owned[itemId] and (not stack or #stack==0) then return false, "NotOwned" end
   local refund = Rules.saleValue(itemId, if stack then stack[#stack] else profile.RefundUntil[itemId], now)
   if refund ~= quote then return false, "PriceChanged" end
   if Economy.GetGold(player) + refund > Config.MaxGold then return false, "WalletFull" end
   if stack then Rules.removeCharge(profile,itemId,#stack); Progression.Publish(player) else Progression.Unequip(player, itemId) end
   assert(Economy.AddGold(player, refund, "Sale:" .. itemId) == refund)
   if not stack then Stats.RecalculateStats(player) end
   return true, "Sold"
  end
  reason = Rules.purchaseReason(profile, Economy.GetGold(player), itemId, humanoid.Health, humanoid.MaxHealth)
  if reason then return false, reason end
  if not Economy.SpendGold(player, Rules.purchaseCost(profile.Owned, itemId), "Purchase:" .. itemId) then return false, "NotEnoughGold" end
  if item.Permanent then
   assert(Progression.Equip(player, itemId), "Validated equipment transaction failed")
   Stats.RecalculateStats(player)
  elseif item.Stack then
   Rules.addCharge(profile,itemId,now)
   Progression.Publish(player)
  elseif item.Heal then
   humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + item.Heal * Gear.healing(humanoid.Parent,now))
  end
  return true, "Purchased"
 end
 local ok, success, reason = pcall(transaction)
 session.busy = false
 if not ok then warn("[Shop] " .. tostring(success)); return false, "Unavailable" end
 if success then
  if not selling then CombatMetrics.purchase(player.UserId,itemId,now) end
  if item.Permanent then
   local profile = Progression.Get(player)
   local hero = tostring(player:GetAttribute("HeroId"))
   if profile then CombatMetrics.inventory(player.UserId,hero,profile.Owned,Items.Builds[hero]) end
  end
 end
 return success, reason
end
function Shop.TryPurchase(player: Player, ...: any): (boolean, string)
 if select("#", ...) ~= 2 then return false, "Malformed" end
 return trade(player, ...)
end
function Shop.ResetSessions() table.clear(sessions) end
function Shop.HandleRequest(player: Player, ...: any): (boolean, string)
 local args = table.pack(...)
 local match = Teams.GetState()
 if not match or not RoundProtocol.accepts(match.roundId, args[args.n]) then return false, "StaleRound" end
 return trade(player, table.unpack(args, 1, args.n - 1))
end
function Shop.Start()
 if started then return end; started = true
 require(script.Parent.ThrownToolService).Start()
 local remote = Instance.new("RemoteEvent")
 remote.Name = "ItemShop"
 remote.OnServerEvent:Connect(function(player: Player, ...: any)
  local requestId = ...
  local success, reason = Shop.HandleRequest(player, ...)
  -- Invalid floods receive no amplification; well-formed requests get a bounded response.
  if typeof(requestId) == "number" and requestId == requestId and requestId >= 1 and requestId <= Config.MaxRequestId
   and reason ~= "RateLimited" and reason ~= "StaleRound" then
   local match = Teams.GetState()
   Metrics.calls+=1; remote:FireClient(player, "Result", requestId, success, reason, if match then match.roundId else nil)
  end
 end)
 remote.Parent = ReplicatedStorage
 Players.PlayerRemoving:Connect(function(player) sessions[player] = nil end)
end
return Shop
