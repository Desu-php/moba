--!strict
-- Ability id -> Blender clip from CastClips. Anything not listed (fire, Zabuza,
-- abilities not redone yet) keeps its previous pose.
local Bank = require(script.Parent.PoseClipBank)
local Motion = {}
Motion.Takes = {
	Neji={NejiSpin="NejiSpin",NejiPalm="NejiPalm",NejiEye="NejiEye",Neji64="Neji64",NejiBurst="NejiBurst",Neji128="Neji128",NejiTwin="NejiTwin",NejiGuard="NejiGuard"},
	Sasuke={ChidoriNagashi="ChidoriNagashi",Kirin="Kirin"},
	Kakashi={KakashiEarthWall="KakashiEarthWall",KakashiWaterWall="KakashiWaterWall",KakashiClone="KakashiClone",KakashiWolf="KakashiWolf",KakashiRaiden="KakashiRaiden",KakashiKunai="KakashiKunai",KakashiDive="KakashiDive",KakashiEmerge="KakashiEmerge",KakashiNinken="KakashiNinken",KakashiPakkun="KakashiPakkun",KakashiSharingan="KakashiSharingan",KakashiMangekyo="KakashiMangekyo",KakashiGenjutsu="KakashiGenjutsu",KakashiKamui="KakashiKamui",KakashiShelter="KakashiKamui",KakashiRescue="KakashiKamui",RaikiriHold="RaikiriHold",ChidoriImpact="RaikiriStrike"},
	OrangeNinja={RasenganPrepare="RasenganPrepare",RasenganHelper="RasenganHelper",RasenganStrike="RasenganStrike",OdamaPrepare="OdamaPrepare",OdamaStrike="OdamaStrike",RasenshurikenPrepare="RasenshurikenPrepare",RasenshurikenStrike="RasenshurikenStrike",RasenshurikenThrow="RasenshurikenThrow",RasenRenPrepare="RasenRenPrepare",KcmRasenganPull="KcmRasenganPull",KcmRasenganWave="KcmRasenganWave",SagePrepare="SagePrepare",Meditation="Meditation",ShadowClones="ShadowClones",RasenganCarry="RasenganCarry",SageCarry="SageCarry",OdamaCarry="OdamaCarry",ShurikenCarry="ShurikenCarry",RasenRenCarry="RasenRenCarry"},
} :: {[string]: {[string]: string}}

-- Carried spheres override only these joints, so the legs keep the shared run.
local ARM = {"RightShoulder","RightElbow","RightWrist"}
local BOTH = {"RightShoulder","RightElbow","RightWrist","LeftShoulder","LeftElbow","LeftWrist"}
local UPPER = {"Waist","Neck","RightShoulder","RightElbow","RightWrist","LeftShoulder","LeftElbow","LeftWrist"}
local CARRY = {RasenganCarry=ARM, SageCarry=BOTH, OdamaCarry=UPPER, ShurikenCarry=UPPER, RasenRenCarry=UPPER}
-- Poses without an end: replayed once a second instead of following a cast.
Motion.Loops = {Meditation=true, SagePrepare=true, RasenganHelper=true}

function Motion.has(hero: string, castId: string): boolean
	local takes = Motion.Takes[hero]
	return takes ~= nil and takes[castId] ~= nil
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

return Motion
