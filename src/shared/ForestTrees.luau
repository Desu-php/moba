--!strict
-- Naruto Trees by XXKinqAnthonyXX (11944077324), Bare Tree by JamieReyers (14988420420).
-- Templates contain only the original mesh geometry, with the trunk foot at the local origin.
local treeModels = script.Parent:WaitForChild("ForestModels")
local ForestTrees = {}
function ForestTrees.crown(parent: Instance, name: string, frame: CFrame, size: Vector3, color: Color3): MeshPart
	local mesh = (treeModels:WaitForChild("Cedar"):WaitForChild("Leaves") :: MeshPart):Clone()
	mesh.Name=name
	mesh.CFrame,mesh.Size,mesh.Color,mesh.Material=frame,size,color,Enum.Material.SmoothPlastic
	mesh.Parent=parent
	return mesh
end

-- The same ten-stud foliage footprint is used for both battlefields.
function ForestTrees.brush(root: Instance, origin: Vector3, patches: {{number}})
	for i,q in patches do
		local c=CFrame.new(origin+Vector3.new(q[1],0,q[2]))
		local base=if q[1]<0 then Color3.fromRGB(61,106,55) else Color3.fromRGB(67,88,72)
		for j=0,10 do
			local a,r=j*2.4,math.sqrt(j)*2.45
			local cf=c*CFrame.new(math.sin(a)*r,1.9,math.cos(a)*r)*CFrame.Angles(0,a,.28)
			local leaf=ForestTrees.crown(root,"Brush"..i.."_"..j,cf,Vector3.new(8,7+j%3,7),
				if j%3==0 then Color3.fromRGB(136,169,76) else base)
			leaf:SetAttribute("Bush",i)
		end
	end
end
function ForestTrees.draw(parent: Instance, style: string, foot: CFrame, height: number, maxRadius: number?, ash: boolean, shade: number, accent: Color3?): Vector3
	local template = treeModels:FindFirstChild(style) :: Folder
	local scale = height/30
	if maxRadius then scale=math.min(scale,maxRadius/(template:FindFirstChild("Radius") :: NumberValue).Value) end
	local crown=foot.Position
	for _,original in template:GetChildren() do
		if not original:IsA("MeshPart") then continue end
		local mesh = original:Clone()
		mesh.Size = original.Size*scale
		mesh.CFrame = foot*CFrame.new(original.Position*scale)*original.CFrame.Rotation
		if mesh.Name=="Leaves" then
			local light = math.clamp((original.Position.Y-7)/24 + shade*.18,0,1)
			mesh.Color = if accent then accent:Lerp(Color3.fromRGB(27,45,41),.67*(1-light))
				elseif ash then Color3.fromRGB(46,63,55):Lerp(Color3.fromRGB(83,104,73),light)
				else Color3.fromRGB(45,86,58):Lerp(Color3.fromRGB(109,151,71),light)
			mesh.Material = Enum.Material.SmoothPlastic
		else
			mesh.Color = if ash then Color3.fromRGB(80,71,66) else Color3.fromRGB(99,73,52)
			mesh.Material = Enum.Material.Wood
		end
		mesh.Parent = parent
		if mesh.Name=="Leaves" then
			local top=mesh.Position+Vector3.yAxis*mesh.Size.Y*.45
			if top.Y>crown.Y then crown=top end
		end
	end
	return crown
end
return ForestTrees
