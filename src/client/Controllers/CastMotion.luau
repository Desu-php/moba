--!strict
-- Ability id -> Blender clip from CastClips. Anything not listed (fire, Zabuza,
-- abilities not redone yet) keeps its previous pose.
local Bank = require(script.Parent.PoseClipBank)
local Motion = {}
Motion.Takes = {
	Neji={NejiSpin="NejiSpin",NejiPalm="NejiPalm",NejiEye="NejiEye",Neji64="Neji64",NejiBurst="NejiBurst",Neji128="Neji128",NejiTwin="NejiTwin",NejiGuard="NejiGuard"},
	Guy={GuyGate="GuyGate",GuyHeart="GuyHeart",GuyJump="GuyJump",GuyNingame="GuyNingame",GuySenpu="GuySenpu",GuyTiger="GuyTiger",GuyNight="GuyNight",GuySekizo="GuySekizo",GuyLeft="GuyLeft",GuyFinish="GuyFinish",GuyAsa="GuyAsa",GuyNunchaku="GuyNunchaku",LotusStep="LotusStep"},
	Itachi={ItachiCrow="ItachiCrow",ItachiUtakata="ItachiUtakata",ItachiWater="ItachiWater",ItachiPaper="ItachiPaper",ItachiMirror="ItachiMirror",ItachiSeal="ItachiSeal",ItachiYata="ItachiYata",ItachiTsuki="ItachiTsuki",ItachiBind="ItachiBind",ItachiDark="ItachiDark",ItachiLoop="ItachiLoop"},
	Madara={GunbaiGuard="GunbaiGuard",ForestAdvance="ForestAdvance",FlowerForest="FlowerForest",WoodClones="WoodClones",WoodDragon="WoodDragon",CellRecovery="CellRecovery",TengaiShinsei="TengaiShinsei",LimboPush="LimboPush",LimboBind="LimboBind",SwordWaves="SwordWaves",SwordCleave="SwordCleave"},
	Nagato={ShinraTensei="ShinraTensei",BanshoTenin="BanshoTenin",StrongShinra="StrongShinra",GreatShinra="GreatShinra",RainTiger="RainTiger",ShuraCannon="ShuraCannon",KyuinShield="KyuinShield",KyuinDrain="KyuinDrain",ReceiverThrow="ReceiverThrow",ReceiverStance="ReceiverStance",SoulExtraction="SoulExtraction",KingOfHell="KingOfHell",RinneRebirth="RinneRebirth"},
	Obito={CastHold="CastHold",CastWood="CastWood",CastSpear="CastSpear",CastThrow="CastThrow"},
	Common={Summon="Summon",Eye="Eye",Ribs="Ribs",SusanooRise="SusanooRise",Armor="Armor",Yasaka="Yasaka",Chibaku="Chibaku"},
	Sasuke={ChidoriNagashi="ChidoriNagashi",Kirin="Kirin",ChidoriSenbon="ChidoriSenbon",ChidoriEiso="ChidoriEiso",ChidoriKatana="ChidoriKatana",Amenotejikara="Amenotejikara",ChibakuMove="ChibakuMove",ChibakuDrop="ChibakuDrop"},
	Kakashi={KakashiEarthWall="KakashiEarthWall",KakashiWaterWall="KakashiWaterWall",KakashiClone="KakashiClone",KakashiWolf="KakashiWolf",KakashiRaiden="KakashiRaiden",KakashiKunai="KakashiKunai",KakashiDive="KakashiDive",KakashiEmerge="KakashiEmerge",KakashiNinken="KakashiNinken",KakashiPakkun="KakashiPakkun",KakashiSharingan="KakashiSharingan",KakashiMangekyo="KakashiMangekyo",KakashiGenjutsu="KakashiGenjutsu",KakashiKamui="KakashiKamui",KakashiShelter="KakashiKamui",KakashiRescue="KakashiKamui",RaikiriCharge="RaikiriCharge",RaikiriHold="RaikiriHold",RaikiriCarry="RaikiriCarry",RaikiriDrive="RaikiriDrive",ChidoriImpact="RaikiriStrike"},
	OrangeNinja={RasenganPrepare="RasenganPrepare",RasenganHelper="RasenganHelper",RasenganStrike="RasenganStrike",OdamaPrepare="OdamaPrepare",OdamaStrike="OdamaStrike",RasenshurikenPrepare="RasenshurikenPrepare",RasenshurikenStrike="RasenshurikenStrike",RasenshurikenThrow="RasenshurikenThrow",RasenRenPrepare="RasenRenPrepare",KcmRasenganPull="KcmRasenganPull",KcmRasenganWave="KcmRasenganWave",SagePrepare="SagePrepare",Meditation="Meditation",ShadowClones="ShadowClones",RasenganCarry="RasenganCarry",SageCarry="SageCarry",OdamaCarry="OdamaCarry",ShurikenCarry="ShurikenCarry",RasenRenCarry="RasenRenCarry"},
} :: {[string]: {[string]: string}}

-- Shared actions reference one decoded take. Never match an alias by id alone.
local aliases: {[string]: {[string]: {string}}} = {
	Itachi = {
		ItachiEye={"Common","Eye"}, ItachiYasaka={"Common","Yasaka"},
		ItachiRibs={"Common","Ribs"}, ItachiSusanoo={"Common","SusanooRise"},
	},
	Madara = {
		MadaraEye={"Common","Eye"}, MadaraIllusion={"Kakashi","KakashiGenjutsu"},
		SusanooBones={"Common","Ribs"}, MadaraSusanoo={"Common","SusanooRise"},
		PerfectSusanoo={"Common","Armor"}, YasakaVolley={"Common","Yasaka"},
	},
	Sasuke = {
		Sharingan={"Common","Eye"}, Mangekyo={"Kakashi","KakashiMangekyo"},
		SasukeGenjutsu={"Kakashi","KakashiGenjutsu"}, ChibakuTensei={"Common","Chibaku"},
		SusanooRibs={"Common","Ribs"}, Susanoo={"Common","SusanooRise"}, CompleteSusanoo={"Common","Armor"},
	},
	Obito = {
		CastKamui={"Kakashi","KakashiKamui"}, CastEye={"Common","Eye"},
		CastSeal={"Nagato","ReceiverStance"}, CastIllusion={"Kakashi","KakashiGenjutsu"},
		CastMangekyo={"Kakashi","KakashiMangekyo"},
	},
	Nagato = {NagatoChibaku={"Common","Chibaku"}},
}

-- Carried spheres override only these joints, so the legs keep the shared run.
local ARM = {"RightShoulder","RightElbow","RightWrist"}
local BOTH = {"RightShoulder","RightElbow","RightWrist","LeftShoulder","LeftElbow","LeftWrist"}
local UPPER = {"Waist","Neck","RightShoulder","RightElbow","RightWrist","LeftShoulder","LeftElbow","LeftWrist"}
local CARRY = {RasenganCarry=ARM, SageCarry=BOTH, OdamaCarry=UPPER, ShurikenCarry=UPPER, RasenRenCarry=UPPER}
-- Poses without an end: replayed once a second instead of following a cast.
Motion.Loops = {Meditation=true, SagePrepare=true, RasenganHelper=true} :: {[string]:boolean}

function Motion.has(hero: string, castId: string): boolean
	local takes = Motion.Takes[hero]
	return (takes ~= nil and takes[castId] ~= nil) or (aliases[hero] ~= nil and aliases[hero][castId] ~= nil)
end

-- Upper-body joints of a carried technique, or nil when the hero has none.
function Motion.carry(hero: string, carryId: string, time: number): {[string]: CFrame}?
	local full = Motion.sample(hero, carryId, time % 1)
	local joints = CARRY[carryId]
	if not full or not joints then return nil end
	local upper: {[string]: CFrame} = {}
	for _, joint in joints do upper[joint] = full[joint] end
	return upper
end

-- One decoded bank per hero, shared with that hero's clones.
local banks: {[string]: any} = {}

function Motion.sample(hero: string, castId: string, progress: number): {[string]: CFrame}?
	local shared = aliases[hero] and aliases[hero][castId]
	if shared then hero, castId = shared[1], shared[2] end
	local takes = Motion.Takes[hero]
	local take = takes and takes[castId]
	if not take then return nil end
	local clip = banks[hero]
	if not clip then
		clip = Bank(require(script.Parent.CastClips:FindFirstChild(hero) :: ModuleScript) :: any)
		banks[hero] = clip
	end
	return clip(take, progress)
end

-- Sasuke carries lightning in the opposite hand. Reflect the full local
-- rotation (S * R * S) as well as the joint names, without touching the cache.
local opposite: {[string]: string} = {}
for _, limb in {"Shoulder","Elbow","Wrist","Hip","Knee","Ankle"} do
	opposite["Left"..limb] = "Right"..limb
	opposite["Right"..limb] = "Left"..limb
end
function Motion.chidori(hero: string, key: string, progress: number, elapsed: number, contact: number?): {[string]: CFrame}
	local take, phase = key, progress
	if key == "Idle" then
		take, phase = "RaikiriHold", elapsed % 1
	elseif key == "Run" then
		take, phase = "RaikiriCarry", (elapsed * 13 / (2 * math.pi)) % 1
	elseif key ~= "RaikiriCharge" and key ~= "ChidoriImpact" then
		-- The attack profile owns contact. On a miss the arm retracts and keeps the charge.
		local hit = math.clamp(contact or .36, .01, .99)
		take = "RaikiriDrive"
		phase = if progress <= hit then progress / hit else (1 - progress) / (1 - hit)
	end
	local pose = Motion.sample("Kakashi", take, phase) :: {[string]: CFrame}
	if hero == "Kakashi" then return pose end
	local result: {[string]: CFrame} = {}
	local reflect = Vector3.new(-1,1,1)
	for joint, cf in pose do
		result[opposite[joint] or joint] = CFrame.fromMatrix(cf.Position * reflect, -cf.RightVector * reflect, cf.UpVector * reflect)
	end
	return result
end

return Motion
