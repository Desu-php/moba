--!strict
local Store = require(script.Parent.StoreHeroAppearance)
local template = script.Parent:WaitForChild("ObitoStoreRig") :: Model
return {Apply = function(model: Model)
	Store.apply(model, template, "Obito", "Obito-R15-11116656740-2")
end}
