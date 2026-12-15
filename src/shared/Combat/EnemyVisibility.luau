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
return table.freeze(Visibility)
