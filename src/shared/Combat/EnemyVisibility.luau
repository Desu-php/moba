--!strict
-- True sight reveals brush only. Concealment reasons can overlap.
local Neji = require("../Abilities/NejiDefinitions")
local Visibility = {}
function Visibility.concealed(target: Model): boolean
	return target:GetAttribute("KakashiConcealed") == true
		or target:GetAttribute("ItachiHidden") == true or target:GetAttribute("ItachiSealed") == true
		or target:GetAttribute("NagatoHidden") == true or target:GetAttribute("KakashiBuried") == true
		or target:GetAttribute("KakashiDimension") == true
end
function Visibility.hidden(viewer: Model?, target: Model): boolean
	return Visibility.concealed(target)
		or (target:GetAttribute("BrushHidden") == true and not Neji.sees(viewer, target))
end
-- Rendering is observer-specific. Keep hidden() independent for combat,
-- where revealing a silhouette to allies must never change target legality.
function Visibility.presentation(viewer: Model?, team: string?, target: Model): number
	if target:GetAttribute("ItachiSealed") or target:GetAttribute("KakashiDimension")
		or (viewer and viewer:GetAttribute("ObitoRealm") ~= target:GetAttribute("ObitoRealm")) then
		return 1
	end
	local friendly = viewer == target or (team ~= nil and target:GetAttribute("TeamId") == team)
	if target:GetAttribute("KakashiConcealed") or target:GetAttribute("ItachiHidden")
		or target:GetAttribute("ZabuzaHidden") or target:GetAttribute("NagatoHidden")
		or target:GetAttribute("KakashiBuried") then
		return if friendly then .52 else 1
	end
	if not friendly and target:GetAttribute("BrushHidden") and not Neji.sees(viewer,target) then return 1 end
	return 0
end
return table.freeze(Visibility)
