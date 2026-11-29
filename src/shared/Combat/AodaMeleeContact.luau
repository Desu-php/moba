--!strict
local Pose = require(game.ReplicatedStorage.Shared.AodaPose)
local Config = require(game.ReplicatedStorage.Shared.Config.CombatConfig)
type Station = {name: string, rest: CFrame, offset: Vector3, radius: number}
local stations: {[Model]: {Station}} = setmetatable({}, {__mode = "k"}) :: any
local Contact = {}

local function bind(model: Model, scale: number): {Station}
	local result: {Station} = {}
	local skin = model:FindFirstChild("AodaSkin")
	if not skin or not skin:IsA("MeshPart") then return result end
	local offset = skin:GetAttribute("AodaOffset") :: CFrame
	for _, bone in skin:GetDescendants() do
		if not bone:IsA("Bone") then continue end
		local rest = offset * skin.CFrame:ToObjectSpace(bone.WorldCFrame)
		if bone.Name == "Head" then
			for i = 1, 3 do
				table.insert(result, {name = bone.Name, rest = rest, offset = Vector3.new(0, -i * scale, 0), radius = (if i == 3 then 1 else 1.5) * scale})
			end
		else
			local index = tonumber(string.match(bone.Name, "^Spine(%d+)$"))
			if index then
				-- The imported skin tapers over 24 spine bones.
				local radius = 1.12 * (1 - (index / 24)^1.9)^.75 + .035
				table.insert(result, {name = bone.Name, rest = rest, offset = Vector3.zero, radius = math.max(.5, radius) * scale})
			end
		end
	end
	stations[model] = result
	return result
end

function Contact.find(model: Model, origin: CFrame, box: CFrame, size: Vector3, profile: Config.AttackProfile, ray: RaycastParams, now: number): (Vector3?, number)
	local root = model.PrimaryPart
	local scale = (model:GetAttribute("AodaScale") or 1) :: number
	if not root or (root.Position - origin.Position).Magnitude > profile.MaxTargetDistance + 30 * scale then return nil, math.huge end
	local first, second, alpha, reach = Pose.sample(model, now, scale)
	local half = size * .5
	local closest: Vector3? = nil
	local distance = math.huge
	for _, station in stations[model] or bind(model, scale) do
		local name = station.name
		local pose = Pose.transform(name, first[name], second[name], alpha, reach, scale)
		local center = (root.CFrame * station.rest * pose):PointToWorldSpace(station.offset)
		local localCenter = box:PointToObjectSpace(center)
		local radius = station.radius
		if (localCenter - localCenter:Max(-half):Min(half)).Magnitude > radius then continue end
		local delta = center - origin.Position
		local d = math.max(0, delta.Magnitude - radius)
		if d >= distance or d > profile.MaxTargetDistance or origin.LookVector:Dot(delta) < delta.Magnitude * profile.MinimumForwardDot - radius then continue end
		local obstruction = workspace:Raycast(origin.Position, delta, ray)
		if not obstruction or obstruction.Instance:IsDescendantOf(model) then
			closest, distance = center, d
		end
	end
	return closest, distance
end

return Contact
