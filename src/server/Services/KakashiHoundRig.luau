--!strict
local Hounds = {}
local v = Vector3.new
local rgb = Color3.fromRGB
local dark = rgb(43,36,35)
local canvas = rgb(47,65,85)
local steel = rgb(165,176,178)

function Hounds.new(scout: boolean, index: number, lightning: boolean?): Model
	local model = Instance.new("Model")
	model.Name = if scout then "Паккун" else "Нинкэн"
	local broad = not scout and not lightning and index == 2
	model:SetAttribute("LightningWolf",lightning==true)
	local brindle = not scout and index == 3
	local fur = if scout then rgb(186,146,106) elseif broad then rgb(66,67,72) elseif brindle then rgb(141,97,68) else rgb(162,151,131)
	local light = if scout then rgb(210,176,137) elseif broad then rgb(144,137,127) else rgb(221,196,160)
	local mask = if scout or broad then dark else fur:Lerp(dark,.55)
	local function oval(name: string, center: Vector3, size: Vector3, color: Color3, angle: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		-- A Ball Part renders round even with unequal extents. A sphere mesh on a block
		-- keeps three independent axes for the ribcage, muzzle and leg segments.
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		p.Size = size
		p.CFrame = CFrame.new(center)*CFrame.Angles(math.rad(angle or 0),0,0)
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.CanQuery = name=="HumanoidRootPart" or name=="Head" or name=="Ribcage"
		p.CanTouch = false
		p.CanCollide = false
		p.Massless = true
		p.Parent = model
		return p
	end
	local function join(a: BasePart, b: BasePart, name: string, pivot: Vector3?)
		local frame = CFrame.new(pivot or b.Position)
		local j = Instance.new("Motor6D")
		j.Name = name
		j.Part0 = a
		j.Part1 = b
		j.C0 = a.CFrame:ToObjectSpace(frame)
		j.C1 = b.CFrame:ToObjectSpace(frame)
		j.Parent = a
	end
	local function detail(parent: BasePart, name: string, center: Vector3, size: Vector3, color: Color3, angle: number?): Part
		local p = oval(name,center,size,color,angle)
		local w = Instance.new("WeldConstraint")
		w.Part0 = parent
		w.Part1 = p
		w.Parent = p
		return p
	end
	local root = oval("HumanoidRootPart",Vector3.zero,v(.84,.75,1.7),fur)
	root.Transparency = 1
	root.Anchored = true
	root.Massless = false
	root.RootPriority = 127
	model.PrimaryPart = root
	local width = if broad then 1.25 elseif scout then 1.04 else .93
	local length = if scout then .81 elseif lightning then 1.22 else 1
	local chest = oval("Ribcage",v(0,.04,-.17*length),v(width,1.06,1.77*length),fur,-5)
	join(root,chest,"Spine",Vector3.zero)
	detail(chest,"Haunch",v(0,.07,.57*length),v(width*.88,.87,1.14*length),fur,7)
	detail(chest,"Brisket",v(0,-.08,-.56*length),v(width*.82,.95,.82),light,-15)
	local neck = detail(chest,"Ruff",v(0,.36,-.65*length),v(width*.94,.97,.83),fur,-25)
	local hz = -.95*length
	local head = oval("Head",v(0,.66,hz),if scout then v(1.16,.95,.90) else v(width*.99,.91,.98),fur)
	join(neck,head,"Neck",v(0,.42,hz+.24))
	local snout = if scout then .50 elseif broad then .66 elseif lightning then .94 else .80
	local tip = hz-.34-snout*.62
	local jaw=oval("Jaw",v(0,.43,tip+.13),v(if scout then .62 else .48,.29,snout*.88),light)
	join(head,jaw,"BiteJaw",v(0,.49,hz-.17))
	detail(jaw,"Lower lip",v(0,.54,tip+.13),v(if scout then .53 else .42,.08,snout*.85),rgb(68,39,45))
	if lightning then
		for i=0,3 do
			detail(neck,"Hackle",v(0,.74-.055*i,-.60+.26*i),v(.44,.36,1.21-i*.09),light,-32)
		end
	elseif brindle then
		for _,side in {-1,1} do
			detail(head,"Temple",v(side*.39,.75,hz-.16),v(.18,.40,.24),mask,24)
		end
	end
	detail(head,"Bridge",v(0,.60,tip+.14),v(if scout then .73 else .55,.39,snout),mask,-4)
	detail(head,"Nose",v(0,.65,tip-snout*.32),v(.34,.225,.22),dark)
	for _,s in {-1,1} do
		local x=s*(if scout then .36 else width*.35)
		detail(head,"Cheek",v(x*.92,.51,hz-.20),v(.39,.47,.49),light,-12)
		detail(head,"Eye",v(x,.76,hz-.34),v(.18,.19,.16),dark)
		detail(head,"Catchlight",v(x+.032,.793,hz-.406),v(.052,.056,.041),rgb(242,227,192))
		detail(head,"Brow",v(x,.856,hz-.30),v(.26,.099,.17),mask)
		local earCenter = v(s*width*.47,if scout or broad then .80 else 1.05,hz+.09)
		local ear = oval("Ear",earCenter,if scout or broad then v(.27,.54,.39) else v(.34,.51,.32),mask)
		ear.CFrame *= CFrame.Angles(-.22,0,s*(if scout or broad then .44 else -.25))
		join(head,ear,"Ear"..tostring(s),v(s*width*.42,.95,hz+.10))
	end
	if not lightning then
		detail(neck,"Bandanna",v(0,.405,hz+.21),v(width*1.03,.35,.83),canvas,-12)
		local bandZ = if scout then hz-.29 else hz+.15
		local bandY = if scout then .99 else .40
		if scout then
			for _,s in {-1,1} do
				local crease=detail(head,"Muzzle fold",v(s*.205,.673,hz-.51),v(.24,.075,.15),fur:Lerp(mask,.53))
				crease.CFrame*=CFrame.Angles(0,0,s*.24)
			end
			detail(head,"Forehead wrap",v(0,.97,hz),v(1.10,.29,.84),canvas)
			detail(chest,"Blue jacket",v(0,.11,-.01),v(width*1.06,1.04,1.38),canvas,-5)
			detail(chest,"Jacket collar",v(0,.36,-.42),v(width*1.12,.42,.85),rgb(64,84,103),-20)
		end
		local plateParent = if scout then head else neck
		detail(plateParent,"Forehead protector",v(0,bandY,bandZ-.10),v(.57,.22,.13),steel)
		detail(plateParent,"Leaf spiral",v(0,bandY,bandZ-.165),v(.13,.11,.026),dark)
		detail(plateParent,"Leaf centre",v(.012,bandY+.004,bandZ-.181),v(.064,.052,.02),steel)
		for _,s in {-1,1} do detail(plateParent,"Rivet",v(s*.215,bandY,bandZ-.149),v(.045,.045,.037),dark) end
	end
	local tailBase = v(0,.20,.88*length)
	local tail = oval("Tail",tailBase+v(0,.16,.25),v(.30,.35,.73),fur,-34)
	join(chest,tail,"TailBase",tailBase)
	local tailTip = detail(tail,"Brush",tailBase+v(0,if scout then .46 else .26,.57),v(.22,.25,.55),if scout then fur else light,if scout then -76 else -8)
	if scout then detail(tailTip,"Curled tip",tailBase+v(0,.63,.43),v(.18,.20,.40),fur,18) end
	local legLength = if scout then .74 elseif broad then .96 elseif lightning then 1.06 elseif brindle then .91 else 1.06
	local function limb(name: string, a: Vector3, b: Vector3, radius: number, color: Color3, parent: BasePart)
		local p = oval(name,(a+b)/2,v(radius,radius,(a-b).Magnitude+radius*.60),color)
		p.CFrame = CFrame.lookAt(p.Position,b)
		join(parent,p,name,a)
		return p
	end
	for _,s in {-1,1} do
		for _,front in {true,false} do
			local key = (if front then "Front" else "Hind")..(if s<0 then "L" else "R")
			local hip = v(s*width*.34,-.035,(if front then -.53 else .64)*length)
			local knee = hip+v(s*.018,-legLength*.51,if front then .14 else -.27)
			local ankle = knee+v(0,-legLength*.47,if front then -.095 else .24)
			local pad = ankle+v(0,-.14,-.115)
			local upper = limb(key.."Upper",hip,knee,if front then .34 else .47,fur,chest)
			local lower = limb(key.."Lower",knee,ankle,if broad then .26 else .22,light,upper)
			local foot = oval(key.."Foot",pad,v(.29,.235,.45),light)
			join(lower,foot,key.."Foot",ankle)
			for _,toe in {-1,0,1} do detail(foot,"Toe",pad+v(toe*.078,-.025,-.14),v(.13,.14,.17),light) end
		end
	end
	model:SetAttribute("FoldedEars",scout or broad)
	model:SetAttribute("SoleHeight",legLength+.29)
	model:SetAttribute("KakashiScout",scout)
	model:AddTag("KakashiHound")
	if scout then model:ScaleTo(.83);model:SetAttribute("SoleHeight",(.74+.29)*.83) end
	return model
end
return Hounds
