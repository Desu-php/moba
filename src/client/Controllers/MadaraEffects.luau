--!strict
local Debris=game:GetService("Debris")
local Run=game:GetService("RunService")
local Katon=require(script.Parent.KatonEffects)
local Wood=require(script.Parent.ObitoWoodVisual)
local Bloom=require(script.Parent.MadaraBloom)
local Views=require(script.Parent.NpcViews)
local Visibility=require(script.Parent.KamuiVisibility)
local FX={}
local beadsInFlight: {[Model]: {[string]: Folder}} = {}
local function piece(parent:Folder,size:Vector3,position:Vector3,color:Color3,material:Enum.Material):Part
	local p=Instance.new("Part")
	p.Anchored=true;p.CanQuery=false;p.CanTouch=false;p.CanCollide=false;p.CastShadow=false
	p.Size=size;p.Color=color;p.Material=material;p.Position=position;p.Parent=parent
	return p
end
function FX.play(m:any)
	-- Yasaka shares the server's end event with fire projectiles.
	if m.id=="FireEnd" and m.token then
		local shots=beadsInFlight[m.character]
		if shots and shots[m.token] then shots[m.token]:Destroy();return end
	end
	if Katon.message(m,workspace) then return end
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
	local blue=Color3.fromRGB(88,154,255)
	local update:(number,number)->()
	if id=="Meteor" then
		local rock=piece(folder,Vector3.one*24,a,Color3.fromRGB(72,55,49),Enum.Material.Slate);rock.Shape=Enum.PartType.Ball
		local fire=Instance.new("Fire");fire.Size=22;fire.Heat=13;fire.Parent=rock
		local warning=piece(folder,Vector3.new(.14,150,150),b+Vector3.yAxis*.18,Color3.fromRGB(211,106,65),Enum.Material.Neon)
		warning.Shape=Enum.PartType.Cylinder;warning.Transparency=.88;warning.CFrame*=CFrame.Angles(0,0,math.pi/2)
		update=function(age:number,t:number) rock.CFrame=CFrame.new(a:Lerp(b,t*t))*CFrame.Angles(age*.8,age*.6,0) end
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
		if m.token then
			local shots=beadsInFlight[m.character] or {}
			beadsInFlight[m.character]=shots
			shots[m.token]=folder
			folder.Destroying:Once(function()
				if shots[m.token]==folder then shots[m.token]=nil end
				if not next(shots) then beadsInFlight[m.character]=nil end
			end)
		end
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
