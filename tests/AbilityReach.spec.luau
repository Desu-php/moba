--!strict
local Reach = require("../src/shared/Combat/AbilityReach")
local Rules = require("../src/shared/Combat/BasicAttackRules")
local Avatar = require("../src/shared/Config/KuramaAvatarConfig")
local Units = require("../src/shared/Abilities/WorldUnits")
local Learning = require("../src/shared/Abilities/HeroAbilityProgression")
local Neji = require("../src/shared/Abilities/NejiDefinitions")
local Kakashi = require("../src/shared/Abilities/KakashiDefinitions")
local Guy = require("../src/shared/Abilities/GuyDefinitions")
local Obito = require("../src/shared/Abilities/ObitoDefinitions")
local Kcm = require("../src/shared/Abilities/NarutoKcmGameplay")

-- Only the Vector3 fields and model attribute used by the shared calculation.
local function delta(x: number, y: number, z: number): any
	return {X=x, Y=y, Z=z, Magnitude=math.sqrt(x*x + y*y + z*z)}
end
local function body(radius: any): any
	return {GetAttribute=function(_, key)
		assert(key == "CombatBodyRadius")
		return radius
	end}
end
local radius = Avatar.BodyRadius
local kurama, human = body(radius), body(nil)
assert(radius == 6.5 and Reach.radius(kurama) == radius)
assert(Reach.radius(human) == 0 and Reach.radius(nil) == 0)
for _, bad in {0, -1, 0/0, math.huge, -math.huge, "6.5", true} do
	local target = body(bad)
	assert(Reach.radius(target) == 0 and Reach.distance(target, delta(3,4,0)) == 5)
end

-- Subtract the horizontal footprint once. Height never benefits from it.
assert(Reach.distance(kurama, delta(3,0,4)) == 0)
assert(Reach.distance(kurama, delta(0,-8,0)) == 8)
assert(Reach.distance(kurama, delta(-6,2,8)) == math.sqrt(3.5^2 + 2^2))
assert(Reach.distance(body(2), delta(0,4,-5)) == 5)
assert(Reach.distance(human, delta(0,4,-5)) == math.sqrt(41))
assert(Reach.distance(nil, delta(0,4,-5)) == math.sqrt(41))

local function boundary(name: string, raw: number)
	local range = Units.toStuds(raw)
	local edge = delta(0,0,-(range + radius))
	assert(Reach.distance(kurama, edge) == range, name)
	assert(Reach.distance(kurama, delta(range + radius + .01,0,0)) > range, name)
	assert(Reach.distance(kurama, delta(range + radius,1,0)) > range, name)
	assert(Reach.distance(human, edge) > range and Reach.distance(nil, edge) > range, name)
	assert(Reach.distance(human, delta(range,0,0)) == range, name)
end
local ranges: {[string]: number} = {
	ObitoCapture=Obito.Spells.ObitoCapture.range, ObitoChains=Obito.castRange("ObitoChains",true),
	GuyAsa=Guy.range("GuyAsa",6), KakashiRescue=Kakashi.Spells.KakashiRescue.range,
	ZabuzaPrison=require("../src/shared/Abilities/ZabuzaDefinitions").Spells.ZabuzaPrison.range,
	SoulExtraction=require("../src/shared/Abilities/NagatoDefinitions").Spells.SoulExtraction.range,
	LimboBind=require("../src/shared/Abilities/MadaraDefinitions").Spells.LimboBind.range,
	ItachiTsuki=require("../src/shared/Abilities/ItachiDefinitions").Spells.ItachiTsuki.range,
	ChidoriEiso=require("../src/shared/Abilities/SasukeDefinitions").Spells.ChidoriEiso.range,
	MiniRasenshuriken=require("../src/shared/Abilities/NarutoExtraCatalog").MiniRasenshuriken.range,
}
for name, raw in ranges do boundary(name,raw) end
local ranks: {[string]: number} = {}
for _, level in {8,16} do
	Learning.apply(ranks,"Kakashi",level)
	assert(Learning.unlocked("Kakashi","KakashiNinken",level))
	boundary("KakashiNinken "..level,Kakashi.packRange(ranks.KakashiPack))
end
local chains = Units.toStuds(Obito.castRange("ObitoChains",false))
assert(Reach.distance(nil,delta(chains + .01,0,0)) > chains)

-- The palms use a horizontal cylinder, no M1 tolerance and a distinct rise cap.
local palms = Units.toStuds(Neji.Spells.Neji64.range)
local function grab(target: any, x: number, y: number): boolean
	return Rules.withinReach(x,y,0,palms,Reach.radius(target),0)
end
assert(palms == 6 and grab(human,6,0) and not grab(human,6.01,0))
assert(grab(kurama,12.5,Rules.MaxRise) and grab(kurama,-12.5,-Rules.MaxRise))
assert(not grab(kurama,12.51,0) and not grab(kurama,1,Rules.MaxRise + .01))

-- A unit dash may stop outside the torso. A nearby target never causes a backstep.
assert(Reach.standoff(kurama,20,3) == radius + 3 and Reach.standoff(kurama,7,3) == 7)
assert(Reach.standoff(human,20,3) == 3 and Reach.standoff(nil,20,3) == 3)
local edge = delta(Units.toStuds(Kcm.Dash.RangeWarcraft) + radius,0,0)
local state = Kcm.newDash()
local function dash(target: any, request: number)
	local distance = Reach.distance(target,edge) / Units.StudsPerWarcraftUnit
	return Kcm.dash(state,1,request,true,true,Kcm.Dash.Mana,distance,if target then "Unit" else "Point",20)
end
local ok, reason = dash(nil,1)
assert(not ok and reason == "Range" and state.cooldownAt == 0)
assert(not dash(human,2) and dash(kurama,3) and state.cooldownAt > 1)
print("PASS AbilityReach: targeted casts, point casts, 64 palms, height and KCM dash")
