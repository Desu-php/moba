--!strict
-- A book cover is independent of the first cast, its target and its cooldown.
local covers: {[string]: {[string]: string}} = {
	Sasuke = {Chidori = "SasukeLightningBook", SasukeGenjutsu = "SasukeEyesBook"},
	Kakashi = {KakashiRaikiri = "KakashiTechniques", KakashiGenjutsu = "KakashiEyeBook"},
	Madara = {ForestAdvance = "MadaraWoodBook", MadaraIllusion = "MadaraMangekyoBook", LimboPush = "MadaraRinneganBook"},
	Obito = {ObitoVortex = "ObitoKamuiBook", ReceiverStance = "ObitoRinneganBook"},
	Itachi = {ItachiBind = "ItachiGen", ItachiFlame = "ItachiMSBook", ItachiRibs = "ItachiSusanoo"},
	Nagato = {BanshoTenin = "DevaPath", RinneBird = "NagatoRinnegan"},
}

local function key(hero: string, id: string, book: boolean, rank: number, gate: number?): string
	if book then
		if id == "SasukeGenjutsu" and rank >= 4 then return "SasukeEternalEyesBook" end
		local group = covers[hero]
		return if group then group[id] or id else id
	end
	if id == "MadaraEye" and rank >= 3 then return if rank >= 5 then "MadaraRinnegan" else "MadaraMangekyo" end
	if id == "ItachiEye" and rank >= 3 then return "ItachiMS" end
	if id == "GuyGate" and gate and gate > 1 then return "GuyGate" .. gate end
	if hero == "Sasuke" and id == "KirinPrepare" then return "SasukeKirinPrepareComplete" end
	return id
end

return key
