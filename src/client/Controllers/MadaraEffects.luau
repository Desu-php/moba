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
	elseif id=="FlameShot" or id=="Magatama" or id=="Wave" then
		local p=piece(folder,if id=="Wave" then Vector3.new(16,1.5,3) else Vector3.new(2.2,2.2,3.5),a,if id=="FlameShot" then Color3.fromRGB(255,125,45) else blue,Enum.Material.Neon)
		p.Shape=Enum.PartType.Ball
		if id=="FlameShot" then local fire=Instance.new("Fire");fire.Size=4;fire.Heat=2;fire.Parent=p end
		update=function(age:number,t:number) local pos=a:Lerp(b,t);p.CFrame=CFrame.lookAt(pos,pos+(b-a).Unit)*CFrame.Angles(0,0,if id=="Magatama" then age*12 else 0) end
	else
		local p=piece(folder,Vector3.one*2,b,Color3.fromRGB(111,76,143),Enum.Material.ForceField);p.Shape=Enum.PartType.Ball
		update=function(_:number,t:number) p.Size=if id=="Bind" then Vector3.new(4,6,4) else Vector3.one*(4+60*t);p.Transparency=.35+.65*t end
	end
	local connection=Run.PreRender:Connect(function()
		local age=math.max(0,workspace:GetServerTimeNow()-m.at)
		if age>=m.duration or not m.character.Parent or m.character:GetAttribute("LifeId")~=m.life then folder:Destroy();return end
		update(age,math.clamp(age/m.duration,0,1))
	end)
	folder.Destroying:Once(function() connection:Disconnect() end)
end
return FX
