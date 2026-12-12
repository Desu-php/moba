--!strict
local Assets=game:GetService("AssetService")
local Skin={}
local tau=math.pi*2
local rings,sides=25,10
type Update=(number,number,number)->()

-- A single watertight tube bends around the flight path. A narrow strip on its
-- dorsal edge forms the fin. Budget-limited clients use the native body rig.
function Skin.create(group:Folder,path:(number)->Vector3):Update?
	local editable:EditableMesh?=nil
	local result:Update?=nil
	local ok=pcall(function()
		local mesh=Assets:CreateEditableMesh()
		assert(mesh,"no dynamic mesh budget")
		editable=mesh
		local vertices:{number}={};local fins:{number}={}
		local bodyPositions:{Vector3}={};local finPositions:{Vector3}={}
		local center=Vector3.zero
		local function sample(tail:number,head:number)
			for i=1,rings do
				local k=(i-1)/(rings-1);local at=tail+(head-tail)*k
				local p=path(at);local along=path(math.min(1,at+.004))-path(math.max(0,at-.004))
				local tangent=if along.Magnitude>.001 then along.Unit else Vector3.zAxis
				local side=tangent:Cross(if math.abs(tangent.Y)<.98 then Vector3.yAxis else Vector3.xAxis).Unit
				local up=side:Cross(tangent).Unit
				local radius=.045+.79*math.sin(k*1.86)^.85
				for j=1,sides do
					local a=(j-1)*tau/sides
					bodyPositions[(i-1)*sides+j]=p+side*(radius*math.cos(a))+up*(radius*.84*math.sin(a))-center
				end
				local fin=radius*(.85+.67*(if i%3==1 then 1 else .13))*math.min(1,k*6)
				finPositions[i]=p+up*fin-tangent*(if i%3==1 then radius*.55 else 0)-center
			end
		end
		sample(0,1)
		local low,high=bodyPositions[1],bodyPositions[1]
		for _,list in {bodyPositions,finPositions} do for _,p in list do low=low:Min(p);high=high:Max(p) end end
		center=(low+high)*.5
		local normals:{number}={}
		for i,p in bodyPositions do vertices[i]=mesh:AddVertex(p-center);normals[i]=mesh:AddNormal() end
		for i,p in finPositions do fins[i]=mesh:AddVertex(p-center) end
		local dorsal=mesh:AddColor(Color3.fromRGB(115,75,149),1)
		local violet=mesh:AddColor(Color3.fromRGB(148,98,174),1)
		local belly=mesh:AddColor(Color3.fromRGB(184,144,199),1)
		local function triangle(a:number,b:number,c:number,color:number)
			local id=mesh:AddTriangle(vertices[a],vertices[b],vertices[c])
			mesh:SetFaceNormals(id,{normals[a],normals[b],normals[c]});mesh:SetFaceColors(id,{color,color,color})
		end
		for i=1,rings-1 do
			local base=(i-1)*sides
			for j=1,sides do
				local a=base+j;local b=base+j%sides+1
				local shade=if j>=7 and j<=9 then belly elseif j==3 then dorsal else violet
				triangle(a,a+sides,b,shade);triangle(b,a+sides,b+sides,shade)
			end
			local edge=vertices[base+4];local nextEdge=vertices[base+sides+4]
			local a=mesh:AddTriangle(edge,fins[i],nextEdge);local b=mesh:AddTriangle(nextEdge,fins[i],fins[i+1])
			local backA=mesh:AddTriangle(edge,nextEdge,fins[i]);local backB=mesh:AddTriangle(nextEdge,fins[i+1],fins[i])
			for _,face in {a,b,backA,backB} do mesh:SetFaceColors(face,{dorsal,dorsal,dorsal}) end
		end
		for j=2,sides-1 do
			triangle(1,j,j+1,violet)
			local last=(rings-1)*sides;triangle(last+1,last+j+1,last+j,violet)
		end
		local body=Assets:CreateMeshPartAsync(Content.fromObject(mesh),{CollisionFidelity=Enum.CollisionFidelity.Box})
		if not group.Parent then body:Destroy();error("effect expired") end
		body.Name="DragonSkin";body.Anchored=true;body.CanCollide=false
		body.CanTouch=false;body.CanQuery=false;body.CastShadow=false;body.Material=Enum.Material.SmoothPlastic
		body.CFrame=CFrame.new(center);body.Parent=group
		group.Destroying:Once(function() mesh:Destroy() end)
		result=function(tail:number,head:number,t:number)
			center=path(.5)
			body.CFrame=CFrame.new(center)
			sample(tail,head)
			for i,id in vertices do mesh:SetPosition(id,bodyPositions[i]) end
			for i,id in fins do mesh:SetPosition(id,finPositions[i]) end
			body.Transparency=.07+.93*t^8
		end
	end)
	if not ok and editable then (editable :: EditableMesh):Destroy() end
	return result
end
return Skin
