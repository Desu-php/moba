--!strict
-- Local, shared mesh templates. The same profiles also describe native shapes for devices
-- without an editable mesh budget. Neither path needs a published mesh or image.
local Assets=game:GetService("AssetService")
local profileFolder=script.Parent.Parent:WaitForChild("NagatoTubeProfiles")
local taperRatios={.03,.25,.5,.75,1}
local profiles:{PartOperation}={}
for i,ratio in taperRatios do
	profiles[i]=profileFolder:WaitForChild("Taper"..math.round(100*ratio)) :: PartOperation
end
local Sculpt={}
local tau=2*math.pi
local v=Vector3.new
export type Section={number}
export type Surface={points:{Vector3},faces:{{number}},colors:{Color3},native:{any}}
function Sculpt.surface():Surface
	return {points={},faces={},colors={},native={}}
end
local function face(s:Surface,a:number,b:number,c:number,color:Color3)
	table.insert(s.faces,{a,b,c});table.insert(s.colors,color)
end
local function loft(s:Surface,centers:{Vector3},widths:{Vector2},sides:number,color:Color3,preferred:Vector3)
	local first=#s.points+1
	local previous=preferred
	for i,center in centers do
		local along=(centers[math.min(i+1,#centers)]-centers[math.max(1,i-1)]).Unit
		local x=previous-along*previous:Dot(along)
		if x.Magnitude<.001 then
			local axis=if math.abs(along.Y)<.9 then Vector3.yAxis else Vector3.zAxis
			x=axis:Cross(along)
		end
		x=x.Unit;previous=x
		local y=along:Cross(x);local w=widths[i]
		for j=0,sides-1 do
			local angle=j*tau/sides
			table.insert(s.points,center+x*(math.cos(angle)*w.X)+y*(math.sin(angle)*w.Y))
		end
	end
	for i=0,#centers-2 do for j=0,sides-1 do
		local a=first+i*sides+j;local b=first+i*sides+(j+1)%sides
		face(s,a,b,a+sides,color);face(s,b,b+sides,a+sides,color)
	end end
	local last=first+(#centers-1)*sides
	for j=1,sides-2 do face(s,first,first+j+1,first+j,color);face(s,last,last+j,last+j+1,color) end
end
function Sculpt.tube(s:Surface,sections:{Section},color:Color3,sides:number?)
	local centers:{Vector3}={};local widths:{Vector2}={}
	for _,r in sections do table.insert(centers,v(r[1],r[2],r[3]));table.insert(widths,Vector2.new(r[4],r[5] or r[4])) end
	if #centers>=3 then
		local curve:{Vector3}={};local radii:{Vector2}={}
		for i=1,#centers-1 do
			local a,b=centers[i],centers[i+1]
			local before,after=centers[math.max(1,i-1)],centers[math.min(#centers,i+2)]
			table.insert(curve,a);table.insert(radii,widths[i])
			for _,t in {.33,.67} do
				local k=t*t;local q=k*t
				table.insert(curve,a*(2*q-3*k+1)+b*(-2*q+3*k)+(b-before)*(.5*(q-2*k+t))+(after-a)*(.5*(q-k)))
				table.insert(radii,widths[i]:Lerp(widths[i+1],t*t*(3-2*t)))
			end
		end
		table.insert(curve,centers[#centers]);table.insert(radii,widths[#widths])
		loft(s,curve,radii,sides or 9,color,Vector3.xAxis)
	else loft(s,centers,widths,sides or 9,color,Vector3.xAxis) end
	table.insert(s.native,{kind="Tube",centers=centers,widths=widths,color=color})
end
function Sculpt.oval(s:Surface,x:number,y:number,z:number,w:number,h:number,d:number,color:Color3,roll:number?,yaw:number?)
	local cf=CFrame.new(x,y,z)*CFrame.Angles(0,yaw or 0,roll or 0)
	local centers:{Vector3}={};local widths:{Vector2}={}
	for i=0,8 do
		local a=i*math.pi/8
		table.insert(centers,cf*v(0,0,-math.cos(a)*d/2))
		local k=math.max(.005,math.sin(a));table.insert(widths,Vector2.new(w/2*k,h/2*k))
	end
	loft(s,centers,widths,12,color,cf.RightVector)
	table.insert(s.native,{kind="Oval",cf=cf,size=v(w,h,d),color=color})
end
function Sculpt.tri(s:Surface,a:Vector3,b:Vector3,c:Vector3,color:Color3)
	local i=#s.points+1;table.insert(s.points,a);table.insert(s.points,b);table.insert(s.points,c)
	face(s,i,i+1,i+2,color)
	table.insert(s.points,c);table.insert(s.points,b);table.insert(s.points,a);face(s,i+3,i+4,i+5,color)
	table.insert(s.native,{kind="Triangle",a=a,b=b,c=c,color=color})
end
-- Clip concentric circular iris bands at the upper and lower lids.
function Sculpt.eye(s:Surface,frame:CFrame,width:number,ink:Color3,iris:Color3,lid:number?)
	local half=width*.62
	-- Project onto nearby face triangles so the far eye stays behind the skull in profile.
	local localPoints:{Vector3}={}
	for i,point in s.points do localPoints[i]=frame:PointToObjectSpace(point) end
	local skin:{{Vector3}}={}
	for _,f in s.faces do
		local a,b,c=localPoints[f[1]],localPoints[f[2]],localPoints[f[3]]
		if math.min(a.X,b.X,c.X)<half*1.2 and math.max(a.X,b.X,c.X)>-half*1.2
			and math.min(a.Y,b.Y,c.Y)<half*.71 and math.max(a.Y,b.Y,c.Y)>-half*.71 then
			table.insert(skin,{a,b,c})
		end
	end
	local function depth(x:number,y:number):number
		local nearest=math.huge
		for _,triangle in skin do
			local a,b,c=triangle[1],triangle[2],triangle[3]
			local ab,ac=b-a,c-a
			local det=ab.X*ac.Y-ab.Y*ac.X
			if math.abs(det)<1e-6 then continue end
			local dx,dy=x-a.X,y-a.Y
			local u=(dx*ac.Y-dy*ac.X)/det
			local w=(ab.X*dy-ab.Y*dx)/det
			if u>=-.001 and w>=-.001 and u+w<=1.001 then nearest=math.min(nearest,a.Z+u*ab.Z+w*ac.Z) end
		end
		return if nearest<math.huge then nearest else .16
	end
	local function boundary(a:number):number
		local x=math.abs(math.cos(a))
		local height=if lid and math.sin(a)>0 then lid else .57
		local y=math.abs(math.sin(a)) / height
		return 2/(y+math.sqrt(y*y+4*x*x))
	end
	local steps=32
	local initial=#s.points+1
	local levels={.02,.15,.31,.38,.55,.62,.81,.88,1.36,1.45}
	for row,radius in levels do
		for i=0,steps-1 do
			local a=i*tau/steps
			local limit=boundary(a)
			local distance=if row==#levels then limit*1.12 else math.min(radius,limit)
			local px=distance*math.cos(a)
			local py=distance*math.sin(a)
			table.insert(s.points,frame*v(px*half,py*half,depth(px*half,py*half)-.012-.024*(1-distance*distance)))
		end
	end
	for row=1,#levels-1 do
		local col=if row==1 or row==3 or row==5 or row==7 or row==9 then ink else iris
		for j=0,steps-1 do
			local a=initial+(row-1)*steps+j
			local b=initial+(row-1)*steps+(j+1)%steps
			face(s,a,b,a+steps,col);face(s,b,b+steps,a+steps,col)
		end
	end
	local center=#s.points+1;table.insert(s.points,frame*v(0,0,depth(0,0)-.037))
	for j=0,steps-1 do face(s,center,initial+(j+1)%steps,initial+j,ink) end
	for j,scale in {1.14,1,.76,.62,.43,.29,.13} do
		table.insert(s.native,{kind="Oval",cf=frame*CFrame.new(0,0,depth(0,0)-.02-j*.008),size=v(width*scale,width*scale*(if lid then .42 else .60),.045),color=if j%2==1 then ink else iris})
	end
end
local function append(parent:Folder,p:BasePart,cf:CFrame,color:Color3)
	p.CFrame=cf;p.Color=color;p.Anchored=true;p.CanCollide=false;p.CanQuery=false;p.CanTouch=false;p.Material=Enum.Material.SmoothPlastic;p.Parent=parent
end
local function triangle(parent:Folder,a:Vector3,b:Vector3,c:Vector3,color:Color3)
	local ab,ac,bc=b-a,c-a,c-b
	if ab.Magnitude>ac.Magnitude and ab.Magnitude>bc.Magnitude then a,c=c,a elseif ac.Magnitude>bc.Magnitude then a,b=b,a end
	ab,ac,bc=b-a,c-a,c-b
	local normal=ac:Cross(ab);if normal.Magnitude<.0001 then return end
	local right=normal.Unit;local back=bc.Unit;local up=bc:Cross(right).Unit
	for _,item in {{ab,(a+b)/2,right,back},{ac,(a+c)/2,-right,-back}} do
		local p=Instance.new("WedgePart");p.Size=v(.025,math.max(.01,math.abs(ab:Dot(up))),math.max(.01,math.abs(item[1]:Dot(back))))
		append(parent,p,CFrame.fromMatrix(item[2],item[3],up,item[4]),color)
	end
end
local function ellipsoid(size:Vector3):Part
	local part=Instance.new("Part");part.Size=size
	local mesh=Instance.new("SpecialMesh");mesh.MeshType=Enum.MeshType.Sphere;mesh.Parent=part
	return part
end
-- The packaged solids are capped, twelve-sided frusta. Their wide end is local -Y.
-- They can be cloned even when the client cannot allocate any editable meshes.
local function nativeTube(parent:Folder,centers:{Vector3},widths:{Vector2},color:Color3)
	local right=Vector3.xAxis
	for i=2,#centers do
		local a,b=centers[i-1],centers[i]
		local length=(b-a).Magnitude
		if length<.001 then continue end
		local along=(b-a)/length
		right-=along*right:Dot(along)
		if right.Magnitude<.001 then
			local axis=if math.abs(along.Y)<.9 then Vector3.yAxis else Vector3.zAxis
			right=axis:Cross(along)
		end
		right=right.Unit
		local wide,narrow=widths[i-1],widths[i]
		local axis=along
		if narrow.X*narrow.Y>wide.X*wide.Y then
			wide,narrow=narrow,wide
			axis=-along
		end
		local ratio=math.sqrt(narrow.X*narrow.Y/(wide.X*wide.Y))
		local closest=1
		for j=2,#taperRatios do
			if math.abs(taperRatios[j]-ratio)<math.abs(taperRatios[closest]-ratio) then closest=j end
		end
		local part=profiles[closest]:Clone()
		-- Extend only interior ends to close the seams where successive axes bend.
		local overlap=math.min(length*.18,math.min(wide.X,wide.Y)*.45)
		local start=a-along*(if i>2 then overlap else 0)
		local finish=b+along*(if i<#centers then overlap else 0)
		part.Size=v(wide.X*2,(finish-start).Magnitude,wide.Y*2)
		append(parent,part,CFrame.fromMatrix((start+finish)/2,right,axis,right:Cross(axis)),color)
	end
end
function Sculpt.native(s:Surface,parent:Folder)
	for _,item in s.native do
		if item.kind=="Triangle" then triangle(parent,item.a,item.b,item.c,item.color)
		elseif item.kind=="Oval" then
			local p=ellipsoid(item.size);append(parent,p,item.cf,item.color)
		else
			nativeTube(parent,item.centers,item.widths,item.color)
		end
	end
end
local meshAvailable=true
local lastBake:BindableEvent?=nil
function Sculpt.bake(s:Surface,parent:Folder)
	if #s.points==0 then return end
	if not meshAvailable then Sculpt.native(s,parent);return end
	-- Conversion yields. Keep only one editable surface alive across simultaneous summons.
	local previous=lastBake
	local turn=Instance.new("BindableEvent")
	lastBake=turn
	if previous then previous.Event:Wait() end
	local mesh:EditableMesh?=nil
	local ok,reason=pcall(function()
		assert(meshAvailable,"disabled")
		local em=Assets:CreateEditableMesh();assert(em,"mesh budget");mesh=em
		local low,high=s.points[1],s.points[1]
		for _,p in s.points do low=low:Min(p);high=high:Max(p) end
		local center=(low+high)*.5
		local vertices,normals,sums={},{},{} :: {Vector3}
		for i,p in s.points do vertices[i]=em:AddVertex(p-center);sums[i]=Vector3.zero end
		for _,f in s.faces do
			local n=(s.points[f[2]]-s.points[f[1]]):Cross(s.points[f[3]]-s.points[f[1]])
			for _,i in f do sums[i]+=n end
		end
		for i,n in sums do normals[i]=em:AddNormal(if n.Magnitude>.00001 then n.Unit else Vector3.yAxis) end
		local palette:{[Color3]:number}={}
		local function pigment(color:Color3,p:Vector3):number
			local organic=color.R>.25 and color.R<.80 and color.B<color.R*.93
			if organic then
				local grain=math.noise(p.X*1.4,p.Y*.75,p.Z*.83)
				local bands=math.sin(p.Y*4.5+p.Z*1.75+grain*4)
				local t=math.round((grain*.28+math.max(0,bands-.46)*.20)*24)/24
				color=if t<0 then color:Lerp(Color3.fromRGB(52,43,48),-t) else color:Lerp(Color3.fromRGB(218,202,164),t)
			end
			local col=palette[color]
			if not col then col=em:AddColor(color,1);palette[color]=col end
			return col
		end
		for i,f in s.faces do
			local idx=em:AddTriangle(vertices[f[1]],vertices[f[2]],vertices[f[3]])
			local color=s.colors[i]
			em:SetFaceColors(idx,{pigment(color,s.points[f[1]]),pigment(color,s.points[f[2]]),pigment(color,s.points[f[3]])});em:SetFaceNormals(idx,{normals[f[1]],normals[f[2]],normals[f[3]]})
		end
		local result,content=Assets:CreateDataModelContentAsync(Content.fromObject(em))
		assert(result==Enum.CreateContentResult.Success and content,"static geometry conversion")
		local part=Assets:CreateMeshPartAsync(content,{CollisionFidelity=Enum.CollisionFidelity.Box})
		em:Destroy();mesh=nil
		part.Name="Sculpt";part.Size=(high-low):Max(v(.02,.02,.02));append(parent,part,CFrame.new(center),Color3.new(1,1,1))
	end)
	if mesh then (mesh :: EditableMesh):Destroy() end
	if lastBake==turn then lastBake=nil end
	turn:Fire()
	task.defer(function() turn:Destroy() end)
	if not ok then
		if string.find(string.lower(tostring(reason)),"permission") then meshAvailable=false end
		Sculpt.native(s,parent)
	end
end
return Sculpt
