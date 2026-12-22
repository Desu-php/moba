--!strict
-- Client-only ground ink. Reuse the same few discs and strokes across casts.
local Guide = {}
Guide.chakra = Color3.fromRGB(74, 225, 224)
Guide.paper = Color3.fromRGB(214, 255, 249)
Guide.gold = Color3.fromRGB(255, 190, 84)
Guide.blocked = Color3.fromRGB(255, 97, 82)

local function plate(parent: Folder, name: string): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CastShadow = name, true, false
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Transparency = 1
	p.Parent = parent
	return p
end

local function newDisc(parent: Folder)
	local base = plate(parent, "Seal")
	local surface = Instance.new("SurfaceGui")
	surface.Active = false
	surface.Face = Enum.NormalId.Top
	surface.LightInfluence = 0
	surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	surface.CanvasSize = Vector2.new(512, 512)
	surface.Parent = base
	local circle = Instance.new("Frame")
	circle.BorderSizePixel = 0
	circle.AnchorPoint = Vector2.new(.5,.5)
	circle.Position = UDim2.fromScale(.5,.5)
	circle.Size = UDim2.fromOffset(488,488)
	circle.Parent = surface
	Instance.new("UICorner", circle).CornerRadius = UDim.new(.5,0)
	local stroke = Instance.new("UIStroke")
	stroke.Parent = circle
	local ticks: {Frame} = {}
	for i=0,3 do
		local mark = Instance.new("Frame")
		mark.BorderSizePixel = 0
		mark.AnchorPoint = Vector2.new(.5,.5)
		mark.Size = UDim2.fromOffset(14,14)
		mark.Position = UDim2.new(.5,244*math.cos(i*math.pi/2),.5,244*math.sin(i*math.pi/2))
		mark.Rotation = 45
		mark.Parent = circle
		table.insert(ticks,mark)
	end
	return {base=base, surface=surface, circle=circle, stroke=stroke, ticks=ticks}
end

function Guide.new(name: string, glow: boolean?)
	local layer = Instance.new("Folder")
	layer.Name = name
	local lines: {Part} = {}
	local discs: {typeof(newDisc(layer))} = {}
	local count, used, oldCount, oldUsed = 0,0,0,0
	local function begin()
		count, used = 0,0
	end
	local function finish(parent: Instance?)
		for i=count+1,oldCount do lines[i].Transparency = 1 end
		for i=used+1,oldUsed do discs[i].surface.Enabled = false end
		oldCount,oldUsed = count,used
		layer.Parent = parent or workspace
	end
	local function hide()
		layer.Parent = nil
	end
	local function line(a: Vector3, b: Vector3, width: number, color: Color3, transparency: number)
		local d = b-a
		if d.Magnitude < .025 then return end
		count += 1
		local p = lines[count]
		if not p then
			p = plate(layer,"Stroke")
			p.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
			lines[count] = p
		end
		p.Size = Vector3.new(width,.025,d.Magnitude+.015)
		p.CFrame = CFrame.lookAlong((a+b)*.5,d)
		p.Color, p.Transparency = color, transparency
	end
	local function disc(center: Vector3, radius: number, color: Color3, fill: number, faint: boolean?)
		if radius <= 0 then return end
		used += 1
		local v = discs[used]
		if not v then v=newDisc(layer); discs[used]=v end
		local diameter = radius*2*512/488
		v.base.Size = Vector3.new(diameter,.025,diameter)
		v.base.Position = center
		v.surface.Enabled = true
		v.circle.BackgroundColor3, v.circle.BackgroundTransparency = color,fill
		v.stroke.Color = color
		v.stroke.Thickness = math.clamp(54/radius,1.25,19)
		v.stroke.Transparency = if faint then .44 else .08
		for _,mark in v.ticks do
			mark.Visible = not faint and radius <= 32
			mark.BackgroundColor3 = if color==Guide.blocked then color else Guide.paper
		end
	end
	local function arc(center: Vector3, dir: Vector3, radius: number, half: number, width: number, color: Color3, alpha: number, tolerance: number?)
		local side = dir:Cross(Vector3.yAxis)
		-- For a clipped arc, bound the chord error without reserving eight
		-- strokes for every tiny exposed sliver between overlapping circles.
		local n = if tolerance then math.clamp(math.ceil(half/math.acos(1-math.min(1,tolerance/radius))),1,40)
			else math.clamp(math.ceil(radius*half*.9), 8, 22)
		local last = center+(dir*math.cos(half)-side*math.sin(half))*radius
		for i=1,n do
			local angle = (2*i/n-1)*half
			local point = center+(dir*math.cos(angle)+side*math.sin(angle))*radius
			line(last,point,width,color,alpha)
			last=point
		end
	end
	local function tip(at: Vector3, dir: Vector3, size: number, color: Color3)
		local side = dir:Cross(Vector3.yAxis)*size*.48
		local back = at-dir*size
		for sign=-1,1,2 do
			line(at,back+side*sign,.17*size,color,.06)
			line(back+side*sign,at-dir*size*.68,.11*size,color,.24)
		end
	end
	return {layer=layer, begin=begin, finish=finish, hide=hide, line=line, disc=disc, arc=arc, tip=tip}
end
export type Canvas = typeof(Guide.new(""))
return Guide
