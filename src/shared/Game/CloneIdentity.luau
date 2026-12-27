--!strict
-- Only enemy presentation and offensive selection use this identity.
-- The actual target, health, team, kill credit and lifetime remain the summon's.
local Identity = {}

function Identity.cloneOwnerId(model: any): number?
	if model:GetAttribute("EntityKind") ~= "Summon" then return nil end
	local id = model:GetAttribute("SummonOwner")
	if typeof(id) ~= "number" then return nil end
	local team = model:GetAttribute("TeamId")
	if team ~= "Red" and team ~= "Blue" and team ~= "Arena_" .. id then return nil end
	if model:GetAttribute("HeroClone") or model:GetAttribute("NativeNarutoClone")
		or model:GetAttribute("NativeMeditationClone") then return id end
	return nil
end

function Identity.targetKind(model: any): string?
	local kind = model:GetAttribute("EntityKind")
	return if kind == "Summon" and Identity.cloneOwnerId(model) then "Hero" else kind
end

function Identity.belongsTo(model: any, owner: any, id: number): boolean
	return model == owner or (model ~= nil and Identity.cloneOwnerId(model) == id)
end

return table.freeze(Identity)
