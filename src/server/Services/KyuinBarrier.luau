--!strict
local Teams = require(script.Parent.TeamService)
local Barrier = {}
type Shield = {root: BasePart, active: () -> boolean, reward: () -> ()}
local shields: {[Model]: Shield} = {}
local radius = 250/16

function Barrier.open(owner: Model, shield: Shield): () -> ()
	shields[owner] = shield
	return function()
		if shields[owner] == shield then shields[owner] = nil end
	end
end

-- Test the swept segment up to the first impact, including launches inside a shield.
function Barrier.absorb(source: Model, start: Vector3, finish: Vector3): boolean
	local delta = finish-start
	local length = delta.Magnitude
	local direction = if length>0 then delta.Unit else Vector3.zero
	local first: Shield? = nil
	local nearest = math.huge
	for owner, shield in shields do
		if not shield.active() or not Teams.IsEnemy(owner,source) then continue end
		local offset = shield.root.Position-start
		local along = offset:Dot(direction)
		local discriminant = radius*radius - (offset:Dot(offset)-along*along)
		if discriminant<0 then continue end
		local half = math.sqrt(discriminant)
		local entry = math.max(0,along-half)
		if along+half>=0 and entry<=length and entry<nearest then first=shield;nearest=entry end
	end
	if not first then return false end
	first.reward()
	return true
end
return Barrier
