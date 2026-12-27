--!strict
local Catalog = require("../Config/ItemConfig")
local Resource = require("../Abilities/NarutoResources")
export type Configuration = {
 read Attributes: Resource.Hero & { read BaseHealth: number, read HealthPerStrength: number }, read NativeMana: Resource.Native, read DamagePerStrength: number, read ArmorPerAgility: number,
 read HealthPerStrength: number?,
 read StartingLevel: number, read MaxLevel: number, read XPBase: number, read XPPerLevel: number, read MaxGrant: number, read MaxGold: number,
 read BaseStats: { WalkSpeed: number, AttackDamageMultiplier: number, Defense: number },
 read DefenseScale: number,
}
export type Item = Catalog.Item
export type Profile = { Level: number, CurrentXP: number, SkillPoints: number, Learned: { [string]: number }, TotalKills: number, TotalDeaths: number, TotalMinionKills: number, Assists: number, Charges: {[string]: {number}}, ReadyAt: {[string]: number}, NextThrow: number, Owned: { [string]: boolean }, RefundUntil: {[string]: number} }
export type Stats = { Saving:number, RestMana:number, RestHealth:number, Power:number, Tempo:number, Critical:number, Drain:number, Pierce:number, Breach:number, Haste:number,
 Tenacity:number, Recovery:number, Wound:number, Farm:number, GearArmor:number, GearAttack:number,  MaxHealth: number, WalkSpeed: number, AttackDamageMultiplier: number, AttackDamageBonus: number, Defense: number, Level: number, Strength: number, RawStrength: number, Agility: number, RawAgility: number, Intelligence: number, MaxMana: number, ManaRegen: number, BasicAttackReduction: number, MagicResistance: number }
local Module = {}
function Module.configure(Config: Configuration, items: { [string]: Item })
local Rules = {}
local Attributes = Resource.configure(Config.Attributes, Config.NativeMana)
function Rules.validAmount(amount: number): boolean
 if typeof(amount) ~= "number" then return false end
 return amount == amount and amount >= 0 and amount <= Config.MaxGrant and amount % 1 == 0
end
function Rules.new(): Profile
 return { Level = Config.StartingLevel, CurrentXP = 0, SkillPoints = 0, Learned = {}, TotalKills = 0, TotalDeaths = 0, TotalMinionKills = 0, Assists = 0, Charges = {}, ReadyAt = {}, NextThrow = 0, Owned = {}, RefundUntil = {} }
end
function Rules.required(level: number): number
 return if level >= Config.MaxLevel then 0 else Config.XPBase + (level - 1) * Config.XPPerLevel
end
function Rules.addXP(profile: Profile, amount: number): (number, number)
 if not Rules.validAmount(amount) or profile.Level >= Config.MaxLevel then return 0, 0 end
 local levels = 0
 profile.CurrentXP += amount
 while profile.Level < Config.MaxLevel and profile.CurrentXP >= Rules.required(profile.Level) do
  profile.CurrentXP -= Rules.required(profile.Level); profile.Level += 1; levels += 1
 end
 if profile.Level >= Config.MaxLevel then profile.CurrentXP = 0 end
 return levels, amount
end
function Rules.stats(profile: Profile, strengthBonus: number?): Stats
 local levels = math.clamp(profile.Level, 1, Config.MaxLevel) - 1
 local base = Config.BaseStats
 local attributes = Attributes.values(levels + 1, strengthBonus or 0)
 local result = { Saving=0,RestMana=0,RestHealth=0,Power=0,Tempo=0,Critical=0,Drain=0,Pierce=0,Breach=0,Haste=0,Tenacity=0,
  Recovery=0,Wound=0,Farm=0,GearArmor=0,GearAttack=0,MaxHealth = Config.Attributes.BaseHealth + (Config.HealthPerStrength or Config.Attributes.HealthPerStrength) * attributes.strength, WalkSpeed = base.WalkSpeed,
  AttackDamageMultiplier = base.AttackDamageMultiplier, AttackDamageBonus = 0, Defense = base.Defense + attributes.agility * Config.ArmorPerAgility, Level = profile.Level, Strength = attributes.strength, RawStrength = attributes.rawStrength, Agility = attributes.agility, RawAgility = attributes.rawAgility, Intelligence = attributes.intelligence, MaxMana = attributes.maxMana, ManaRegen = attributes.regen, BasicAttackReduction = 0, MagicResistance = 25 }
 for id, owned in profile.Owned do
  local item = items[id]
  if owned and item and item.Permanent then
   result.Saving=math.max(result.Saving,item.Saving or 0)
   result.RestMana=math.max(result.RestMana,item.RestMana or 0)
   result.RestHealth=math.max(result.RestHealth,item.RestHealth or 0)
   result.Power+=item.Power or 0
   result.Tempo+=item.Tempo or 0
   result.Critical+=item.Critical or 0
   result.Drain+=item.Drain or 0
   result.Pierce+=item.Pierce or 0
   result.Breach+=item.Breach or 0
   result.Haste+=item.Haste or 0
   result.Tenacity+=item.Tenacity or 0
   result.Recovery+=item.Recovery or 0
   result.Wound=math.max(result.Wound,item.Wound or 0)
   result.Farm=math.max(result.Farm,item.Farm or 0)
   result.Strength += item.StrengthBonus or 0
   result.Agility += item.AgilityBonus or 0
   result.Intelligence += item.IntelligenceBonus or 0
   result.BasicAttackReduction = math.max(result.BasicAttackReduction, item.BasicAttackReduction or 0)
   result.MaxMana += item.ManaBonus or 0
   result.ManaRegen += item.RegenBonus or 0
   result.AttackDamageBonus += item.AttackBonus or 0
   result.MaxHealth += item.HealthBonus or 0; result.WalkSpeed += item.SpeedBonus or 0
   result.AttackDamageMultiplier += item.DamageBonus or 0; result.Defense += item.DefenseBonus or 0
   if item.MagicResistance then result.MagicResistance += (100-result.MagicResistance)*item.MagicResistance/100 end
  end
 end
 local strength = result.Strength - attributes.strength
 local agility = result.Agility - attributes.agility
 local intelligence = result.Intelligence - attributes.intelligence
 result.RawStrength += strength
 result.RawAgility += agility
 result.MaxHealth += strength * (Config.HealthPerStrength or Config.Attributes.HealthPerStrength)
 result.AttackDamageMultiplier += math.max(0, result.Strength - Config.Attributes.Strength) * Config.DamagePerStrength
 result.Defense += agility * Config.ArmorPerAgility
 result.MaxMana += intelligence * Config.NativeMana.ManaPerIntelligence
 result.ManaRegen += intelligence * Config.NativeMana.RegenPerIntelligence
 result.Power=math.min(100,result.Power)
 result.Tempo=math.min(95,result.Tempo)
 result.Critical=math.min(75,result.Critical)
 result.Drain=math.min(30,result.Drain)
 result.Pierce=math.min(55,result.Pierce)
 result.Breach=math.min(55,result.Breach)
 result.Haste=math.min(30,result.Haste)
 result.Tenacity=math.min(40,result.Tenacity)
 result.WalkSpeed=math.min(base.WalkSpeed+7,result.WalkSpeed)
 result.GearArmor=math.max(0,result.Defense-base.Defense-attributes.agility*Config.ArmorPerAgility)
 result.GearAttack=result.AttackDamageBonus
 return result
end
function Rules.mitigate(amount: number, defense: number): number
 return amount * Config.DefenseScale / (Config.DefenseScale + math.max(0, defense))
end
function Rules.balanceAfter(balance: number, amount: number, spend: boolean): number?
 if not Rules.validAmount(amount) then return nil end
 if spend then return if balance >= amount then balance - amount else nil end
 return math.min(Config.MaxGold, balance + amount)
end
-- Credit components already in the bag. A completed recipe only needs one final slot.
-- A single leaf can occur in multiple branches of one legendary recipe.
function Rules.purchaseCost(owned: {[string]: boolean}, id: string): number
 local used: {[string]:boolean} = {}
 local function credit(key:string):number
  if owned[key] and not used[key] then
   used[key]=true
   return items[key].Cost
  end
  local sum=0
  for _,part in items[key].Recipe or {} do sum+=credit(part) end
  return sum
 end
 local cost=items[id].Cost
 for _,part in items[id].Recipe or {} do cost-=credit(part) end
 return cost
end
function Rules.hasRoom(owned: {[string]: boolean}, id: string): boolean
 local item = items[id]
 if item.Stack and owned[id] then return true end
 if not item.Permanent and not item.Stack then return true end
 if item.Recipe and Rules.purchaseCost(owned, id) < item.Cost then return true end
 local count = 0
 for key, present in owned do
  if present and items[key] and (items[key].Permanent or items[key].Stack) then count += 1 end
 end
 return count < Catalog.Slots
end
local function consumeComponents(owned: {[string]: boolean}, id: string, receipts: {[string]: number}?, deadline: number): number
 for _, component in items[id].Recipe or {} do
  if owned[component] then
   owned[component] = nil
   if receipts then
    deadline = math.min(deadline, receipts[component] or 0)
    receipts[component] = nil
   end
  else
   deadline = consumeComponents(owned, component, receipts, deadline)
  end
 end
 return deadline
end
function Rules.equip(owned: {[string]: boolean}, id: string)
 consumeComponents(owned, id, nil, 0)
 owned[id] = true
end
-- An upgrade inherits the oldest component deadline so it cannot cash out used gear at full value.
function Rules.recordPurchase(profile: Profile, id: string, now: number)
 local deadline = now + Catalog.FullRefundSeconds
 deadline = consumeComponents(profile.Owned, id, profile.RefundUntil, deadline)
 profile.Owned[id] = true
 profile.RefundUntil[id] = deadline
end
-- Keep one receipt per charge. Sell the newest and throw the oldest.
function Rules.addCharge(profile: Profile, id: string, now: number)
 local stack = profile.Charges[id] or {}
 assert(items[id].Stack and #stack < Catalog.StackLimit and Rules.hasRoom(profile.Owned,id))
 table.insert(stack,now + Catalog.FullRefundSeconds)
 profile.Charges[id] = stack
 profile.Owned[id] = true
end
function Rules.removeCharge(profile: Profile, id: string, index: number)
 local stack=assert(profile.Charges[id])
 table.remove(stack,index)
 if #stack==0 then profile.Charges[id]=nil;profile.Owned[id]=nil end
end
function Rules.consumeSupply(profile:Profile,id:string,now:number):boolean
 local item=items[id]
 local stack=profile.Charges[id]
 if not item or not item.Supply or not stack or #stack==0 or now<(profile.ReadyAt[id] or 0) then return false end
 Rules.removeCharge(profile,id,1)
 profile.ReadyAt[id]=now+assert(item.ActiveCooldown)
 return true
end
function Rules.consumeThrow(profile: Profile, id: string, now: number): boolean
 local spec = items[id] and items[id].Throw
 local stack = profile.Charges[id]
 if not spec or not stack or #stack==0 or now < profile.NextThrow or now < (profile.ReadyAt[id] or 0) then return false end
 Rules.removeCharge(profile,id,1)
 profile.NextThrow = now + Catalog.ThrowInterval
 profile.ReadyAt[id] = now + spec.Cooldown
 return true
end
function Rules.saleValue(id: string, deadline: number?, now: number): number
 local cost = items[id].Cost
 return if deadline and now < deadline then cost else math.floor(cost / 2)
end
function Rules.purchaseReason(profile: Profile, gold: number, id: string, health: number, maximum: number): string?
 local item = items[id]
 if not item then return "UnknownItem" end
 if item.Stack and profile.Charges[id] and #profile.Charges[id] >= Catalog.StackLimit then return "StackFull" end
 if item.Permanent and profile.Owned[id] then return "Purchased" end
 if item.Heal and health >= maximum then return "FullHealth" end
 if not Rules.hasRoom(profile.Owned, id) then return "InventoryFull" end
 if gold < Rules.purchaseCost(profile.Owned, id) then return "NotEnoughGold" end
 return nil
end
return Rules
end
return Module
