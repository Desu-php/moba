--!strict
local A = require("./ArenaRules")
local Loot = require("./ArenaLoot")
local builds = require("../Config/ItemConfig").Builds
local Rules = {}

-- Rarity first, then the hero's recommended build. A strict improvement
-- prevents two overlapping drops from causing an endless series of swaps.
local function value(hero: string, id: string?): number
	if not id or not Loot.Tier[id] then return 0 end
	local build = builds[hero] and builds[hero][1]
	local preferred = build and (table.find(build.Items,id) or (build.Late and table.find(build.Late,id)))
	return 2*Loot.Tier[id] + (if preferred then 1 else 0)
end

function Rules.artifact(hero: string, held: string?, id: string, distance: number, enemy: number): number
	local gain = value(hero,id) - value(hero,held)
	if gain<=0 then return 0 end
	-- Don't turn away from a melee opponent for an ordinary distant drop.
	local detour = if Loot.Tier[id]==5 then 22 else 9
	if distance>math.min(detour+enemy*.65,60) then return 0 end
	return 35 + 8*gain - distance*.65
end

function Rules.scroll(kind: number, hp: number, readyIn: number, distance: number, enemy: number): number
	if kind==A.HealScroll then
		if hp>=.85 or distance>math.min((if hp<.4 then 40 else 12)+enemy*.6,62) then return 0 end
		return 44+80*(1-hp)-distance*.6
	end
	if kind==A.RefreshScroll and readyIn<1 then return 0 end
	if distance>math.min(12+enemy*.7,52) then return 0 end
	return 44 + math.min(15,readyIn) - distance*.65
end

function Rules.recovering(hp: number, returning: boolean): boolean
	return hp<=.25 or (returning and hp<.55)
end

-- Coordinates relative to the arena centre. If backing away would push us
-- against the rim, run laterally and favour the inside of the next circle.
function Rules.escape(x: number, z: number, threatX: number, threatZ: number, zone: number, side: number): (number,number)
	local dx,dz = x-threatX,z-threatZ
	local length = math.sqrt(dx*dx+dz*dz)
	if length<.01 then dx,dz,length=side,0,1 end
	local gx,gz=x+dx*22/length,z+dz*22/length
	local limit=zone-8
	if gx*gx+gz*gz<=limit*limit then return gx,gz end
	local angle=math.atan2(z,x)
	local cross=x*dz-z*dx
	if math.abs(cross)>.01 then side=math.sign(cross) end
	angle+=side*22/limit
	return math.cos(angle)*limit,math.sin(angle)*limit
end

return table.freeze(Rules)
