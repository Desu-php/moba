--!strict
local Audio=require(script.Parent.NagatoAudio)
local Run=game:GetService("RunService")
local Debris=game:GetService("Debris")
local V={}
local Definitions=require(game.ReplicatedStorage.Shared.Abilities.NagatoDefinitions)
local Sculpt=require(script.Parent.NagatoSculpt)
local stone:BasePart?=nil
local function rockTemplate():BasePart
	if stone then return stone end
	local s=Sculpt.surface()
	Sculpt.tube(s,{{-.19,-.55,.10,.35,.49},{.04,-.29,.04,.86,.65},{-.08,.17,-.06,.93,.79},{.19,.46,.11,.61,.48},{.18,.53,.24,.19,.30}},Color3.new(1,1,1),7)
	local cache=Instance.new("Folder");Sculpt.bake(s,cache)
	local found=cache:FindFirstChildWhichIsA("MeshPart")
	local p:BasePart=if found then found else Instance.new("CornerWedgePart")
	p.Parent=nil;cache:Destroy();stone=p;return p
end
local function rocks(group:Folder,n:number):{BasePart}
	local result={}
	local prototype=rockTemplate()
	for i=1,n do local p=prototype:Clone();p.Name="BrokenStone";p.Material=Enum.Material.Slate
		p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.Parent=group;result[i]=p end
	return result
end
local ink=Color3.fromRGB(21,16,28)
local lilac=Color3.fromRGB(190,155,236)
local white=Color3.fromRGB(241,235,251)
local rust=Color3.fromRGB(161,91,65)
local dust=Color3.fromRGB(155,136,113)
local cyan=Color3.fromRGB(142,222,220)
local up=Vector3.yAxis
local tau=math.pi*2
local function rigPart(group:Folder,name:string,color:Color3,shape:Enum.PartType):Part
	local p=Instance.new("Part");p.Name=name;p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false
	p.CastShadow=false;p.Material=Enum.Material.Neon;p.Shape=shape;p.Color=color;p.Parent=group;return p
end
local function line(p:BasePart,a:Vector3,b:Vector3,width:number)
	local length=(a-b).Magnitude
	if length<.01 then p.Transparency=1;return end
	p.Size=Vector3.new(width,width,length);p.CFrame=CFrame.lookAt((a+b)/2,b)
end
local function direction(a:number):Vector3 return Vector3.new(math.cos(a),0,math.sin(a)) end
local function scene(group:Folder,seconds:number,draw:(number,number)->())
	local stamp=os.clock()
	draw(0,0)
	local con:RBXScriptConnection?
	con=Run.PreRender:Connect(function()
		local age=os.clock()-stamp
		if not group.Parent or age>=seconds then if con then con:Disconnect() end;group:Destroy();return end
		draw(age,math.clamp(age/seconds,0,1))
	end)
	Debris:AddItem(group,seconds+.25)
end
local function parts(group:Folder,label:string,n:number,color:Color3,shape:Enum.PartType):{Part}
	local list={}
	for i=1,n do list[i]=rigPart(group,label,color,shape) end
	return list
end
local function ring(pieces:{Part},center:Vector3,r:number,width:number,alpha:number,phase:number)
	for i,p in pieces do
		local a=phase+i*tau/#pieces
		line(p,center+direction(a)*r,center+direction(a+tau/#pieces)*r,width)
		p.Transparency=alpha
	end
end
local function position(model:Model?,body:string,fallback:Vector3):Vector3
	local p=if model then model:FindFirstChild(body) else nil
	return if p and p:IsA("BasePart") then p.Position else fallback
end
local function stoneColor(i:number):Color3 return if i%3==0 then Color3.fromRGB(89,72,66) elseif i%3==1 then Color3.fromRGB(113,94,77) else Color3.fromRGB(69,59,61) end
local function ripple(group:Folder,m:any)
	local big=m.id=="GreatShinra";local strong=big or m.id=="StrongShinra"
	local center:Vector3=m.position-(if m.id=="ChibakuImpact" then Vector3.zero else up*2.55)
	local n=if strong then 26 else 18
	local wave=parts(group,"PressureFront",n,white,Enum.PartType.Block)
	local streak=parts(group,"RadialDust",n,dust,Enum.PartType.Ball)
	local clods=rocks(group,n)
	local shell=rigPart(group,"AirLens",white,Enum.PartType.Ball);shell.Material=Enum.Material.ForceField
	for i,p in clods do p.Material=Enum.Material.Slate;p.Color=stoneColor(i) end
	scene(group,if big then 4 elseif strong then 1.2 else .72,function(age,t)
		local radius=math.max(.4,if big then Definitions.greatShinraReach(m.radius,t) else m.radius*(1-(1-t)^2))
		ring(wave,center+up*.35,radius,if big then .26 else .12,math.clamp(.53+t*.47,0,1),0)
		shell.Position=center;shell.Size=Vector3.new(2,.65,2)*radius;shell.Transparency=.87+.13*t
		for i,p in streak do
			local dir=direction(i*tau/n);local q=center+dir*radius
			local length=math.max(.25,math.min(radius*.33,11)*(1.2-t))
			p.Size=Vector3.new(.4+t,1+t,length);p.CFrame=CFrame.lookAt(q+up*.8,q+dir+up*.8);p.Transparency=.4+.6*t
			local rock=clods[i];local scale=(if big then 1.1 else .48)*(1+i%3*.44)
			rock.Size=Vector3.new(scale,scale*.58,scale*1.4)
			rock.CFrame=CFrame.new(center+dir*radius*(.70+(i%4)*.065)+up*(.35+math.sin(t*math.pi)*(2+i%4)))*CFrame.Angles(age*5,i+age*3,age)
			rock.Transparency=t^3
		end
	end)
end
local crustPrototype:MeshPart?=nil
local crustAttempted=false
local function crustTemplate():MeshPart?
	if crustAttempted then return crustPrototype end
	crustAttempted=true
	local data=require(script.Parent.NagatoCrustData)
	local corners:{Vector3}={}
	for i,c in data.corners do corners[i]=Vector3.new(c[1],c[2],c[3]) end
	local shell=Sculpt.surface()
	for i,polygon in data.plates do
		local axis=Vector3.zero
		for _,idx in polygon do axis+=corners[idx] end
		axis=axis.Unit
		local shade=Color3.fromRGB(122,102,85):Lerp(stoneColor(i),(i%6)*.09)
		local lift=1.0+.064*math.sin(i*4.1)
		local ridge=axis:Lerp(corners[polygon[1]],.31).Unit*(lift+.065)
		for j,id in polygon do
			local a,b=corners[id],corners[polygon[j%#polygon+1]]
			local lipA=a:Lerp(axis,.055).Unit*lift
			local lipB=b:Lerp(axis,.055).Unit*lift
			local innerA=a*.94;local innerB=b*.94
			local toe=lipA:Lerp(lipB,.26+.42*((i+j)%5)/4)
			local ledge=toe:Lerp(ridge,.28+.14*((i+j)%3))
			local raised=ledge+axis*(.014+.018*((i+2*j)%3))
			local light=shade:Lerp(Color3.fromRGB(175,151,120),.17*((i+j)%3))
			Sculpt.tri(shell,ridge,lipA,raised,shade)
			Sculpt.tri(shell,lipA,lipB,ledge,shade:Lerp(ink,.15))
			Sculpt.tri(shell,lipA,ledge,raised,shade:Lerp(ink,.42))
			Sculpt.tri(shell,raised,ledge,lipB,shade:Lerp(ink,.47))
			Sculpt.tri(shell,ridge,raised,lipB,light)
			Sculpt.tri(shell,lipA,innerA,innerB,shade:Lerp(ink,.62))
			Sculpt.tri(shell,lipA,innerB,lipB,shade:Lerp(ink,.42))
		end
	end
	-- The existing core and incoming rocks also form a complete native fallback.
	table.clear(shell.native)
	local cache=Instance.new("Folder");Sculpt.bake(shell,cache)
	local baked=cache:FindFirstChildWhichIsA("MeshPart")
	if baked then baked.Parent=nil;crustPrototype=baked end
	cache:Destroy()
	return crustPrototype
end
local function planet(group:Folder,m:any)
	local point:Vector3=m.position;local core=rigPart(group,"Singularity",ink,Enum.PartType.Ball);core.Material=Enum.Material.Slate
	local corona=rigPart(group,"EventHorizon",lilac,Enum.PartType.Ball);corona.Material=Enum.Material.ForceField
	local crust=crustTemplate()
	local shell=if crust then crust:Clone() else nil
	if shell then shell.Name="FracturedCrust";shell.Material=Enum.Material.Plastic;shell.Parent=group end
	local rubble=rocks(group,60)
	local soil=Color3.fromRGB(136,110,85)
	for i,p in rubble do p.Color=soil:Lerp(stoneColor(i),.19+(i%5)*.12) end
	scene(group,m.duration,function(age,t)
		local deadline=m.character:GetAttribute("ChibakuUntil")
		if age>.4 and typeof(deadline)~="number" then group:Destroy();return end
		if typeof(deadline)=="number" then age=math.clamp(workspace:GetServerTimeNow()-deadline+m.duration,0,m.duration);t=age/m.duration end
		local drop=math.clamp(age-8,0,1)
		local lift=math.clamp((age-.3)/2,0,1)
		local hand=position(m.character,"RightHand",point)
		local center=hand:Lerp(point+up*Definitions.ChibakuHeight,lift):Lerp(point,drop)
		local growth=math.clamp((age-2.3)/2.7,0,1)
		local size=.45+(25.9-.45)*growth
		core.Color=ink:Lerp(soil,math.clamp((t-.16)*3.9,0,1))
		core.Transparency=if age<.3 then 1 else 0;core.Size=Vector3.one*size;core.Position=center;corona.Size=Vector3.one*(size+1.2);corona.Position=center;corona.Transparency=.86+.14*math.min(1,t*3)
		if shell then
			shell.Size=Vector3.one*size*(.95+.13*growth);shell.CFrame=CFrame.new(center);shell.Transparency=1-growth
		end
		for i,p in rubble do
			local travel=math.clamp((age-2.3-(i%13)*.16)/2.6,0,1)
			local h=1-2*(i-.5)/#rubble;local a=i*2.39996
			local crust=Vector3.new(math.sqrt(1-h*h)*math.cos(a),h,math.sqrt(1-h*h)*math.sin(a))*size*.54
			local from=point+direction(a+travel*1.55)*m.radius*(.5+.45*(i%7)/6)
			local p0=from:Lerp(center+crust,travel)+up*(math.sin(math.pi*travel)*5)
			local coat=math.clamp((travel-.67)*3,0,1)
			local s=(1.42+(i%4)*.58)*(1+coat*growth)
			p.Size=Vector3.new(s*(1+.68*coat),s*(.70-.31*coat),s*(1.24+.48*coat))
			local normal=crust.Unit;local tangent=direction(a+math.pi/2)
			p.CFrame=CFrame.new(p0)*CFrame.Angles(a+age*1.2,a*.7+age,a*.5):Lerp(CFrame.fromMatrix(Vector3.zero,tangent,normal),coat)
			p.Transparency=if travel==0 then 1 elseif shell and i%4~=0 then math.clamp((travel-.88)/.12,0,1) else 0
		end
	end)
end
local function lizardMouth(model:Model):Vector3
	local rig=model:FindFirstChild("NagatoCreature")
	local jaw=if rig then rig:FindFirstChild("LizardJaw") else nil
	return if rig and rig:IsA("Model") and jaw and jaw:IsA("BasePart") then jaw.CFrame*Vector3.new(0,.15,-2*rig:GetScale()) else model:GetPivot()*Vector3.new(0,.9,-6.5)
end
local function current(group:Folder,m:any)
	local soul=m.id=="SoulExtraction";local tongue=m.id=="Tongue"
	local color=if tongue then Color3.fromRGB(203,107,129) elseif soul then Color3.fromRGB(214,224,225) elseif m.id=="BanshoTenin" then white else cyan
	local gravity=m.id=="BanshoTenin"
	local strands=parts(group,"Current",if tongue then 12 else 0,color,Enum.PartType.Block)
	local motes=parts(group,"TrailingChakra",if tongue or gravity or soul then 0 else 6,color,Enum.PartType.Ball)
	local ribbons:{Beam}={}
	if not tongue then
		local source=rigPart(group,"CurrentFrame",color,Enum.PartType.Block);source.Transparency=1;source.Size=Vector3.one*.1;source.Position=m.position
		for i=1,if gravity then 2 else 3 do
			local near=Instance.new("Attachment");near.Parent=source;local far=Instance.new("Attachment");far.Parent=source
			local ribbon=Instance.new("Beam");ribbon.Attachment0=near;ribbon.Attachment1=far;ribbon.FaceCamera=true;ribbon.Segments=12
			ribbon.Width0=if gravity then .036 else .09;ribbon.Width1=if gravity then .14 else .35
			ribbon.Color=ColorSequence.new(color);ribbon.LightEmission=if gravity then .12 else .48
			ribbon.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,.95),NumberSequenceKeypoint.new(.26,if gravity then .82 else .45),NumberSequenceKeypoint.new(.72,if gravity then .74 else .57),NumberSequenceKeypoint.new(1,1)})
			ribbon.Parent=source;ribbons[i]=ribbon
		end
	end
	local echoes:{[BasePart]:CFrame}={}
	if soul and m.victim then
		local victim:Model=m.victim
		local body=victim:FindFirstChild("HumanoidRootPart")
		if body and body:IsA("BasePart") then
			for _,limb in victim:GetChildren() do
				if limb:IsA("BasePart") and limb~=body and limb.Transparency<.95 and limb.Archivable then
					local ghost=limb:Clone()
					for _,child in ghost:GetChildren() do
						if child:IsA("SpecialMesh") then child.TextureId="" else child:Destroy() end
					end
					if ghost:IsA("MeshPart") then ghost.TextureID="" end
					ghost.Size=limb.Size*.72;ghost.Anchored=true;ghost.CanCollide=false;ghost.CanQuery=false;ghost.CanTouch=false
					ghost.Material=Enum.Material.SmoothPlastic;ghost.Color=Color3.fromRGB(201,215,216)
					ghost.CastShadow=false;ghost.Transparency=.55;ghost.Name="Soul_"..limb.Name
					echoes[ghost]=body.CFrame:ToObjectSpace(limb.CFrame);ghost.Parent=group
				end
			end
		end
	end
	local spirit=if soul and next(echoes)==nil then parts(group,"Spirit",6,Color3.fromRGB(215,226,230),Enum.PartType.Ball) else {}
	scene(group,if m.id=="BanshoTenin" then 1.1 else math.max(.4,m.duration),function(age,t)
		local a:Vector3=position(m.character,if tongue then "HumanoidRootPart" else "RightHand",m.position)
		if tongue and m.character then a=lizardMouth(m.character) end
		if age>.25 and (not m.character.Parent or (m.victim and not m.victim.Parent)) then group:Destroy();return end
		if m.id=="KyuinDrain" and age>.25 and m.character:GetAttribute("KyuinUntil")==0 then group:Destroy();return end
		if soul and age>.28 and (m.character:GetAttribute("SoulChannelUntil") or 0)<workspace:GetServerTimeNow() then group:Destroy();return end
		local target=position(m.victim,if soul then "Head" else "HumanoidRootPart",a)
		local reach=if tongue then math.min(1,t*12,(1-t)*15) else 1
		local b=a:Lerp(target,reach);local delta=b-a
		local side=if delta.Magnitude>.1 then delta.Unit:Cross(up) else Vector3.xAxis
		for i,ribbon in ribbons do
			local angle=i*tau/#ribbons+age*(if gravity then 2 else 3)
			local normal=side*math.cos(angle)+up*math.sin(angle)
			local near,far=ribbon.Attachment0,ribbon.Attachment1
			if near and far then
				near.WorldPosition=a+normal*.09;far.WorldPosition=b+normal*(if gravity then .82 else .36)
				near.WorldAxis=normal;far.WorldAxis=-normal
				ribbon.CurveSize0=math.min(1.35,delta.Magnitude*.14);ribbon.CurveSize1=ribbon.CurveSize0*.70
				ribbon.Enabled=delta.Magnitude>.4
			end
		end
		for i,p in strands do local k=(i-1)/#strands;local j=i/#strands
			local curve=if tongue then -.3 else 1.2
			local function arc(f:number):Vector3 return a:Lerp(b,f)+(side*math.sin(age*7+f*6)+up*curve)*math.sin(f*math.pi)*.65 end
			line(p,arc(k),arc(j),if tongue then .37 else .08);p.Transparency=if tongue then .04 else .73
		end
		for i,p in motes do
			local f=(i/#motes-age*1.2)%1;p.Size=Vector3.one*(if tongue then .42 else .16+(i%3)*.1)
			p.Position=a:Lerp(b,f)+side*math.sin(i+age*5)*math.sin(math.pi*f);p.Transparency=if tongue then 1 elseif gravity then .57 else .23
		end
		if soul then
			local center=b:Lerp(a,math.min(.78,t*.9))+up*(1+math.sin(age*3)*.25)
			local pull=a-b
			local flat=pull*Vector3.new(1,0,1)
			local tilt=math.rad(13+22*math.sin(t*math.pi))
			local pose=if flat.Magnitude>.05 then CFrame.lookAt(center,center+flat)*CFrame.Angles(-tilt,0,0) else CFrame.new(center)
			for limb,offset in echoes do
				local drag=math.max(0,-offset.Y)*.22
				limb.CFrame=pose*CFrame.new(offset.Position*.72+Vector3.zAxis*drag)*offset.Rotation
				limb.Transparency=.49+.15*(1-math.sin(math.pi*t))+.30*t^6
			end
			for i,p in spirit do p.Size=if i==1 then Vector3.one*.85 elseif i==2 then Vector3.new(.85,1.28,.48) else Vector3.new(.25,.9,.3)
				p.Position=center+(if i==1 then up elseif i==2 then Vector3.zero elseif i<=4 then side*(if i==3 then -.54 else .54) else -up*.94+side*(if i==5 then -.23 else .23))
				p.Transparency=.38+.09*math.sin(age*7)
			end
		end
	end)
end
local function summoningInk(group:Folder,m:any)
	local params=RaycastParams.new();params.RespectCanCollide=true
	local skip:{Instance}={group,m.character}
	local pets=workspace:FindFirstChild("HeroSummons");if pets then table.insert(skip,pets) end
	params.FilterDescendantsInstances=skip
	local floor=workspace:Raycast(m.position+up*2,-up*32,params)
	local base=if floor then floor.Position+up*.045 else m.position-up*2
	local paper=rigPart(group,"SummoningFormula",ink,Enum.PartType.Block)
	local diameter=math.max(4,m.radius*2)
	paper.Size=Vector3.new(diameter,.025,diameter);paper.Position=base;paper.Transparency=1
	local face=Instance.new("SurfaceGui");face.Face=Enum.NormalId.Top;face.CanvasSize=Vector2.new(512,512);face.LightInfluence=.85;face.Parent=paper
	local strokes=Instance.new("CanvasGroup");strokes.Size=UDim2.fromScale(1,1);strokes.BackgroundTransparency=1;strokes.Parent=face
	local function stroke(a:Vector2,b:Vector2,width:number)
		local d=b-a;local p=Instance.new("Frame");p.AnchorPoint=Vector2.new(.5,.5);p.BorderSizePixel=0;p.BackgroundColor3=ink
		p.Position=UDim2.fromScale((a.X+b.X)/2,(a.Y+b.Y)/2);p.Rotation=math.deg(math.atan2(d.Y,d.X))
		p.Size=UDim2.fromScale(d.Magnitude+.002,width);p.Parent=strokes
	end
	local function polar(a:number,r:number):Vector2 return Vector2.new(.5+math.cos(a)*r,.5+math.sin(a)*r) end
	for j=0,47 do
		local a=j*tau/48;local b=(j+1)*tau/48
		stroke(polar(a,.462),polar(b,.462),.006)
		if j%12~=0 then stroke(polar(a,.421),polar(b,.421),.003) end
	end
	for j=0,3 do
		local a=j*tau/4+.18
		stroke(polar(a,.085),polar(a+.06,.25),.018)
		stroke(polar(a+.06,.25),polar(a-.025,.405),.010)
		for k=0,3 do
			local r=.20+k*.049;local b=a+.19+(k%2)*.06
			stroke(polar(a+.03,r),polar(b,r+.034),.011)
			stroke(polar(b,r+.034),polar(b+.06,r+.006),.006)
			stroke(polar(a-.08,r+.022),polar(a-.24,r-.001),.007)
		end
		for k=0,3 do
			local b=a+.44+k*.18
			stroke(polar(b,.347),polar(b+.045,.389),.008)
			stroke(polar(b+.045,.389),polar(b+.082,.365),.004)
		end
	end
	scene(group,math.max(.85,m.duration),function(_,t)
		paper.Size=Vector3.new(diameter,.025,diameter)*math.min(1,.44+7*t)
		strokes.GroupTransparency=math.clamp((t-.66)/.34,0,1)
	end)
end
local function seal(group:Folder,m:any)
	local shield=m.id=="KyuinShield";local center:Vector3=m.position
	local inkSeal=m.id=="SummoningSeal" or m.id=="HoundDivision"
	local n=24;local outer=parts(group,"SealCircle",n,if shield then lilac else ink,Enum.PartType.Block)
	local marks=parts(group,"SealMark",24,if shield then white else ink,Enum.PartType.Block)
	local cloud=parts(group,"Smoke",12,if shield then lilac else dust,Enum.PartType.Ball)
	for _,p in cloud do p.Material=if shield then Enum.Material.ForceField else Enum.Material.SmoothPlastic end
	scene(group,math.max(.6,m.duration),function(age,t)
		if shield then
			if age>.2 and (not m.character.Parent or (m.character:GetAttribute("KyuinUntil") or 0)<=workspace:GetServerTimeNow()) then group:Destroy();return end
			center=position(m.character,"HumanoidRootPart",center)
		end
		local r=math.max(2,m.radius)*math.min(1,.12+t*12)
		if m.id=="ChakraAbsorbed" then r=math.max(.2,m.radius*(1-t)^2) end
		ring(outer,center-up*(if shield then 2.5 else 1.2),r,.13,math.clamp(t^6,0,1),age*.35)
		for i,p in marks do local a=i*tau/n+age*.35
			local reach=if inkSeal then .54+(i%4)*.09 else .72
			line(p,center+direction(a)*r*reach-up,center+direction(a+(if i%2==0 then .085 else -.035))*r*.95-up,if inkSeal then .10 else .17);p.Transparency=t^6
		end
		for i,p in cloud do
			local a=i*tau/12
			if shield then p.Size=Vector3.one*r*(if i==1 then 2 else .09);p.Position=if i==1 then center else center+direction(a+age)*r;p.Transparency=if i==1 then .83 else .34
			else p.Size=Vector3.one*(.8+2.6*t);p.Position=center+direction(a)*r*(.2+t)+up*(t*2);p.Transparency=.18+.82*t end
		end
	end)
end
-- Billowing dust follows the impact, while chakra absorption travels inward.
local function smoke(group:Folder,point:Vector3,color:Color3,count:number,spread:number)
	local root=rigPart(group,"SmokeSource",color,Enum.PartType.Ball)
	root.Size=Vector3.one*.15;root.Transparency=1;root.Position=point
	local emitter=Instance.new("ParticleEmitter");emitter.Texture="rbxasset://textures/particles/smoke_main.dds"
	emitter.Rate=0;emitter.Lifetime=NumberRange.new(.38,.78);emitter.Speed=NumberRange.new(spread*.52,spread)
	emitter.Drag=2;emitter.SpreadAngle=Vector2.new(88,88);emitter.Rotation=NumberRange.new(-180,180)
	emitter.RotSpeed=NumberRange.new(-48,48);emitter.Color=ColorSequence.new(color,color:Lerp(white,.38))
	emitter.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,.34),NumberSequenceKeypoint.new(.54,.51),NumberSequenceKeypoint.new(1,1)})
	emitter.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,.57),NumberSequenceKeypoint.new(.55,1.7),NumberSequenceKeypoint.new(1,2.65)})
	emitter.Parent=root;emitter:Emit(count)
end
local function conceal(group:Folder,m:any)
	local source=m.character:GetPivot()
	local target=position(m.victim,"HumanoidRootPart",source.Position)
	local skin=parts(group,"RefractedScales",12,Color3.fromRGB(150,163,124),Enum.PartType.Ball)
	local tongue=rigPart(group,"Tongue",Color3.fromRGB(160,87,108),Enum.PartType.Ball);tongue.Material=Enum.Material.SmoothPlastic
	scene(group,m.duration,function(age,t)
		local mouth=lizardMouth(m.character)
		if m.id=="Camouflage" then tongue.Transparency=1
		else
			local length=math.sin(t*math.pi);local tip=mouth:Lerp(target,length)
			line(tongue,mouth,tip,.32);tongue.Transparency=.15+t^4*.8
		end
		for i,p in skin do
			local a=i*tau/#skin;local r=(if m.id=="Emerge" then t else 1-t)*2.3
			p.Position=(if m.id=="Camouflage" then source.Position else mouth)+direction(a)*r+up*(math.sin(a*2+age*4)*.65)
			p.Size=Vector3.one*(.24+.25*math.sin(t*math.pi));p.Transparency=.35+t*.65
		end
	end)
end
local function rebirth(group:Folder,m:any)
	local origin:Vector3=m.kingMouth or (m.position+up*2)
	local souls=parts(group,"ReturningSoul",16,Color3.fromRGB(168,248,185),Enum.PartType.Ball)
	local tails=parts(group,"SoulTrail",16,Color3.fromRGB(102,198,153),Enum.PartType.Ball)
	scene(group,m.duration,function(_,t)
		for i,p in souls do
			local f=math.clamp((t-i%5*.065)*1.48,0,1);local a=i*2.4
			local function path(k:number):Vector3 return origin+direction(a+k*.5)*k*k*(9+i%5)+up*(k*9+math.sin(k*math.pi)*3) end
			p.Size=Vector3.one*(.40+.14*(i%3));p.Position=path(f)
			local tip=path(math.max(0,f-.095));line(tails[i],tip,p.Position,.13)
			p.Transparency=if f==0 then 1 else .16+.84*f^5;tails[i].Transparency=math.max(.41,p.Transparency)
		end
	end)
end
local function cannonArm(group:Folder,m:any)
	local metal=Color3.fromRGB(71,78,84);local edge=Color3.fromRGB(147,154,155)
	local barrels=parts(group,"AsuraBarrel",6,metal,Enum.PartType.Cylinder)
	local rims=parts(group,"MuzzleCollar",6,edge,Enum.PartType.Cylinder)
	local bores=parts(group,"Bore",6,ink,Enum.PartType.Cylinder)
	local hub=rigPart(group,"ArmHousing",metal,Enum.PartType.Cylinder)
	local glow=rigPart(group,"FocusedChakra",Color3.fromRGB(123,211,253),Enum.PartType.Ball)
	local arcs=parts(group,"ChargeArc",8,glow.Color,Enum.PartType.Block)
	for _,set in {barrels,rims,bores} do for _,p in set do p.Material=Enum.Material.Metal end end
	hub.Material=Enum.Material.Metal
	scene(group,m.duration,function(age,t)
		local hand=position(m.character,"RightHand",m.character:GetPivot().Position)
		local target:Vector3=m.position;local dir=target-hand
		local cf=if dir.Magnitude>.05 then CFrame.lookAt(hand,target) else m.character:GetPivot()
		local orient=CFrame.Angles(0,math.pi/2,0)
		local opening=math.min(1,t*4);hub.CFrame=cf*CFrame.new(0,0,-.19)*orient;hub.Size=Vector3.new(.88,1.03,1.03)
		for i,p in barrels do local a=i*tau/6+age*2;local x,y=math.cos(a)*.39,math.sin(a)*.39
			local length=.36+opening*1.08;local endZ=-.34-length
			p.Size=Vector3.new(length,.38,.38);p.CFrame=cf*CFrame.new(x,y,-.34-length/2)*orient
			rims[i].Size=Vector3.new(.17,.44,.44);rims[i].CFrame=cf*CFrame.new(x,y,endZ)*orient
			bores[i].Size=Vector3.new(.04,.27,.27);bores[i].CFrame=cf*CFrame.new(x,y,endZ-.09)*orient
		end
		local focus=cf:PointToWorldSpace(Vector3.new(0,0,-1.9))
		glow.Position=focus;glow.Size=Vector3.one*(.12+.64*t*t);glow.Transparency=.4-.32*t
		for i,p in arcs do local a=i*tau/#arcs+age*3
			local delta=cf.RightVector*math.cos(a)+cf.UpVector*math.sin(a)
			line(p,focus+delta*(.35+.8*(1-t)),focus+delta*.13,.042+.035*t);p.Transparency=.24+.2*math.sin(a)^2
		end
	end)
end
local function shot(group:Folder,m:any)
	local flight=m.id=="AsuraFlight";local cannon=m.id=="AsuraBeam";local bomb=m.id=="BirdBombDrop";local rod=m.id=="ReceiverFlight" or m.id=="ReceiverHit" or m.id=="ReceiverStance"
	local point:Vector3=m.position;local start=position(if bomb then m.victim else m.character,if bomb then "HumanoidRootPart" else "RightHand",point)
	local bolt=rigPart(group,"Core",if rod then ink else white,Enum.PartType.Block)
	local sheath=rigPart(group,"Corona",if rod then ink elseif bomb then Color3.fromRGB(142,165,86) else Color3.fromRGB(112,204,253),Enum.PartType.Ball)
	local sparks=parts(group,"Sparks",9,if cannon then cyan else dust,Enum.PartType.Block)
	if bomb then bolt.Shape=Enum.PartType.Ball;bolt.Material=Enum.Material.SmoothPlastic;bolt.Color=Color3.fromRGB(173,186,94);sheath.Material=Enum.Material.SmoothPlastic end
	if flight or m.id=="ReceiverFlight" then
		bolt.Position=start
		Audio.moving(m.id,bolt)
	end
	local burst=false
	scene(group,if bomb then m.duration+.46 else m.duration,function(age,t)
		if bomb then t=math.min(1,age/m.duration) end
		if flight then
			local pos=start:Lerp(point,t);line(bolt,start:Lerp(point,math.max(0,t-.05)),pos,.8);sheath.Transparency=1
		elseif cannon then
			line(bolt,start,point,math.max(.05,(1-t)*1.25));line(sheath,start,point,math.max(.1,(1-t)*2.6));sheath.Transparency=.5+t*.5
		elseif bomb then
			local pos=start:Lerp(point,math.min(1,t*t*1.5));bolt.Position=pos;bolt.Size=Vector3.new(.76,1.12,.77)
			sheath.Position=pos-up*.18;sheath.Size=Vector3.new(.78,.59,.78)
			if t>.80 then bolt.Transparency=1;sheath.Transparency=1;if not burst then burst=true;Audio.at("BirdBombDrop",point,group.Parent or workspace);smoke(group,point,dust,11,8) end end
		elseif rod then
			local endPt=if m.id=="ReceiverFlight" then start:Lerp(point,t) elseif m.id=="ReceiverStance" then position(m.character,"RightHand",point) else position(m.victim,"HumanoidRootPart",point)
			local d=point-start;local dir=if m.id=="ReceiverStance" then up elseif d.Magnitude>.1 then d.Unit else Vector3.zAxis
			local hand=m.character:FindFirstChild("RightHand")
			if m.id=="ReceiverStance" and hand and hand:IsA("BasePart") then dir=-hand.CFrame.UpVector end
			bolt.Shape=Enum.PartType.Cylinder;bolt.Size=Vector3.new(3.2,.16,.16);bolt.CFrame=CFrame.lookAt(endPt,endPt+dir,if math.abs(dir.Y)>.97 then Vector3.zAxis else up)*CFrame.Angles(0,math.pi/2,0)
			bolt.Material=Enum.Material.Metal;sheath.Transparency=1
		else
			local pos=position(m.character,"RightHand",point);bolt.Transparency=1;sheath.Position=pos;sheath.Size=Vector3.one*(.4+1.2*t)
		end
		for i,p in sparks do
			local dir=direction(i*tau/9)+up*(i%3-.5)
			if cannon or (bomb and t>.80) then line(p,point+dir*t*5,point+dir*(t*5+1),.13);p.Transparency=t
			elseif bomb then p.Transparency=1
			elseif not rod then local pos=sheath.Position;line(p,pos+dir*(2-t),pos+dir*(1-t),.09);p.Transparency=.2
			else p.Transparency=1 end
		end
	end)
end
local dragonHead:Folder?=nil
local function spectralHead():Folder
	if dragonHead then return dragonHead end
	local s=Sculpt.surface()
	local violet=Color3.fromRGB(139,96,169);local shadow=Color3.fromRGB(75,50,106);local glint=Color3.fromRGB(222,199,233)
	Sculpt.tube(s,{{0,.10,1.13,.43,.47},{0,.20,.42,.99,.89},{0,.38,-.33,.87,.65},{0,.20,-1.21,.66,.35},{0,.03,-1.96,.37,.20}},violet,12)
	Sculpt.tube(s,{{0,-.21,.39,.63,.34},{0,-.54,-.43,.73,.28},{0,-.65,-1.31,.54,.21},{0,-.57,-1.78,.30,.12}},violet,10)
	Sculpt.oval(s,0,-.29,-.63,1.16,.34,1.68,shadow)
	for _,side in {-1,1} do
		Sculpt.tube(s,{{side*.55,.65,-.14,.23},{side*.85,1.11,.45,.15},{side*1.14,1.37,1.08,.045},{side*1.21,1.49,1.37,.014}},shadow)
		Sculpt.tube(s,{{side*.74,.48,-.53,.12},{side*.90,.61,-.16,.12},{side*1.01,.72,.12,.035}},shadow)
		Sculpt.oval(s,side*.76,.37,-.72,.37,.20,.14,glint,side*.25,-side*.83)
		for j=0,3 do local z=-.69-j*.28
			Sculpt.tube(s,{{side*(.60-j*.055),.04,z,.093},{side*(.61-j*.055),-.11,z,.061},{side*(.60-j*.055),-.27,z-.055,.008}},glint,6)
		end
	end
	local folder=Instance.new("Folder");Sculpt.bake(s,folder);dragonHead=folder;return folder
end
-- A link exists only while that victim actually loses health. Reuse one wisp
-- for every pulse, and discard it as soon as the server drops the link.
local function soulWisps(spirit:Model,group:Folder)
	local wisps:{[ObjectValue]:{orb:Part,trail:Trail}}={}
	local previousPhase=0
	local function add(link:Instance)
		if link.Name~="Draining" or not link:IsA("ObjectValue") or wisps[link] then return end
		local orb=rigPart(group,"SoulWisp",white,Enum.PartType.Ball)
		orb.Transparency=1
		local a,b=Instance.new("Attachment"),Instance.new("Attachment")
		a.Position=up*.24;b.Position=-up*.24
		a.Parent=orb;b.Parent=orb
		local ribbon=Instance.new("Trail")
		ribbon.Attachment0=a;ribbon.Attachment1=b;ribbon.FaceCamera=true
		ribbon.Color=ColorSequence.new(cyan,lilac)
		ribbon.LightEmission=.8;ribbon.Lifetime=.22
		ribbon.Transparency=NumberSequence.new(.18,1)
		ribbon.WidthScale=NumberSequence.new(1,0)
		ribbon.Enabled=false;ribbon.Parent=orb
		wisps[link]={orb=orb,trail=ribbon}
	end
	spirit.ChildAdded:Connect(add)
	for _,child in spirit:GetChildren() do add(child) end
	return function(head:Vector3,age:number)
		local f=(age/Definitions.SpiritDragon.interval)%1
		local arc=math.sin(math.pi*f)
		local reset=f<previousPhase
		previousPhase=f
		for link,wisp in wisps do
			local orb,trail=wisp.orb,wisp.trail
			if not link.Parent then orb:Destroy();wisps[link]=nil;continue end
			local victim=link.Value
			local part=victim and victim:FindFirstChild("HumanoidRootPart")
			if not part or not part:IsA("BasePart") then
				orb.Transparency=1
				trail.Enabled=false
				continue
			end
			if reset or not trail.Enabled then trail:Clear() end
			trail.Enabled=true
			orb.Position=(part.Position+up):Lerp(head,f)+(up*2.8+direction(f*tau)*.75)*arc
			orb.Size=Vector3.one*(.12+.42*arc)
			orb.Transparency=1-arc
		end
	end
end

function V.dragon(spirit:Model,root:BasePart)
	local cast=spirit:GetAttribute("DragonStart") :: number
	local origin=spirit:GetAttribute("DragonOrigin") :: CFrame
	local duration=Definitions.SpiritDragon.duration
	local group=Instance.new("Folder");group.Name="DragonFlight";group.Parent=spirit
	local updateSouls=soulWisps(spirit,group)
	local start=origin.Position
	local function followMouth()
		local link=spirit:FindFirstChild("Statue")
		local statue=if link and link:IsA("ObjectValue") then link.Value else nil
		local rig=if statue then statue:FindFirstChild("NagatoCreature") else nil
		local node=if rig then rig:FindFirstChild("GedoHead") else nil
		if rig and rig:IsA("Model") and node and node:IsA("BasePart") then
			start=node.CFrame*(Vector3.new(0,.74,-1.93)*rig:GetScale())
		end
	end
	followMouth()
	local frame=rigPart(group,"SpiritSpine",lilac,Enum.PartType.Block);frame.Transparency=1;frame.Size=Vector3.one*.1;frame.Position=start
	local rails:{Attachment}={}
	for i=1,4 do local pin=Instance.new("Attachment");pin.Parent=frame;rails[i]=pin end
	for i=1,2 do
		local trail=Instance.new("Trail");trail.Name=if i==1 then "SpiritOutline" else "SpiritCurrent"
		trail.Attachment0=rails[i*2-1];trail.Attachment1=rails[i*2];trail.FaceCamera=true
		trail.Lifetime=1.58;trail.MinLength=.025;trail.LightEmission=.15
		trail.WidthScale=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.32,.86),NumberSequenceKeypoint.new(1,.05)})
		trail.Color=ColorSequence.new(if i==1 then Color3.fromRGB(114,72,148) else Color3.fromRGB(185,145,205),Color3.fromRGB(153,120,178))
		trail.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,if i==1 then .72 else .78),NumberSequenceKeypoint.new(.68,.84),NumberSequenceKeypoint.new(1,1)})
		trail.Parent=frame
	end
	local headParts:{[BasePart]:CFrame}={}
	local template=spectralHead()
	if not group.Parent then return end
	for _,p in template:GetChildren() do if p:IsA("BasePart") then
		local copy=p:Clone();copy.Name="SpectralFace";headParts[copy]=p.CFrame;copy.Parent=group
	end end
	-- A short spine follows the head around turns. Each segment retains its
	-- length when the spirit hovers instead of stretching back to the statue.
	local count=18
	local spinePoints:{Vector3}={}
	local heading=origin.LookVector
	for i=0,count do spinePoints[i]=start-heading*(count-i) end
	local elapsed=0
	local function path(f:number):Vector3
		local index=math.clamp(f,0,1)*count
		local i=math.min(count-1,math.floor(index))
		local p=spinePoints[i]:Lerp(spinePoints[i+1],index-i)
		local wave=f*7-elapsed*4.6
		local side=heading:Cross(up)
		return p+(up*(1.7+math.sin(wave)*.8)+side*math.cos(wave)*1.65)*math.sin(f*math.pi)
	end
	local skin=require(script.Parent.NagatoDragonSkin).create(group,path)
	if not group.Parent then return end
	local body=parts(group,"DragonBody",if skin then 0 else 22,Color3.fromRGB(132,87,159),Enum.PartType.Ball)
	for _,p in body do p.Material=Enum.Material.SmoothPlastic end
	local crest=parts(group,"DorsalFlame",if skin then 0 else 9,Color3.fromRGB(117,75,146),Enum.PartType.Ball)
	for _,p in crest do p.Material=Enum.Material.SmoothPlastic end
	local last=workspace:GetServerTimeNow()
	scene(group,math.max(.01,cast+duration-last),function()
		local now=workspace:GetServerTimeNow()
		local dt=math.clamp(now-last,0,.1);last=now
		elapsed=math.max(0,now-cast)
		local t=math.min(elapsed/duration,1)
		local emerge=math.min(1,elapsed/.65)
		if emerge<1 then followMouth() end
		local previous=spinePoints[count]
		local head=if (root.Position-previous).Magnitude>24 then root.Position else previous:Lerp(root.Position,1-math.exp(-dt*28))
		local drift=head-previous
		if drift.Magnitude>.01 then heading=heading:Lerp(drift.Unit,math.min(1,dt*9)) end
		spinePoints[count]=head
		for i=count-1,0,-1 do
			local joint=spinePoints[i+1]
			local back=spinePoints[i]-joint
			local goal=joint+(if back.Magnitude>.001 then back.Unit else -heading)
			spinePoints[i]=start:Lerp(head,i/count):Lerp(goal,emerge)
		end
		local advance,tail=1,math.clamp((t-.94)/.06,0,.99)
		local tangent=head-path(.988)
		updateSouls(head,elapsed)
		if skin then skin(tail,advance,t) end
		local function spine(k:number):Vector3 return path(tail+(advance-tail)*k) end
		for i,p in body do
			local k=i/#body;local a,b=spine((i-1)/#body),spine(k)
			local segment=b-a
			if segment.Magnitude<.015 then p.Transparency=1;continue end
			local width=(.14+1.68*math.sin(k*1.68)^.8)*(1-.18*k)
			p.Size=Vector3.new(width,width*.85,segment.Magnitude+width*.9)
			p.CFrame=CFrame.lookAt((a+b)/2,b);p.Transparency=.04+.96*t^9
		end
		for i,p in crest do
			local k=.21+i*.078;local a,b=spine(k),spine(k-.062)
			local lift=up*(.40+.57*k)
			local tip=b+lift*1.47;line(p,a+lift*.39,tip,.16+.17*k)
			p.Transparency=if advance-tail<.03 then 1 else .13+.87*t^8
		end
		local cf=if tangent.Magnitude>.005 then CFrame.lookAt(head,head+tangent) else CFrame.new(head)
		for part,offset in headParts do part.CFrame=cf*offset;part.Transparency=.20+.80*t^8 end
		local width=(1-t^8)*1.11
		frame.Position=head
		rails[1].Position=cf.RightVector*width;rails[2].Position=-cf.RightVector*width
		rails[3].Position=cf.RightVector*width*.42;rails[4].Position=-cf.RightVector*width*.42
	end)
end
local function sensoryRain(group:Folder,m:any)
	local params=RaycastParams.new();params.RespectCanCollide=true;params.FilterDescendantsInstances={group,m.character}
	local floor=workspace:Raycast(m.position+up*2,-up*28,params)
	local center=if floor then floor.Position else m.position-up*2.6
	local rain=parts(group,"RainStreak",112,Color3.fromRGB(170,196,207),Enum.PartType.Block)
	for _,p in rain do p.Material=Enum.Material.SmoothPlastic end
	local ripples=parts(group,"RainSplash",16,Color3.fromRGB(181,205,211),Enum.PartType.Cylinder)
	local own=game:GetService("Players").LocalPlayer.Character==m.character
	local signal=parts(group,"SensedRipple",if own then 18 else 0,lilac,Enum.PartType.Block)
	scene(group,m.duration,function(age,t)
		local fade=math.clamp((t-.91)*11,0,1)
		for i,p in rain do
			local phase=(age*(1.45+(i%4)*.13)+i*.618)%1
			local cycle=math.floor(age*(1.45+(i%4)*.13)+i*.618)
			local patch=if i%3==0 then m.radius else math.min(14,m.radius)
			local offset=direction(i*2.4+cycle*1.71)*math.sqrt(((i*37+cycle*23)%101)/101)*patch
			local point=center+offset+up*((1-phase)*16)+Vector3.xAxis*(1-phase)*2
			line(p,point,point+Vector3.new(.13,1.12+(i%3)*.27,0),.039)
			p.Transparency=math.min(1,.34+(i%3)*.11+fade)
		end
		for i,p in ripples do
			local f=(age*1.7+i*.381)%1;local a=i*2.4+math.floor(age*1.7+i*.381)*1.12
			p.CFrame=CFrame.new(center+direction(a)*m.radius*((i%9+1)/10)+up*.05)*CFrame.Angles(0,0,math.pi/2)
			p.Size=Vector3.new(.016,.11+f*.48,.11+f*.48);p.Transparency=.65+.35*math.max(f,fade)
		end
		if own then
			local last=(m.character:GetAttribute("RainSensedAt") or 0) :: number
			local since=math.clamp((workspace:GetServerTimeNow()-last)/.56,0,1)
			local base=position(m.character,"HumanoidRootPart",center)-up*2.48
			ring(signal,base,.65+since*1.95,.085,.28+.72*since,0)
		end
	end)
end
function V.play(group:Folder,m:any):boolean
	local id=m.id
	if id=="StrongShinra" or id=="GreatShinra" or id=="ShinraTensei" or id=="ChibakuImpact" then ripple(group,m)
	elseif id=="RainTiger" then sensoryRain(group,m)
	elseif id=="NagatoChibaku" then planet(group,m)
	elseif id=="BanshoTenin" or id=="SoulExtraction" or id=="KyuinDrain" or id=="Tongue" then current(group,m)
	elseif id=="NarakaJudge" then
		local start:Vector3=m.kingMouth or (m.position-m.character:GetPivot().LookVector*3.1+up*1.6)
		local fingers=parts(group,"ForkedTongue",22,Color3.fromRGB(165,99,120),Enum.PartType.Cylinder)
		for _,part in fingers do part.Material=Enum.Material.SmoothPlastic end
		local function cord(p:Part,a:Vector3,b:Vector3,width:number)
			local length=(b-a).Magnitude
			if length<.01 then return end
			p.Size=Vector3.new(length+.035,width,width);p.CFrame=CFrame.lookAt((a+b)/2,b)*CFrame.Angles(0,math.pi/2,0)
		end
		scene(group,m.duration,function(_,t)
			local target=position(m.victim,"Head",position(m.victim,"HumanoidRootPart",start))
			local reach=math.min(1,t*4,(1-t)*4)
			local tip=start:Lerp(target,reach)
			local horizontal=(target-start):Cross(up);local lateral=if horizontal.Magnitude>.01 then horizontal.Unit else Vector3.xAxis
			for sideIndex,side in {-1,1} do
				local first=1+(sideIndex-1)*11
				local palm=tip+lateral*side*.52*reach+up*.06*reach
				local base=start+lateral*side*.20
				local function curve(k:number):Vector3
					local bend=math.sin(k*math.pi)*reach
					return base:Lerp(palm,k)+lateral*side*(.94+.22*math.sin(t*8))*bend+up*(.52*math.sin(k*math.pi*2)-.08)*bend
				end
				for k=1,7 do cord(fingers[first+k-1],curve((k-1)/7),curve(k/7),.34-.13*k/7) end
				local knuckle=palm+up*.24*reach
				cord(fingers[first+7],palm,knuckle,.32)
				for j=-1,1 do
					local fingertip=knuckle-lateral*side*.37*reach+up*(j*.25-.09)*reach
					cord(fingers[first+9+j],knuckle+up*(j*.09*reach),fingertip,.12)
				end
			end
			for _,part in fingers do part.Transparency=if reach>.03 then .04 else 1 end
		end)
	elseif id=="RinneRebirth" then rebirth(group,m)
	elseif id=="HoundDivision" or id=="SummoningSeal" then smoke(group,m.position,Color3.fromRGB(175,171,165),if id=="HoundDivision" then 50 else 43,12);summoningInk(group,m)
	elseif id=="Camouflage" or id=="Emerge" or id=="Shelter" then conceal(group,m)
	elseif id=="Ascend" or id=="KyuinShield" or id=="ChakraAbsorbed" then seal(group,m)
	elseif id=="AsuraCharge" then cannonArm(group,m)
	elseif id=="AsuraFlight" or id=="AsuraBeam" or id=="ReceiverFlight" or id=="ReceiverHit" or id=="ReceiverStance" or id=="BirdBombDrop" then shot(group,m)
	elseif id=="CrabFoam" then
		local bubbles=parts(group,"Foam",19,Color3.fromRGB(222,236,224),Enum.PartType.Ball)
		local rig=m.character:FindFirstChild("NagatoCreature")
		local body=if rig then rig:FindFirstChild("Body") else nil
		local start=m.character:GetPivot()*Vector3.new(0,.31,-3)
		if rig and rig:IsA("Model") and body and body:IsA("BasePart") then
			start=body.CFrame*(Vector3.new(0,-.23,-2.24)*rig:GetScale())
		end
		for _,p in bubbles do p.Material=Enum.Material.Glass end
		scene(group,m.duration,function(_,t)
			local target=position(m.victim,"HumanoidRootPart",m.position)
			for i,p in bubbles do
				local f=math.clamp(t*1.7-i*.033,0,1);local r=.22+.12*(i%5)
				p.Size=Vector3.one*r*2;p.Position=start:Lerp(target,f)+direction(i*2.4)*math.sin(math.pi*f)*r+up*(math.sin(f*math.pi)*.72)
				p.Transparency=if f==0 then 1 else .18+.82*f^5
			end
		end)
	else return false end
	return true
end
return V
