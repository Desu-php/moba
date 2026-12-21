--!strict
local Debris=game:GetService("Debris")
local Run=game:GetService("RunService")
local Flame=require(script.Parent.StormFire)
local K=require(game.ReplicatedStorage.Shared.Abilities.MadaraKaton)
local activeFire:{[Model]:{[string]:Folder}}={}
local Wood=require(script.Parent.ObitoWoodVisual)
local Bloom=require(script.Parent.MadaraBloom)
local Views=require(script.Parent.NpcViews)
local Visibility=require(script.Parent.KamuiVisibility)
local FX={}
local function piece(parent:Folder,size:Vector3,position:Vector3,color:Color3,material:Enum.Material):Part
	local p=Instance.new("Part")
	p.Anchored=true;p.CanQuery=false;p.CanTouch=false;p.CanCollide=false;p.CastShadow=false
	p.Size=size;p.Color=color;p.Material=material;p.Position=position;p.Parent=parent
	return p
end
function FX.play(m:any)
	if m.id=="FireEnd" then
		local shots=activeFire[m.character]
		local effect=if shots then shots[m.token] else nil
		if effect then effect:Destroy() end
		return
	end
	if not m.character or not m.character.Parent then return end
	local id=m.id
	-- Retain the server deadlines even if the camera is scouting elsewhere.
	if id=="Tree" or id=="Flower" or id=="BurningTree" then Bloom.play(m);return end
	local camera=workspace.CurrentCamera
	if not camera then return end
	local a:Vector3=m.origin
	local b:Vector3=m.position
	if math.min((camera.Focus.Position-a).Magnitude,(camera.Focus.Position-b).Magnitude)>420 then return end
	if id=="Roots" then
		Wood.play({id="ObitoWoodSpikes",character=m.character,origin=a,position=b,at=m.at,duration=m.duration});return
	end
	local folder=Instance.new("Folder");folder.Name="Madara"..id;folder.Parent=workspace
	Debris:AddItem(folder,math.max(.1,m.at+m.duration-workspace:GetServerTimeNow()+.1))
	if m.token then
		local shots=activeFire[m.character] or {}
		activeFire[m.character]=shots
		shots[m.token]=folder
		folder.Destroying:Once(function()
			shots[m.token]=nil
			if next(shots)==nil then activeFire[m.character]=nil end
		end)
	end
	local blue=Color3.fromRGB(88,154,255)
	local update:(number,number)->()
	if id=="Ash" then
		local p=piece(folder,Vector3.one,a,Color3.new(),Enum.Material.SmoothPlastic);p.Transparency=1
		local smoke=Instance.new("Smoke");smoke.Opacity=.8;smoke.RiseVelocity=1;smoke.Color=Color3.fromRGB(67,61,59);smoke.Parent=p
		update=function(age:number)
			smoke.Size=2*K.ashRadius(math.floor(age/K.Tick))/16
		end
	elseif id=="FireLine" or id=="FireFront" then
		local front=id=="FireFront"
		local dir=(b-a).Unit
		local side=dir:Cross(Vector3.yAxis)
		local flames={}
		for index=1,if front then 4 else 3 do flames[index]=Flame.attachZone(folder,a) end
		update=function(age:number)
			local tick=math.max(1,math.floor(age/K.Tick))
			for index,flame in flames do
				local forward,lateral,radius=K.zone(front,tick,index)
				Flame.updateZone(flame,a+(dir*forward+side*lateral)/16,radius/16,age,index)
			end
		end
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
		local rig=Views.get(m.character)
		local costume=rig:FindFirstChild("HeroAppearance")
		local root=rig:FindFirstChild("HumanoidRootPart")
		local function concealed():boolean
			return Visibility.hidden(m.character) or (m.victim~=nil and m.victim.Parent~=nil and Visibility.hidden(m.victim))
		end
		if not costume or not root or not root:IsA("BasePart") or concealed() then folder:Destroy();return end
		local base=root.CFrame
		local count=if id=="Bind" then 1 else 4
		local frames:{CFrame}={}
		local shadows:{{source:BasePart,part:BasePart,pose:CFrame,index:number}}={}
		-- Freeze one pose. Reuse only actual R15 limbs and the large costume
		-- shapes. Never multiply armor hardware, eye details or the avatar.
		local function project(bone:BasePart)
			if not bone.Archivable or bone.Transparency>=1 or bone.LocalTransparencyModifier>=1 then return end
			local pose=base:ToObjectSpace(bone.CFrame)
			for i=1,count do
				local part=Views.fragment(bone)
				part.Transparency=1
				part.Color=Color3.fromRGB(90,100,120)
				part.Parent=folder
				table.insert(shadows,{source=bone,part=part,pose=pose,index=i})
			end
		end
		for _,bone in rig:GetChildren() do
			if bone:IsA("BasePart") and bone~=root and not bone:GetAttribute("HeroCosmetic") then project(bone) end
		end
		for _,detail in costume:GetChildren() do
			if detail:IsA("BasePart") and detail:GetAttribute("ShadowSilhouette") then project(detail) end
		end
		if #shadows==0 then folder:Destroy();return end
		Views.afterimage(folder,function()
			local age=math.max(0,workspace:GetServerTimeNow()-m.at)
			if not folder.Parent or age>=m.duration or not m.character.Parent or m.character:GetAttribute("LifeId")~=m.life or concealed() then
				for _,shadow in shadows do Views.releaseFragment(shadow.source,shadow.part) end
				return false
			end
			local t=math.clamp(age/m.duration,0,1)
			local target=if m.victim and m.victim.Parent then m.victim:GetPivot().Position else a:Lerp(b,t)
			local radius=if id=="Bind" then 1.8 else 1+9*(1-t)
			local alpha=.48+.49*t^4
			for i=1,count do
				local angle=i*math.pi/2
				local offset=Vector3.new(math.cos(angle),0,math.sin(angle))*radius
				frames[i]=CFrame.lookAt(target+offset,target)
			end
			for _,shadow in shadows do
				shadow.part.CFrame=frames[shadow.index]*shadow.pose
				shadow.part.Transparency=alpha
			end
			return true
		end)
		return
	else folder:Destroy();return end
	local connection=Run.PreRender:Connect(function()
		local age=math.max(0,workspace:GetServerTimeNow()-m.at)
		if age>=m.duration or not m.character.Parent or m.character:GetAttribute("LifeId")~=m.life then folder:Destroy();return end
		update(age,math.clamp(age/m.duration,0,1))
	end)
	folder.Destroying:Once(function() connection:Disconnect() end)
end
return FX
