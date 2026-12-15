--!strict
-- All times in seconds. Fractions apply once, before the target's normal mitigation.
local Balance = {
    WoodCooldown = 110, AvatarStrike = 70, AvatarMana = 15, DragonGrip = 2,
    SmallHitBlock = .75, LargeHitBlock = .30,
    StatueSummonGap = 15, StatueStrike = 210, SpiritPulse = .015, SplitHoundRegen = 50,
    ShinraStructureScale = .30, ShinraStructureCap = .60,
    ShellBlock = .30, SuppressionBonus = .25, AreaBonus = .15,
    DispelRadius = 24, DispelDuration = 4, DispelSpeed = .60,
    CrowdBlock = .15, CrowdWindow = 2,
}
-- One hit before armor or magic resistance. The threshold itself is a large hit.
function Balance.susanooBlock(amount: number, level: number, form: number): number
    if form <= 0 then return 0 end
    local small = amount < 60 + level
    if form == 1 then return if small then .40 else .25 end
    return if small then Balance.SmallHitBlock else Balance.LargeHitBlock
end

function Balance.woodCount(level: number): number
    if level < 16 then return 0 end
    if level < 18 then return 1 end
    if level < 20 then return 2 end
    if level < 23 then return 3 end
    return if level < 26 then 4 else 5
end

function Balance.summonGold(shadow: boolean, wood: boolean, large: boolean): number
    return if shadow then 1 elseif wood then 5 elseif large then 15 else 3
end

function Balance.shinraBudget(maxHealth: number, dealt: number): number
    return math.max(0, maxHealth * Balance.ShinraStructureCap - dealt)
end
return table.freeze(Balance)
