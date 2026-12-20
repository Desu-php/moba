--!strict
local Assets = game:GetService("AssetService")
local Costume = require(script.Parent.HeroAppearanceTransition)
local Skin = {}
-- Cross sections run from the muzzle toward the tail. Each section specifies
-- depth, half-width, underside and crest in model space.
type Section = {number}
local forms: {[string]: {Section}} = {
	Coat = {
		{-.98,.09,-.12,.26},{-.87,.34,-.36,.47},{-.64,.49,-.56,.62},
		{-.35,.54,-.52,.60},{-.06,.51,-.40,.55},{.26,.40,-.23,.51},
		{.53,.43,-.26,.49},{.76,.44,-.33,.46},{.96,.30,-.22,.37},{1.09,.07,-.06,.19},
	},
	Skull = {
		{-.52,.16,-.14,.075},{-.39,.31,-.25,.21},{-.22,.44,-.34,.37},
		{-.04,.50,-.40,.48},{.16,.49,-.39,.47},{.32,.42,-.31,.39},{.47,.26,-.20,.25},{.52,.07,-.03,.10},
	},
	Ear = {
		{-.50,.23,-.13,.12},{-.38,.43,-.23,.20},{-.22,.49,-.26,.24},
		{.06,.39,-.21,.22},{.30,.22,-.12,.16},{.49,.028,-.025,.042},
	},
}
local templates: {[string]: MeshPart} = {}
local state = "idle"
local completed = Instance.new("BindableEvent")

local function make(name: string, sections: {Section}): MeshPart
	local mesh = assert(Assets:CreateEditableMesh())
	local count = 20
	local rings: {{number}} = {}
	local function point(i: number, angle: number): Vector3
		local s = sections[i]
		local mid = (s[3]+s[4])*.5
		local y = math.sin(angle)
		-- The planes of the cheeks and flanks stay broad around the midline.
		local x = math.cos(angle)*(1+.09*math.abs(y))
		local profile=mid+y*(s[4]-s[3])*.5
		if name=="Ear" then return Vector3.new(x*s[2],s[1],-profile) end
		return Vector3.new(x*s[2],profile,s[1])
	end
	local normals: {[number]: number} = {}
	local colors: {[number]: number} = {}
	local shades: {number} = {}
	for j=1,count do
		local angle = (j-1)*2*math.pi/count
		local shade = .91+.09*math.sin(angle)
		shades[j] = mesh:AddColor(Color3.new(shade,shade,shade),1)
	end
	for i=1,#sections do
		local ring: {number} = {}
		for j=1,count do
			local a = (j-1)*2*math.pi/count
			local vertex = mesh:AddVertex(point(i,a))
			local tangent = point(i,a+.005)-point(i,a-.005)
			local axial = point(math.min(#sections,i+1),a)-point(math.max(1,i-1),a)
			normals[vertex] = mesh:AddNormal(tangent:Cross(axial).Unit)
			colors[vertex] = shades[j]
			ring[j] = vertex
		end
		rings[i] = ring
	end
	local function triangle(a: number,b: number,c: number)
		local f = mesh:AddTriangle(a,b,c)
		mesh:SetFaceNormals(f,{normals[a],normals[b],normals[c]})
		mesh:SetFaceColors(f,{colors[a],colors[b],colors[c]})
	end
	for i=1,#rings-1 do
		for j=1,count do
			local k = j%count+1
			local a,b = rings[i],rings[i+1]
			triangle(a[j],a[k],b[j]);triangle(a[k],b[k],b[j])
		end
	end
	for j=2,count-1 do
		triangle(rings[1][1],rings[1][j+1],rings[1][j])
		local last = rings[#rings]
		triangle(last[1],last[j],last[j+1])
	end
	local part = Assets:CreateMeshPartAsync(Content.fromObject(mesh))
	part.CanCollide=false;part.CanQuery=false;part.CanTouch=false;part.Massless=true
	return part
end

function Skin.fit(model: Model)
	if state=="idle" then
		state="building"
		-- Some published experiences disallow procedural meshes. The articulated
		-- native rig is also a complete, independently renderable hound.
		local ok = pcall(function()
			for name,sections in forms do templates[name] = make(name,sections) end
		end)
		state=if ok then "ready" else "unavailable"
		completed:Fire()
	elseif state=="building" then completed.Event:Wait() end
	if state~="ready" or not model:IsDescendantOf(workspace) then return end
	local function fit(name: string, host: BasePart, size: Vector3, offset: CFrame)
		local part = templates[name]:Clone()
		part.Name="Sculpted"..name
		part.Color=host.Color;part.Material=host.Material;part.Size=size
		part.CFrame=host.CFrame*offset
		local weld=Instance.new("WeldConstraint");weld.Part0=host;weld.Part1=part;weld.Parent=part
		part.Parent=model
		Costume.localFade(host,1)
	end
	local chest=model:FindFirstChild("Ribcage")
	local rump=model:FindFirstChild("Haunch")
	local head=model:FindFirstChild("Head")
	if not chest or not chest:IsA("BasePart") or not head or not head:IsA("BasePart") then return end
	fit("Coat",chest,chest.Size*Vector3.new(1.04,1.04,1.27),CFrame.new(0,0,chest.Size.Z*.12)*CFrame.Angles(math.rad(5),0,0))
	if rump and rump:IsA("BasePart") then Costume.localFade(rump,1) end
	fit("Skull",head,head.Size,CFrame.identity)
	for _,p in model:GetChildren() do
		if p.Name=="Ear" and p:IsA("BasePart") then
			local folded=model:GetAttribute("FoldedEars")==true
			fit("Ear",p,p.Size*Vector3.new(1.26,1,1),if folded then CFrame.Angles(math.pi,0,0) else CFrame.identity)
		end
	end
end
return Skin
