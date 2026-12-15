--!strict
local Balance = require(game:GetService("ReplicatedStorage").Shared.Config.BalanceConfig)
local Players = game:GetService("Players")
local Progress = require(script.Parent.HeroProgressionService)
local Items = require(game.ReplicatedStorage.Shared.Config.ItemConfig).Items
local Rules = require(game.ReplicatedStorage.Shared.Game.ProgressionRules)
local Effects = {}

local function owner(model: Model, id: string): (Rules.Profile?, Player?)
 local player = Players:GetPlayerFromCharacter(model)
 local profile = if player then Progress.Get(player) else nil
 if not profile or not profile.Owned[id] then return nil, nil end
 return profile, player
end

-- ReadyAt belongs to the round profile and survives selling, buying again and respawn.
function Effects.startCooldown(model: Model, id: string, now: number): boolean
 local profile, player = owner(model, id)
 if not profile or not player or (profile.ReadyAt[id] or 0) > now then return false end
 local cooldown = assert(Items[id].ActiveCooldown or Items[id].PassiveCooldown)
 profile.ReadyAt[id] = now + cooldown
 profile.RefundUntil[id] = 0
 local folder = Progress.GetFolder(player)
 if folder then
  folder:SetAttribute("Ready_"..id, now + cooldown)
  folder:SetAttribute("RefundUntil_"..id, 0)
 end
 return true
end

function Effects.control(model: Model)
 local now = workspace:GetServerTimeNow()
 if Effects.startCooldown(model, "ReturnKnot", now) then
  model:SetAttribute("ReturnKnotUntil", now + 2)
 end
end

-- Keep at most two distinct recent attackers, keyed by the current victim body.
type Crowd = {last: Model, at: number, otherAt: number}
local crowds: {[Model]: Crowd} = setmetatable({}, {__mode="k"}) :: any
local function surrounded(target: Model, attacker: Model, now: number): boolean
 local recent=crowds[target]
 if not recent then
  crowds[target]={last=attacker,at=now,otherAt=-math.huge}
  return false
 end
 if recent.last~=attacker then
  recent.otherAt=recent.at
  recent.last=attacker
 end
 recent.at=now
 return now-recent.otherAt<Balance.CrowdWindow
end

function Effects.defend(attacker: Model, target: Model, amount: number, kind: string?, now: number): number
 if kind == "Attack" and ((target:GetAttribute("RiverShellUntil") or 0) :: number) > now
  and (attacker:GetAttribute("EntityKind") == "Summon" or attacker:GetAttribute("EntityKind") == "Clone")
  and owner(target, "RiverShell") then
  amount *= 1-Balance.ShellBlock
 end
 if kind~="Pure" and target:GetAttribute("EntityKind")=="Hero" then
  -- Only the strongest active ward applies.
  if ((target:GetAttribute("BarrierUntil") or 0) :: number)>now then amount*=.55
  elseif ((target:GetAttribute("ClayUntil") or 0) :: number)>now then amount*=.75
  elseif ((target:GetAttribute("BannerUntil") or 0) :: number)>now then amount*=.78 end
 end
 local source=attacker:GetAttribute("EntityKind")
 if kind=="Attack" and amount>0 and (source=="Hero" or source=="Summon") and target:GetAttribute("EntityKind")=="Hero"
  and owner(target,"SamuraiArmor") and surrounded(target,attacker,now) then
  amount*=1-Balance.CrowdBlock
 end
 if kind~="Pure" and target:GetAttribute("EntityKind")=="Summon" and target:GetAttribute("SummonOwner") then
  if kind=="Area" then amount*=1+Balance.AreaBonus end
  if source=="Hero" and owner(attacker,"SuppressionSeal") then amount*=1+Balance.SuppressionBonus end
 end
 if kind ~= "Pure" and attacker:GetAttribute("EntityKind") == "Hero"
  and ((target:GetAttribute("ReturnKnotUntil") or 0) :: number) > now and owner(target, "ReturnKnot") then
  amount *= .8
 end
 return amount
end

type Mark = {target: Model, life: any, victimLife: any, round: any, expires: number, receipt: number?}
local marks: {[Model]: Mark} = setmetatable({}, {__mode="k"}) :: any

function Effects.techniqueHit(source: Model, target: Model, now: number)
 if target:GetAttribute("EntityKind") ~= "Hero" then return end
 local profile = owner(source, "SparkTanto")
 if profile and (profile.ReadyAt.SparkTanto or 0) <= now then
  marks[source] = {target=target, life=source:GetAttribute("LifeId"), victimLife=target:GetAttribute("LifeId"),
   round=source:GetAttribute("RoundId"), expires=now+3, receipt=profile.RefundUntil.SparkTanto}
 end
end

function Effects.empowered(source: Model, target: Model, now: number): boolean
 local mark = marks[source]
 if not mark or mark.target ~= target or mark.expires <= now or mark.life ~= source:GetAttribute("LifeId")
  or mark.victimLife ~= target:GetAttribute("LifeId") or mark.round ~= source:GetAttribute("RoundId") then return false end
 local profile = owner(source, "SparkTanto")
 return profile ~= nil and profile.RefundUntil.SparkTanto == mark.receipt and (profile.ReadyAt.SparkTanto or 0) <= now
end

function Effects.consumeStrike(source: Model, now: number)
 marks[source] = nil
 Effects.startCooldown(source, "SparkTanto", now)
end
return Effects
