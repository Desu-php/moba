--!strict
local Encoding = game:GetService("EncodingService")

-- Each source triangle splits along its altitude into two Roblox wedges.
local function triangle(parent: Folder, driver: BasePart, a: Vector3, b: Vector3, c: Vector3, color: Color3, alpha: number)
	local ab, ac, bc = b-a, c-a, c-b
	if ab.Magnitude > ac.Magnitude and ab.Magnitude > bc.Magnitude then
		a, c = c, a
	elseif ac.Magnitude > bc.Magnitude then
		a, b = b, a
	end
	ab, ac, bc = b-a, c-a, c-b
	local normal = ac:Cross(ab)
	if normal.Magnitude < .0001 then return end
	local right, back = normal.Unit, bc.Unit
	local up = back:Cross(right).Unit
	local height = math.abs(ab:Dot(up))
	local function wedge(x: Vector3, z: Vector3, center: Vector3, length: number)
		if length < .01 or height < .01 then return end
		local part = Instance.new("WedgePart")
		part.Size = Vector3.new(.015, height, length)
		part.Color, part.Transparency = color, alpha
		part.Material = Enum.Material.SmoothPlastic
		part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
		part.CFrame = driver.CFrame * CFrame.fromMatrix(center, x, up, z)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = driver, part
		weld.Parent = part
		part.Parent = parent
	end
	wedge(right, back, (a+b)*.5, math.abs(ab:Dot(back)))
	wedge(-right, -back, (a+c)*.5, math.abs(ac:Dot(back)))
end

-- Bound repeated props to one simple shape per driver while mesh data is unavailable.
local function simplePart(driver: BasePart, layer: Folder, round: boolean, color: Color3, material: Enum.Material, alpha: number)
	local part = Instance.new("Part")
	part.Shape = if round then Enum.PartType.Ball else Enum.PartType.Block
	part.Color = color
	part.Size, part.CFrame = driver.Size, driver.CFrame
	part.Transparency = alpha
	part.Material = material
	part.CastShadow = false
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = driver, part
	weld.Parent = part
	part.Parent = layer
end

local function show(driver: BasePart)
	if not driver:IsDescendantOf(workspace) or driver:FindFirstChild("StormSurface") or driver:FindFirstChild("LowDetail") then return end
	local data = driver:FindFirstChild("Silhouette")
	if not data or not data:IsA("StringValue") then return end

	local layer = Instance.new("Folder")
	layer.Name = "LowDetail"
	local alpha = (driver:GetAttribute("PropTransparency") or 0) :: number
	if driver.Name == "Gunbai0" or driver.Name == "Gunbai1" then
		local blade = driver.Name == "Gunbai0"
		simplePart(driver, layer, blade, if blade then Color3.fromRGB(100,69,61) else Color3.fromRGB(64,52,45), Enum.Material.Wood, alpha)
		layer.Parent = driver
		return
	end
	local owner = driver:FindFirstAncestorOfClass("Model")
	if owner and owner.Name=="Madara_WoodArmor" then
		local color = if driver.Name=="Susanoo4" then Color3.fromRGB(98,196,247) else Color3.fromRGB(56,132,224)
		simplePart(driver, layer, true, color, Enum.Material.Neon, math.max(.55,alpha))
		layer.Parent = driver
		return
	end
	local bytes = Encoding:Base64Decode(buffer.fromstring(data.Value))
	local function vertex(offset: number): Vector3
		return Vector3.new(buffer.readi16(bytes,offset), buffer.readi16(bytes,offset+2), buffer.readi16(bytes,offset+4)) * driver.Size / 16384
	end
	for i=0,buffer.len(bytes)-21,21 do
		local color = Color3.fromRGB(buffer.readu8(bytes,i+18), buffer.readu8(bytes,i+19), buffer.readu8(bytes,i+20))
		triangle(layer, driver, vertex(i), vertex(i+6), vertex(i+12), color, alpha)
	end
	layer.Parent = driver
end
return {show = show}
