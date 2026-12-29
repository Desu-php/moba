--!nonstrict
-- Registry checks use the same four gates as AbilityService.TryCast, before
-- individual cast prerequisites such as an active charge, a target or an eye.
local Heroes = require("../src/shared/Config/HeroConfig").Heroes
local Config = require("../src/shared/Config/AbilityConfig").Abilities
local Kit = require("../src/shared/Abilities/SimpleAbilityKit")
local Learning = require("../src/shared/Abilities/HeroAbilityProgression")
local Arena = require("../src/shared/Game/ArenaRules")
local Gear = require("../src/shared/Game/EquipmentRules")
local Reach = require("../src/shared/Combat/AbilityReach")
local Scale = require("../src/shared/Abilities/WorldUnits")
local Avatar = require("../src/shared/Config/KuramaAvatarConfig")
local kurama={GetAttribute=function(_,key) return if key=="CombatBodyRadius" then Avatar.BodyRadius else nil end}
local definitions = {
	OrangeNinja = require("../src/shared/Abilities/NarutoExtraCatalog"),
	Sasuke = require("../src/shared/Abilities/SasukeDefinitions").Spells,
	Nagato = require("../src/shared/Abilities/NagatoDefinitions").Spells,
	Itachi = require("../src/shared/Abilities/ItachiDefinitions").Spells,
	Guy = require("../src/shared/Abilities/GuyDefinitions").Spells,
	Neji = require("../src/shared/Abilities/NejiDefinitions").Spells,
	Zabuza = require("../src/shared/Abilities/ZabuzaDefinitions").Spells,
	Madara = require("../src/shared/Abilities/MadaraDefinitions").Spells,
	Obito = require("../src/shared/Abilities/ObitoDefinitions").Spells,
	Kakashi = require("../src/shared/Abilities/KakashiDefinitions").Spells,
}
local sizes = {OrangeNinja=32,Sasuke=21,Nagato=25,Itachi=21,Guy=12,Neji=8,Zabuza=7,Madara=28,Obito=17,Kakashi=17}
local function canRoute(hero,id)
	return Kit.allowed(hero,id,0) or Kit.allowed(hero,id,3)
end
local function dummy(arena)
	return {GetAttribute=function(_,key) return if key=="Arena" then arena else nil end}
end
local valley,arena = dummy(false),dummy(true)
local total,heroes,unitRanges,costs = 0,0,0,0
for hero,data in Heroes do
	heroes+=1
	local size,first=0,0
	local seen={}
	local ranks={}
	for _,id in data.Abilities do
		local level=Learning.levelFor(hero,id)
		local allowed=canRoute(hero,id)
		-- These eye changes are automatic or folded into Sharingan's toggle.
		if hero=="Sasuke" and (id=="Mangekyo" or id=="SasukeModeOff") then
			assert(not allowed)
			continue
		end
		local label=hero.."/"..id
		if not level and not allowed then continue end
		assert(level and allowed and Config[id] and not seen[id],label)
		seen[id]=true
		assert(level>=1 and level<=30 and level%1==0,label)
		for n=0,30 do
			assert(Learning.unlocked(hero,id,n)==(n>=level),label)
		end
		Learning.apply(ranks,hero,level)
		local definition=definitions[hero][id]
		assert(definition or hero=="OrangeNinja" and Config[id],label)
		if definition then
			costs+=1
			local minimum=definition.minRank or definition.rank or 1
			assert((ranks[definition.line] or 0)>=minimum,label)
			assert(definition.mana>=0 and definition.mana<math.huge,label)
			assert(Gear.price(valley,id,definition.mana)==definition.mana,label)
			local cost=Gear.price(arena,id,definition.mana)
			assert(cost>=0 and cost<=definition.mana,label)
			if definition.target~="Self" and definition.target~="Point" then
				assert(definition.range>0 and definition.range<math.huge,label)
				local limit=Scale.toStuds(definition.range)
				local edge=limit+Avatar.BodyRadius
				assert(Reach.distance(kurama,{X=edge,Y=0,Z=0})==limit,label)
				assert(Reach.distance(kurama,{X=edge+.01,Y=0,Z=0})>limit,label)
				assert(Reach.distance(kurama,{X=edge,Y=1,Z=0})>limit,label)
				unitRanges+=1
			end
		end
		local cd=Config[id].Cooldown
		assert(cd>=0 and cd<math.huge and Arena.cooldown(valley,cd)==cd and Arena.cooldown(arena,cd)==cd/2,label)
		size+=1
		if level==1 then first+=1 end
	end
	for id in Config do
		if Learning.levelFor(hero,id) and canRoute(hero,id) then
			assert(seen[id],hero.." absent from HeroConfig: "..id)
		end
	end
	assert(size==sizes[hero] and first>=1,hero)
	total+=size
	Learning.apply(ranks,hero,30)
	local afterJump=table.clone(ranks)
	Learning.apply(ranks,hero,1)
	for key,rank in ranks do assert(rank<=1 and rank<=afterJump[key],hero.."/"..key) end
	for level=2,30 do Learning.apply(ranks,hero,level) end
	for key,rank in afterJump do assert(ranks[key]==rank,hero.."/"..key) end
	print(hero,"commands",size,"level 1",first)
end
assert(heroes==10 and total==188 and unitRanges==35 and costs==165)
print("PASS hero registry, progression, ranges and base costs",heroes,total,unitRanges,costs)
