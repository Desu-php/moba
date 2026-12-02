--!strict
local ForestTrees = require(game.ReplicatedStorage.Shared.ForestTrees)

type Piece = {mesh: MeshPart, scale: Vector3, offset: Vector3, rotation: CFrame, leaf: boolean}
type Tree = {foot: Vector3, delay: number, pieces: {Piece}}

local Grove = {}

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x*x*(3-2*x)
end

function Grove.plant(parent: Folder, from: Vector3, to: Vector3, caster: Model, random: Random): (number, number) -> ()
	local span = (to-from)*Vector3.new(1,0,1)
	local side = if span.Magnitude > .1 then span.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
	local count = math.clamp(math.ceil(span.Magnitude/16), 2, 4)
	local sideSign = if random:NextInteger(0,1) == 0 then -1 else 1
	local ray = RaycastParams.new()
	ray.FilterDescendantsInstances = {caster}
	ray.RespectCanCollide = true
	local trees: {Tree} = {}

	for index = 1, count do
		local fraction = (index-random:NextNumber(.08,.32))/count
		local site = from:Lerp(to,fraction) + side*sideSign*random:NextNumber(5,10)
		sideSign = -sideSign
		local hit = workspace:Raycast(site+Vector3.yAxis*10, -Vector3.yAxis*32, ray)
		if not hit or hit.Normal.Y < .5 or not hit.Instance.Anchored then continue end
		local foot = hit.Position-Vector3.yAxis*.4
		local style = if random:NextInteger(1,2) == 1 then "Forked" else "Leaning"
		local height = if index == count then random:NextNumber(28,35) else random:NextNumber(17,26)
		local frame = CFrame.new(foot)*CFrame.Angles(0,random:NextNumber(0,2*math.pi),0)
		local model = Instance.new("Model")
		model.Name = "MokutonTree"
		ForestTrees.draw(model,style,frame,height,nil,false,random:NextNumber(-1,1))
		local pieces: {Piece} = {}
		for _,mesh in model:GetChildren() do
			if mesh:IsA("MeshPart") then
				table.insert(pieces,{mesh=mesh,scale=mesh.Size,offset=mesh.Position-foot,
					rotation=mesh.CFrame.Rotation,leaf=mesh.Name=="Leaves"})
				mesh.CastShadow = false
			end
		end
		table.insert(trees,{foot=foot,delay=.1+fraction*.58,pieces=pieces})
		model.Parent = parent
	end

	return function(age: number, fade: number)
		for _,tree in trees do
			local t = age-tree.delay
			local wood = math.max(.002,smooth(t/1.2)*fade)
			local foliage = math.max(.002,smooth((t-.64)/1.25)*fade)
			for _,piece in tree.pieces do
				piece.mesh.Size = piece.scale*(if piece.leaf then foliage else wood)
				piece.mesh.CFrame = CFrame.new(tree.foot+piece.offset*wood)*piece.rotation
			end
		end
	end
end

return Grove
