--!strict
-- Studio Play only, fresh Classic match with all trees intact.
assert(game:GetService("RunService"):IsStudio())
local scenery = workspace.Map:WaitForChild("ShinobiScenery",10)
assert(scenery and scenery:GetAttribute("GeneratedScenery"))
local service = require(game.ServerScriptService.Server.Services.MapScenery)
local plan = require(game.ReplicatedStorage.Shared.Game.MapSceneryPlan)
local config = require(game.ReplicatedStorage.Shared.Config.MapConfig)
local count, solid, maxHeight = 0, 0, 0
local probe: BasePart? = nil
for _,piece in plan.Build() do
	if not piece.treeStyle then continue end
	local tree = scenery:FindFirstChild(piece.name)
	assert(tree and tree:IsA("Model"))
	local trunk = tree.PrimaryPart
	assert(trunk and trunk:IsA("Part") and trunk.Name == "Trunk" and trunk.Shape == Enum.PartType.Cylinder)
	local foot = trunk.Position - Vector3.yAxis * trunk.Size.X*.5
	assert((foot-config.Origin-Vector3.new(piece.x,1,piece.z)).Magnitude < .001)
	assert(trunk.CanCollide == piece.solid and trunk.CanQuery == piece.solid)
	local top = 0
	for _,part in tree:GetChildren() do
		if not part:IsA("MeshPart") then continue end
		assert(not part.CanQuery and not part.CanCollide and not part.CanTouch,part.Name)
		local extent = part.CFrame:VectorToObjectSpace(Vector3.yAxis):Abs():Dot(part.Size)*.5
		top = math.max(top,part.Position.Y + extent - foot.Y)
	end
	assert(top >= 9.9 and top <= 14.01 and math.abs(top-trunk.Size.X)<.05,tree.Name)
	maxHeight = math.max(maxHeight,top)
	count += 1
	if piece.solid then solid += 1 end
	if piece.x == -56 and piece.z == 224 then probe = trunk end
end
assert(count == 264 and solid == 210 and probe)
local target = assert(probe)
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = {scenery}
local function blocked(): boolean
	local hit = workspace:Raycast(target.Position - Vector3.xAxis*3,Vector3.xAxis*6,params)
	return hit ~= nil and hit.Instance == target
end
assert(blocked())
for _,square in {false,true} do
	service.FellTrees(target.Position,1,square)
	local cleared = not blocked() and not target:IsDescendantOf(workspace)
	task.wait(.25)
	service.RestoreTrees()
	assert(cleared and blocked() and target:IsDescendantOf(scenery))
	task.wait(.25)
end
print("PASS ForestTrees",count,solid,maxHeight)
