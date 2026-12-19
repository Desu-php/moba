--!strict
local key = require("../src/client/Controllers/AbilityIconKey")
local art: {[string]: any} = {
	Sasuke = require("../src/client/Controllers/SasukeIconData"),
	Madara = require("../src/client/Controllers/MadaraIconData"),
	Obito = require("../src/client/Controllers/ObitoIconData"),
	Kakashi = require("../src/client/Controllers/KakashiIconData"),
	Nagato = require("../src/client/Controllers/NagatoIconData"),
	Guy = require("../src/client/Controllers/GuyIconData"),
	Neji = require("../src/client/Controllers/NejiIconData"),
	Zabuza = require("../src/client/Controllers/ZabuzaIconData"),
	Itachi = require("../src/client/Controllers/ItachiIconData"),
	OrangeNinja = require("../src/client/Controllers/NarutoIconData"),
}
local pages = require("../src/client/Controllers/SpellIconIndex")
local variants: {[string]: any} = {
	SpellIconData1 = require("../src/client/Controllers/SpellIconData1"),
	SpellIconData2 = require("../src/client/Controllers/SpellIconData2"),
	SpellIconData3 = require("../src/client/Controllers/SpellIconData3"),
	SpellIconData4 = require("../src/client/Controllers/SpellIconData4"),
}
for id, page in pages do
	local sheet = assert(variants[page])
	local index = sheet[id]
	assert(type(index)=="number" and index>=0 and index<sheet.columns*sheet.rows, id)
	local known = false
	for _, src in art do
		if src[id] then known = true end
	end
	assert(known, "unused variant "..id)
end
local function distinct(hero: string, ids: {string})
	local used: {[string]: string} = {}
	for _, id in ids do
		local page = pages[id] or hero
		local tile = (variants[page] or art[hero])[id]
		local key = page.."/"..tostring(assert(tile, id))
		assert(not used[key], hero..": repeated icon for "..id.." and "..tostring(used[key]))
		used[key] = id
	end
end
local definitions: {[string]: any} = {
	Sasuke = require("../src/shared/Abilities/SasukeDefinitions"),
	Madara = require("../src/shared/Abilities/MadaraDefinitions"),
	Obito = require("../src/shared/Abilities/ObitoDefinitions"),
	Kakashi = require("../src/shared/Abilities/KakashiDefinitions"),
	Nagato = require("../src/shared/Abilities/NagatoDefinitions"),
	Guy = require("../src/shared/Abilities/GuyDefinitions"),
	Neji = require("../src/shared/Abilities/NejiDefinitions"),
	Zabuza = require("../src/shared/Abilities/ZabuzaDefinitions"),
	Itachi = require("../src/shared/Abilities/ItachiDefinitions"),
}
local function check(hero: string, id: string)
	local sheet = art[hero]
	local index = sheet[id]
	assert(type(index) == "number" and index >= 0 and index < sheet.columns * sheet.rows, hero .. "/" .. id)
end

local function expect(hero: string, id: string, book: boolean, rank: number, wanted: string, gate: number?)
	local resolved = key(hero, id, book, rank, gate)
	assert(resolved == wanted, hero .. "/" .. id .. " resolved to " .. resolved)
	check(hero, resolved)
end

for hero, kit in definitions do
	for id in kit.Spells do check(hero, id) end
	for _, group in kit.Groups or {} do
		distinct(hero, group.ids)
		for _, id in group.ids do check(hero, id) end
		check(hero, key(hero, group.ids[1], true, 1))
	end
end
for _, slot in require("../src/shared/Abilities/SimpleAbilityKit").Naruto do check("OrangeNinja",slot.id) end
for _, slot in require("../src/shared/Abilities/SasukeCompleteKit").Slots do check("Sasuke",slot.id) end
for _, id in {"KyuinCancel", "ReceiverThrow"} do check("Madara",id) end
expect("Sasuke","Chidori",true,1,"SasukeLightningBook")
expect("Sasuke","Chidori",false,1,"Chidori")
expect("Sasuke","SasukeGenjutsu",true,4,"SasukeEternalEyesBook")
expect("Sasuke","KirinPrepare",false,5,"SasukeKirinPrepareComplete")
expect("Itachi","ItachiBind",true,1,"ItachiGen")
expect("Itachi","ItachiEye",false,3,"ItachiMS")
expect("Itachi","ItachiFlame",true,3,"ItachiMSBook")
expect("Madara","ForestAdvance",true,1,"MadaraWoodBook")
expect("Madara","MadaraEye",false,3,"MadaraMangekyo")
expect("Madara","MadaraEye",false,5,"MadaraRinnegan")
expect("Obito","ObitoVortex",true,1,"ObitoKamuiBook")
expect("Kakashi","KakashiRaikiri",true,1,"KakashiTechniques")
expect("Nagato","BanshoTenin",true,1,"DevaPath")
for gate=1,8 do
	expect("Guy","GuyGate",false,8,if gate==1 then "GuyGate" else "GuyGate"..gate,gate)
end
assert(art.Guy.GuySix==art.Guy.GuyGate6 and art.Guy.GuySix~=art.Guy.GuyGate)
distinct("Sasuke",{"Chidori","ChidoriSenbon","ChidoriNagashi","ChidoriKatana","ChidoriEiso","OnyxChidori","AmaterasuChidori"})
distinct("Sasuke",{"SasukeFireball","PhoenixFlowers","KirinPrepare","Kirin"})
local eyes = require("../src/shared/Abilities/SasukeEyesMenu")
local eyeIds = {}
for _, button in eyes.Keys do table.insert(eyeIds, assert(eyes.id(button))) end
distinct("Sasuke",eyeIds)
distinct("OrangeNinja",{"Rasengan","Odama","Rasenshuriken","RasenshurikenEnlarge","MiniRasenshuriken","PlanetaryRasengan","RasenRangan","RasenKyugan","RasenRampage","RasenRenShuriken","CloneShuriken"})
distinct("OrangeNinja",{"KCM","KcmCancel","KcmDash","KuramaConvert","KuramaForm","KuramaHead","KuramaBomb","KuramaThreeHead","ChakraCloak","ChakraCloakCancel"})
distinct("OrangeNinja",{"SageMode","MeditationCast","MeditationRecall"})
distinct("Neji",{"NejiPalm","NejiTwin","Neji64","Neji128"})
assert(art.Zabuza.ZabuzaVanish~=art.Zabuza.ZabuzaMist)
assert(art.Obito.ObitoTravel~=art.Obito.ObitoDimension)
print("PASS AbilityIcons: spells, book covers, alternate actions and ranks")
