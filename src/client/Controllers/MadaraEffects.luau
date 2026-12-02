--!strict
local Debris=game:GetService("Debris")
local Run=game:GetService("RunService")
local Flame=require(script.Parent.StormFire)
local Wood=require(script.Parent.ObitoWoodVisual)
local FX={}
local function piece(parent:Folder,size:Vector3,position:Vector3,color:Color3,material:Enum.Material):Part
	local p=Instance.new("Part")
	p.Anchored=true;p.CanQuery=false;p.CanTouch=false;p.CanCollide=false;p.CastShadow=false
	p.Size=size;p.Color=color;p.Material=material;p.Position=position;p.Parent=parent
	return p
end
function FX.play(m:any)
	local camera=workspace.CurrentCamera
	if not camera or not m.character or not m.character.Parent then return end
	local a:Vector3=m.origin
	local b:Vector3=m.position
	if math.min((camera.CFrame.Position-a).Magnitude,(camera.CFrame.Position-b).Magnitude)>420 then return end
	local id=m.id
	if id=="Roots" then
		Wood.play({id="ObitoWoodSpikes",character=m.character,origin=a,position=b,at=m.at,duration=m.duration});return
	end
	local folder=Instance.new("Folder");folder.Name="Madara"..id;folder.Parent=workspace
	Debris:AddItem(folder,m.duration+.1)
	local blue=Color3.fromRGB(88,154,255)
	if id=="Tree" or id=="Flower" then
		local trunk=piece(folder,Vector3.new(2,9,2),b+Vector3.yAxis*4.4,Color3.fromRGB(94,66,46),Enum.Material.Wood)
		trunk.CFrame*=CFrame.Angles(.13,0,-.15)
		for i=1,3 do
			local angle=i*2.4+b.X
			local crown=piece(folder,Vector3.new(6.2,4,5),b+Vector3.new(math.cos(angle)*2,7+i*.6,math.sin(angle)*2),Color3.fromRGB(68,102+i*8,64),Enum.Material.Grass)
			crown.Shape=Enum.PartType.Ball
		end
		if id=="Flower" then
			for i=1,5 do local t=i*2*math.pi/5
				local petal=piece(folder,Vector3.new(2,1.4,2),b+Vector3.new(math.cos(t)*1.2,10,math.sin(t)*1.2),Color3.fromRGB(205,127,127),Enum.Material.SmoothPlastic)
				petal.Shape=Enum.PartType.Ball
			end
		end
		return
	end
	if id=="Ash" or id=="BurningTree" then
		local p=piece(folder,Vector3.one,b,Color3.new(),Enum.Material.SmoothPlastic);p.Transparency=1
		if id=="Ash" then local smoke=Instance.new("Smoke");smoke.Size=30;smoke.Opacity=.8;smoke.Color=Color3.fromRGB(67,61,59);smoke.Parent=p
		else local fire=Instance.new("Fire");fire.Size=12;fire.Heat=9;fire.Parent=p end
		return
	end
	local update:(number,number)->()
	if id=="FireBreath" then
		local fire=Flame.attach(folder,a)
		update=function(age:number) Flame.update(fire,a+Vector3.yAxis,a,(b-a).Unit,age) end
	elseif id=="Meteor" then
		local rock=piece(folder,Vector3.one*24,a,Color3.fromRGB(72,55,49),Enum.Material.Slate);rock.Shape=Enum.PartType.Ball
		local fire=Instance.new("Fire");fire.Size=22;fire.Heat=13;fire.Parent=rock
		local warning=piece(folder,Vector3.new(.14,150,150),b+Vector3.yAxis*.18,Color3.fromRGB(211,106,65),Enum.Material.Neon)
		warning.Shape=Enum.PartType.Cylinder;warning.Transparency=.88;warning.CFrame*=CFrame.Angles(0,0,math.pi/2)
		update=function(age:number,t:number) rock.CFrame=CFrame.new(a:Lerp(b,t*t))*CFrame.Angles(age*.8,age*.6,0) end
	elseif id=="FlameShot" then
		local p=piece(folder,Vector3.new(2.2,2.2,3.5),a,Color3.fromRGB(255,125,45),Enum.Material.Neon)
		p.Shape=Enum.PartType.Ball
		local fire=Instance.new("Fire");fire.Size=4;fire.Heat=2;fire.Parent=p
		update=function(_:number,t:number) local pos=a:Lerp(b,t);p.CFrame=CFrame.lookAt(pos,pos+(b-a).Unit) end
	elseif id=="Wave" or id=="FanReturn" then
		local wind=id=="FanReturn"
		local strips={}
		for i=-3,3 do
			local p=piece(folder,Vector3.new(if wind then 1.35 else 2.45,.14,.65),a,
				if wind then Color3.fromRGB(222,239,225) else blue,Enum.Material.Neon)
			table.insert(strips,p)
		end
		update=function(_:number,t:number)
			local frame=CFrame.lookAlong(a:Lerp(b,t),(b-a).Unit)
			for i,p in strips do
				local k=i-4
				p.CFrame=frame*CFrame.new(k*(if wind then 1.2 else 2.2),.18*k,k*k*.21)*CFrame.Angles(0,-k*.17,0)
				p.Transparency=.1+.8*t
			end
		end
	elseif id=="Magatama" then
		local beads={}
		for i=1,3 do
			local head=piece(folder,Vector3.new(.9,.9,.45),a,blue,Enum.Material.Neon)
			head.Shape=Enum.PartType.Ball
			local tail=piece(folder,Vector3.new(.36,.75,.24),a,Color3.fromRGB(185,225,255),Enum.Material.Neon)
			tail.Shape=Enum.PartType.Ball
			table.insert(beads,{head,tail})
		end
		update=function(age:number,t:number)
			local frame=CFrame.lookAlong(a:Lerp(b,t),(b-a).Unit)*CFrame.Angles(0,0,age*10)
			for i,pair in beads do
				local arc=frame*CFrame.Angles(0,0,i*math.pi*2/3)*CFrame.new(0,1,0)
				pair[1].CFrame=arc;pair[2].CFrame=arc*CFrame.new(.45,-.15,0)*CFrame.Angles(0,0,.85)
			end
		end
	elseif id=="Bind" or id=="Limbo" then
		local rig=m.character:FindFirstChild("HeroAppearance")
		local root=m.character:FindFirstChild("HumanoidRootPart")
		if not rig or not root then folder:Destroy();return end
		local shadows:{{part:BasePart,pose:CFrame,index:number}}={}
		for _,bone in rig:GetChildren() do
			if not bone:IsA("BasePart") then continue end
			local surface=bone:FindFirstChildWhichIsA("MeshPart")
			local pose=root.CFrame:ToObjectSpace(if surface then surface.CFrame else bone.CFrame)
			for i=1,if id=="Bind" then 1 else 3 do
				local part:BasePart
				if surface then
					part=surface:Clone()
					part:ClearAllChildren()
				else
					local limb=Instance.new("Part")
					limb.Shape=Enum.PartType.Ball
					limb.Size=bone.Size
					part=limb
				end
				part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false
				part.LocalTransparencyModifier=0;part.Transparency=.54;part.CastShadow=false
				part.Color=Color3.fromRGB(90,100,120)
				part.Parent=folder
				table.insert(shadows,{part=part,pose=pose,index=i})
			end
		end
		update=function(_:number,t:number)
			local target=if m.victim and m.victim.Parent then m.victim:GetPivot().Position else b
			for _,shadow in shadows do
				local angle=shadow.index*2*math.pi/3
				local offset=Vector3.new(math.cos(angle),0,math.sin(angle))*(if id=="Bind" then 1.8 else 1+9*(1-t))
				shadow.part.CFrame=CFrame.lookAt(target+offset,target)*shadow.pose
				shadow.part.Transparency=.48+.49*t^4
			end
		end
	else folder:Destroy();return end
	local connection=Run.PreRender:Connect(function()
		local age=math.max(0,workspace:GetServerTimeNow()-m.at)
		if age>=m.duration or not m.character.Parent or m.character:GetAttribute("LifeId")~=m.life then folder:Destroy();return end
		update(age,math.clamp(age/m.duration,0,1))
	end)
	folder.Destroying:Once(function() connection:Disconnect() end)
end
return FX
