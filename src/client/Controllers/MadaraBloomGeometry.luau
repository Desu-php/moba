--!strict
local Assets = game:GetService("AssetService")
local Geometry = {}
local tau = math.pi*2
local white = Color3.new(1,1,1)
type Shape = {points:{Vector3}, faces:{{number}}, colors:{Color3}, path:{Vector3}, widths:{number},
	center:Vector3, size:Vector3, mesh:MeshPart?}
local shapes:{[string]:Shape} = {}

local function shape():Shape
	return {points={},faces={},colors={},path={},widths={},center=Vector3.zero,size=Vector3.one,mesh=nil}
end
local function quad(s:Shape,a:number,b:number,c:number,d:number,tint:Color3)
	table.insert(s.faces,{a,b,c});table.insert(s.faces,{a,c,d})
	table.insert(s.colors,tint);table.insert(s.colors,tint)
end
local function wood(runner:boolean,twig:boolean?):Shape
	local s=shape()
	local segments,sides=18,10
	for j=0,segments do
		local t=j/segments
		local p=if runner then Vector3.new(4.2*math.sin(t*tau)+1.1*math.sin(t*tau*2),5*math.sin(t*math.pi)^1.4*(.7+.3*math.cos(t*tau*2)),20*t)
			elseif twig then Vector3.new(6*t*t-1.9*math.sin(t*tau),15*t-3*t^4,5*t^2)
			else Vector3.new(4*math.sin(t*tau-.35)+1.37,17*t,4*math.sin(t*math.pi)*math.sin(t*math.pi*.75))
		s.path[j+1]=p
		s.widths[j+1]=if runner then 2.45-1.38*t+.28*math.sin(t*tau*3) elseif twig then .07+1.7*(1-t)^.8 else 2.65*(1-.71*t)
	end
	for j,p in s.path do
		local forward=(s.path[math.min(#s.path,j+1)]-s.path[math.max(1,j-1)]).Unit
		local axis=if runner then Vector3.yAxis else Vector3.zAxis
		local right=forward:Cross(axis).Unit
		local up=right:Cross(forward).Unit
		for i=0,sides-1 do
			local a=i*tau/sides+j*.035
			local r=s.widths[j]*(1+.11*math.cos(i*math.pi))
			table.insert(s.points,p+(right*math.cos(a)+up*math.sin(a))*r)
			if j>1 then
				local k=(j-2)*sides+i+1
				local n=(j-2)*sides+(i+1)%sides+1
				local c=if i%3==0 then Color3.fromRGB(101,80,64) elseif i%3==1 then Color3.fromRGB(140,117,90) else Color3.fromRGB(125,102,79)
				quad(s,k,k+sides,n+sides,n,c)
			end
		end
	end
	return s
end
local function petal():Shape
	local s=shape()
	-- A folded blade with a raised central vein, cupped sides and a recurved pointed tip.
	for j=0,8 do
		local t=j/8
		local width=.055+math.sin(math.pi*t)^.82*1.46
		for i=-2,2 do
			local side=i*.5
			table.insert(s.points,Vector3.new(side*width,4.4*t,1.1*t*t+.52*math.sin(math.pi*t)*(1-math.abs(side))+.3*side*side))
			if j>0 and i> -2 then
				local k=#s.points
				local shade=if i==0 or i==1 then .98 else .76
				quad(s,k-6,k-5,k,k-1,Color3.new(shade,shade,shade))
			end
		end
	end
	return s
end
shapes.Stalk=wood(false);shapes.Twig=wood(false,true);shapes.Runner=wood(true);shapes.Petal=petal()
local function bake(s:Shape)
	local mesh=assert(Assets:CreateEditableMesh())
	local ok,result=pcall(function()
		local lo,hi=s.points[1],s.points[1]
		for _,p in s.points do lo=lo:Min(p);hi=hi:Max(p) end
		s.center,s.size=(hi+lo)*.5,hi-lo
		local ids:{number}={};local colors:{[Color3]:number}={}
		for i,p in s.points do ids[i]=mesh:AddVertex(p-s.center) end
		for i,f in s.faces do
			local tint=s.colors[i]
			local color=colors[tint] or mesh:AddColor(tint,1)
			colors[tint]=color
			local face=mesh:AddTriangle(ids[f[1]],ids[f[2]],ids[f[3]])
			mesh:SetFaceColors(face,{color,color,color})
		end
		local status,content=Assets:CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(status==Enum.CreateContentResult.Success and content)
		return Assets:CreateMeshPartAsync(content,{CollisionFidelity=Enum.CollisionFidelity.Box})
	end)
	mesh:Destroy()
	if ok then result.DoubleSided=true;s.mesh=result end
end
local started=false
function Geometry.preload()
	if started then return end
	started=true
	task.spawn(function()
		for _,s in {shapes.Stalk,shapes.Twig,shapes.Runner,shapes.Petal} do pcall(bake,s) end
	end)
end
local function part(parent:Instance,p:BasePart,name:string,color:Color3)
	p.Name=name;p.Color=color;p.Material=Enum.Material.SmoothPlastic
	p.Anchored=true;p.CanQuery=false;p.CanTouch=false;p.CanCollide=false;p.CastShadow=false;p.Parent=parent
end
function Geometry.draw(parent:Instance,name:string,color:Color3?):(CFrame,Vector3)->()
	local s=shapes[name]
	local mesh=s.mesh
	if mesh then
		local p=mesh:Clone();part(parent,p,name,color or white)
		if name~="Petal" then p.Material=Enum.Material.Wood end
		return function(frame,scale)
			p.Size=s.size*scale;p.CFrame=frame*CFrame.new(s.center*scale)
		end
	end
	-- Native primitives follow the same curve when editable mesh memory is unavailable.
	if name=="Petal" then
		local p=Instance.new("Part");p.Shape=Enum.PartType.Ball;part(parent,p,name,color or white)
		return function(frame,scale)
			p.Size=Vector3.new(2.7,4.4,.65)*scale;p.CFrame=frame*CFrame.new(Vector3.new(0,2.2,.55)*scale)*CFrame.Angles(.19,0,0)
		end
	end
	local sections:{Part}={}
	for i=1,#s.path-1,3 do
		local p=Instance.new("Part");p.Shape=Enum.PartType.Cylinder;part(parent,p,name,color or Color3.fromRGB(132,109,84))
		p.Material=Enum.Material.Wood;table.insert(sections,p)
	end
	return function(frame,scale)
		for j,p in sections do
			local i=(j-1)*3+1
			local a,b=s.path[i]*scale,s.path[i+3]*scale
			local radius=s.widths[i]*math.min(scale.X,scale.Y)
			p.Size=Vector3.new((b-a).Magnitude+radius*.4,radius*2,radius*2)
			p.CFrame=frame*CFrame.lookAt((a+b)*.5,b)*CFrame.Angles(0,math.pi/2,0)
		end
	end
end
return Geometry
