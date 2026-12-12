--!strict
local shared=game:GetService("ReplicatedStorage").Shared
local Trees=require(shared.ForestTrees)
local plan=require(shared.Game.MapSceneryPlan)
local origin=require(shared.Config.MapConfig).Origin+Vector3.yAxis
local V=Vector3.new
local rock,slate,moss,bark,red,water=0x555865,0x383943,0x598451,0x634537,0xAD4030,0x76D9D2
local function build(root:Folder)
	local function part(name:string,cf:CFrame,size:Vector3,color:number,material:Enum.Material,solid:boolean?,shape:Enum.PartType?)
		local p=Instance.new("Part")
		p.Name=name;p.Anchored=true;p.CanCollide=solid==true;p.CanTouch=false;p.CanQuery=p.CanCollide
		p.Size=size;p.CFrame=cf+origin;p.Color=Color3.fromHex(string.format("%06x",color))
		p.Material=material;p.Shape=shape or Enum.PartType.Block;p.CastShadow=solid==true;p.Parent=root
		return p
	end
	local function stone(cf:CFrame,size:Vector3,c:number,solid:boolean?)
		return part("Ridge",cf,size,c,Enum.Material.Slate,solid,Enum.PartType.Ball)
	end
	for _,sign in {1,-1} do
		local function at(x:number,y:number,z:number)
			return CFrame.new(x*sign,y,z*sign)*CFrame.Angles(0,if sign==1 then 0 else math.pi,0)
		end
		-- Raised pass with two walkable approaches on the outer edge. Flat boss floor.
		local c=at(-109,0,-275)
		for _,dir in {-1,1} do
			local flank=c*CFrame.new(dir*41,0,0)
			for j=0,4 do
				local h=18+j%3*7
				stone(flank*CFrame.new(dir*(j-2)*8,h*.28,-21-j%2*3),V(19,h,16),if j%2==0 then rock else slate,true)
			end
			-- Natural arch with clearance for players and ground summons.
			part("Arch",flank*CFrame.new(0,16,-1),V(16,6,41),rock,Enum.Material.Rock,true)
			stone(flank*CFrame.new(0,5,17),V(16,23,11),slate,true)
			stone(flank*CFrame.new(0,18,-3),V(21,6,38),if sign==1 then moss else rock)
		end
		-- River-fed cascade and plunge pool behind each den.
		stone(c*CFrame.new(0,9,-29),V(58,43,20),slate,true)
		for j=-2,2 do
			local fall=part("Falls",c*CFrame.new(j*3,12,-18+j%2)*CFrame.Angles(-.14,0,0),V(3.1,25+j%2,1.4),if j%2==0 then 0xB8EBEB else water,Enum.Material.Glass)
			fall.Transparency=.28
			stone(c*CFrame.new(j*4,.7,-15),V(7,2,5),0xD0F5EE)
		end
		part("Pool",c*CFrame.new(0,.15,-12),V(33,.3,16),0x488593,Enum.Material.Glass,false,Enum.PartType.Ball)
		-- A climbable cedar terrace on the side trail, away from camp leashes and lanes.
		local hill=at(-212,0,-144)
		part("Terrace",hill*CFrame.new(0,4,0),V(31,8,28),rock,Enum.Material.Rock,true)
		part("Turf",hill*CFrame.new(0,8,0),V(31,.3,28),if sign==1 then moss else slate,Enum.Material.Grass,true)
		for _,dir in {-1,1} do
			local ramp=hill*CFrame.new(0,3.12,dir*26)*CFrame.Angles(dir*math.atan(8/24),0,0)
			part("Slope",ramp,V(29,1.8,25.5),rock,Enum.Material.Slate,true)
			for j=-4,4 do
				part("Step",ramp*CFrame.new(0,.93,j*2.7),V(15,.1,2.4),0x938068,Enum.Material.Slate)
			end
			stone(hill*CFrame.new(20*dir,2,0),V(14,13,33),rock,true)
		end
		-- Vermilion sanctuary gates frame the approach without narrowing its centre.
		for _,x in {-8,8} do
			part("Pillar",hill*CFrame.new(x,14,0),V(1.1,12,1.1),red,Enum.Material.Wood,true)
			part("Shoe",hill*CFrame.new(x,9,0),V(1.6,2,1.6),slate,Enum.Material.Slate)
		end
		for i,y in {17,20,21} do
			part("Lintel",hill*CFrame.new(0,y,0),V(18+3*i,1,1.7),if i==3 then slate else red,Enum.Material.Wood)
		end
		for i=1,5 do
			local a=(i-3)*.32
			part("Prayer",hill*CFrame.new(a*9,16+math.abs(a),0)*CFrame.Angles(0,0,a),V(.65,1.8,.12),0xF7E6BB,Enum.Material.Fabric)
		end
		-- Bamboo and dark mineral spires follow the banks, independently of collision.
		for i=1,12 do
			local x,z=-264+(i*23)%197,252+(i*13)%35
			local h=10+i%8
			for j=1,2 do
				local stem=at(x+j*1.6,h*.5,z+j%2*2)*CFrame.Angles(.11*j,0,.13-j*.08)
				part("Reed",stem,V(.64,h,.64),if sign==1 then 0x81934D else bark,Enum.Material.Wood)
				part("Tuft",stem*CFrame.new(0,h*.46,0),V(5,4,5),if sign==1 then 0x486C42 else 0x683747,Enum.Material.Grass,false,Enum.PartType.Ball)
			end
		end
	end
	-- Faceted sandstone ribs guide movement around the clearings. Test every
	-- segment against the lane, trail and camp envelopes before adding collision.
	for i,edge in {
		{-245,-113,-153,-165},{-246,-31,-192,-44},{-144,-72,-101,-86},
		{-53,-130,-16,-171},{-233,141,-223,170},{-158,57,-94,56},
		{-123,167,-79,147},{-108,253,-158,248},{-258,-191,-282,-284},
		{-242,187,-285,270},{-233,-247,-320,-197},{-224,247,-320,205}
	} do
		local a,b=V(edge[1],0,edge[2]),V(edge[3],0,edge[4])
		local steps=math.ceil((a-b).Magnitude/9)
		for j=0,steps do
			local p=a:Lerp(b,j/steps)
			local open=true
			for _,route in plan.Routes do if plan.Distance(p.X,p.Z,route)<26 then open=false end end
			for _,path in plan.Paths do if plan.Distance(p.X,p.Z,path)<16 then open=false end end
			for _,camp in plan.Camps do if (p.X-camp[1])^2+(p.Z-camp[2])^2<32^2 then open=false end end
			if not open then continue end
			for _,dir in {-1,1} do
				local h=9+(i*19+j*5)%9
				local cf=CFrame.new(p*dir)*CFrame.Angles(0,math.rad(i*27+j*13),0)
				part("Spur",cf*CFrame.new(0,h*.46,0),V(11,h,10),if dir==1 then 0x696759 else rock,Enum.Material.Slate,true)
				part("Ledge",cf*CFrame.new(0,h*.96,0),V(11.5,1.4,10.6),if dir==1 then moss else slate,Enum.Material.Rock)
			end
		end
	end
	for i,q in plan.Brush do
		local c=CFrame.new(q[1],0,q[2])
		for j=0,10 do
			local a=j*2.4;local r=math.sqrt(j)*2.45
			local cf=c*CFrame.new(math.sin(a)*r,1.9,math.cos(a)*r)*CFrame.Angles(0,a,.28)
			Trees.crown(root,"Brush",cf+origin,V(8,7+j%3,7),if j%3==0 then Color3.fromRGB(136,169,76) elseif q[1]<0 then Color3.fromRGB(61,106,55) else Color3.fromRGB(67,88,72))
			local leaf=root:FindFirstChild("Brush") :: MeshPart
			leaf.Name="Brush"..i.."_"..j
			leaf:SetAttribute("Bush",i)
		end
	end
	for i,q in plan.Seals do
		local c=CFrame.new(q[1],.26,q[2])*CFrame.Angles(0,0,math.pi/2)
		part("SealBase",c,V(.38,17,17),slate,Enum.Material.Slate,false,Enum.PartType.Cylinder)
		part("Scroll"..i,c*CFrame.new(.22,0,0),V(.12,15,15),water,Enum.Material.Neon,false,Enum.PartType.Cylinder)
		part("SealFace",c*CFrame.new(.32,0,0),V(.13,13,13),rock,Enum.Material.Slate,false,Enum.PartType.Cylinder)
		for j=0,2 do
			part("Tomoe",c*CFrame.Angles(j*2.094,0,0)*CFrame.new(.46,3,0),V(.16,3,1.6),water,Enum.Material.Neon,false,Enum.PartType.Cylinder)
		end
	end
end
return build
