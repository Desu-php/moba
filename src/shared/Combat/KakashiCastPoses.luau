--!strict
-- Seconds each Kakashi gesture lasts after the server cast. The poses themselves
-- are Blender takes played by CastMotion.
local P = {}
P.duration = {
	KakashiEarthWall=.75, KakashiWaterWall=1.05, KakashiClone=.55, KakashiWolf=.76,
	KakashiRaiden=3, KakashiKunai=.46, KakashiDive=.40, KakashiEmerge=.56,
	KakashiNinken=.83, KakashiPakkun=.70, KakashiSharingan=.56, KakashiMangekyo=.72,
	KakashiGenjutsu=.8, KakashiKamui=1.5, KakashiShelter=2, KakashiRescue=2,
} :: {[string]: number}
return P
