--!strict
local Run=game:GetService("RunService")
local S=require(script.Parent.NagatoSculpt)
local Art=require(script.Parent.NagatoCreatureArt)
local Definitions=require(game.ReplicatedStorage.Shared.Abilities.NagatoDefinitions)
local StatueContact=Definitions.StatueContact
local View={}
type Bone={name:string,parent:string,at:Vector3,surface:S.Surface}
local templates:{[string]:Model}={}
local building:{[string]:BindableEvent}={}
local function pivot(name:string,cf:CFrame):Part
	local p=Instance.new("Part");p.Name=name;p.Size=Vector3.one*.1;p.Transparency=1;p.CFrame=cf
	p.CanCollide=false;p.CanQuery=false;p.CanTouch=false;p.Massless=true;return p
end
-- Budget devices draw a separate solid for each tube section. Retain the
-- silhouette and the eyes but collapse fine ridges and rows of tiny teeth.
local function simplifyNative(surface:S.Surface,statue:boolean)
	local coarse={}
	for _,shape in surface.native do
		if shape.kind=="Tube" then
			local widths=shape.widths
			local radius=math.max(widths[1].X,widths[1].Y)
			local count=#widths
			if radius<.10 and count>=3 then continue end
			if statue and count==2 and radius<.13 then continue end
			if statue and count==4 and radius<.9 then
				-- Keep the bend in fingers, ribs and branches.
				local bend=if radius<.4 then 2 else 3
				shape.centers={shape.centers[1],shape.centers[bend],shape.centers[4]}
				shape.widths={widths[1],widths[bend],widths[4]}
			elseif count==3 and radius<.39 then
				shape.centers={shape.centers[1],shape.centers[3]}
				shape.widths={widths[1],widths[3]}
			elseif count>=20 then
				local centers,sections={},{}
				for i=1,count,3 do
					table.insert(centers,shape.centers[i])
					table.insert(sections,widths[i])
				end
				shape.centers,shape.widths=centers,sections
			end
		end
		table.insert(coarse,shape)
	end
	surface.native=coarse
end
local function template(key:string):Model
	if templates[key] then return templates[key] end
	if building[key] then building[key].Event:Wait();return templates[key] end
	local done=Instance.new("BindableEvent");building[key]=done
	local visual=Instance.new("Model");visual.Name="NagatoCreature"
	local base=pivot("Root",CFrame.identity);base.Parent=visual;visual.PrimaryPart=base
	local bones:{Bone}={};local nodes:{[string]:BasePart}={Root=base}
	Art.draw(key,function(name,parent,at)
		local geo=S.surface();table.insert(bones,{name=name,parent=parent,at=at,surface=geo});return geo
	end)
	for _,b in bones do
		local mount=nodes[b.parent];local offset=CFrame.new(b.at)
		local node=pivot(b.name,mount.CFrame*offset);node.Parent=visual;nodes[b.name]=node
		local joint=Instance.new("Motor6D");joint.Name=b.name;joint.Part0=mount;joint.Part1=node;joint.C0=offset;joint.Parent=node
		local parts=Instance.new("Folder");parts.Name="Surface";parts.Parent=node
		local statue=key=="RinneStatue" or key=="WalkingStatue"
		simplifyNative(b.surface,statue)
		S.bake(b.surface,parts)
		for _,part in parts:GetChildren() do if part:IsA("BasePart") then
			part.Material=Enum.Material.Plastic
			local cf=part.CFrame;part.Anchored=false;part.Massless=true;part.CFrame=node.CFrame*cf
			if statue and part:IsA("Part") then
				part.TopSurface=Enum.SurfaceType.Smooth
				part.BottomSurface=Enum.SurfaceType.Smooth
			end
			local weld=Instance.new("Weld");weld.Part0=node;weld.Part1=part;weld.C0=cf;weld.Parent=part
		end end
	end
	templates[key]=visual;building[key]=nil;done:Fire();task.defer(function() done:Destroy() end)
	return visual
end
-- The combat roots have different heights. Offset the scaled rig at its soles,
-- including the short split dogs. The server hull and navigation stay unchanged.
type Profile={scale:number,sole:number,height:number,rate:number}
local profiles:{[string]:Profile}={
	RinneRhino={scale=1.48,sole=2.50,height=2.6,rate=11},
	RinneOx={scale=1.42,sole=2.50,height=2.6,rate=10},
	RinnePanda={scale=1.56,sole=3.24,height=3.2,rate=0},
	RinneCrab={scale=1.35,sole=1.79,height=1.8,rate=13},
	RinneCentipede={scale=1.34,sole=1.49,height=1.55,rate=11},
	RinneBird={scale=1.32,sole=0,height=0,rate=4},
	WarBird={scale=1.55,sole=0,height=0,rate=3},
	RinneHound={scale=1.53,sole=2.49,height=2.7,rate=12},
	SplitHound={scale=.84,sole=2.49,height=2.7*.62,rate=16},
	RinneChameleon={scale=1.39,sole=1.65,height=1.65,rate=8},
	RinneStatue={scale=1.68,sole=6.86,height=7,rate=0},
	WalkingStatue={scale=1.68,sole=6.86,height=7,rate=0},
}
local sin,cos=math.sin,math.cos
local function smooth(t:number):number
	t=math.clamp(t,0,1)
	return t*t*(3-2*t)
end

-- Solve a two-link limb in body space. Both arm segments point down in bind
-- pose. A pole behind the shoulder keeps the elbows out of the rib cage.
local function limb(direction:Vector3):CFrame
	local up=-direction.Unit
	local back=Vector3.xAxis:Cross(up).Unit
	return CFrame.fromMatrix(Vector3.zero,up:Cross(back),up,back)
end

local function armPose(chest:CFrame,d:number,lift:number,hit:number,release:number,reach:number)
	local shoulder=chest*Vector3.new(d*2.63,5.63,-.27)
	local depth=math.clamp(reach-1.72,3.45,5.78)
	local wrist=Vector3.new(d*(4.35-2.59*hit+.40*lift),-5.848+3.89*lift+1.06*release,
		-3.27-(depth-3.27)*hit-.84*lift)
	local line=wrist-shoulder
	local aim=line.Unit
	local pole=Vector3.new(d*.54,0,1)
	local bend=(pole-aim*aim:Dot(pole)).Unit
	local a,b=4.56,4.94
	local distance=math.min(line.Magnitude,a+b-.001)
	local along=(a*a-b*b+distance*distance)/(2*distance)
	local elbow=aim*along+bend*math.sqrt(math.max(0,a*a-along*along))
	local upper=limb(elbow)
	local lower=limb(aim*distance-elbow)
	local palm=CFrame.Angles(-.42*lift-.21*release,d*(.075+.046*hit),-d*(.19*lift+.08*release))
	return chest.Rotation:ToObjectSpace(upper),upper:ToObjectSpace(lower),lower:ToObjectSpace(palm)
end

local strideRadius=1.85
-- One half-cycle plants the sole, the other brings it back over the ground.
-- Solve both links from the ankle so crouching for a strike keeps feet level.
local function legPose(phase:number,weight:number,rise:number):(CFrame,CFrame,CFrame)
	local cycle=(phase/math.pi)%2
	local swing=math.max(0,cycle-1)
	local z=strideRadius*weight*(if cycle<=1 then 2*cycle-1 else 1-2*smooth(swing))
	local drop=2.98+rise-.91*weight*sin(math.pi*swing)^2
	local bend=math.acos(math.clamp(math.sqrt(drop*drop+z*z)/5.6,0,1))
	local hip=math.atan2(-z,drop)+bend
	return CFrame.Angles(hip,0,0),CFrame.Angles(-2*bend,0,0),CFrame.Angles(2*bend-hip,0,0)
end

local function statuePose(joints:{Motor6D},t:number,age:number,cast:number,profile:Profile,range:number?,speed:number,phase:number)
	local size=profile.scale
	local breath=sin(t*.48)
	local roar=smooth(cast/.13)*smooth((1.92-cast)/.52)
	local reach=(range or 12)/size
	-- Wrists plant at contact. The chest follows through above them. Lift
	-- the fingers clear before spreading the hands on the way back.
	local wind=age/StatueContact
	local after=age-StatueContact
	local lift=smooth(wind/.56)*smooth((1-wind)/.44)
	local hit=smooth((wind-.51)/.49)*smooth((.84-after)/.53)
	local release=smooth((after-.19)/.24)*smooth((.91-after)/.35)
	local weight=smooth((wind-.40)/.71)*smooth((.81-after)/.63)
	local recoil=smooth(after/.086)*smooth((.31-after)/.224)
	local lean=-.31*weight+.094*lift-.048*recoil+.052*roar+.014*breath
	local chest=CFrame.new(0,-3.4-.42*weight-.21*recoil+.052*breath,0)*CFrame.Angles(lean,0,0)
	local rise=0
	local hipL,kneeL,footL=CFrame.identity,CFrame.identity,CFrame.identity
	local hipR,kneeR,footR=CFrame.identity,CFrame.identity,CFrame.identity
	if profile==profiles.WalkingStatue then
		local standing=1-smooth(wind)*smooth((.92-after)/.56)
		local gait=speed*standing
		rise=standing*1.88-.16*gait*cos(phase*2)
		hipL,kneeL,footL=legPose(phase,gait,rise)
		hipR,kneeR,footR=legPose(phase+math.pi,gait,rise)
		chest*=CFrame.Angles(-.1*gait,.12*gait*cos(phase),.055*gait*sin(phase))
	end
	local left,elbowL,palmL=armPose(chest,-1,lift,hit,release,reach)
	local right,elbowR,palmR=armPose(chest,1,lift,hit,release,reach)
	for _,j in joints do
		local n=j.Name
		if n=="Body" then j.Transform=CFrame.new(0,(profile.sole+rise)*size-profile.height,0)
		elseif n=="StatueHip-1" then j.Transform=hipL
		elseif n=="StatueKnee-1" then j.Transform=kneeL
		elseif n=="StatueFoot-1" then j.Transform=footL
		elseif n=="StatueHip1" then j.Transform=hipR
		elseif n=="StatueKnee1" then j.Transform=kneeR
		elseif n=="StatueFoot1" then j.Transform=footR
		elseif n=="GedoChest" then j.Transform=CFrame.new(0,(chest.Y+3.4)*size,0)*chest.Rotation
		elseif n=="GedoHead" then
			local shake=.015*roar*sin(cast*24)
			j.Transform=CFrame.Angles(-.075+.16*weight-.11*lift+.026*breath+.21*roar+shake,
				.065*sin(t*.33)*(1-roar)*(1-hit),.025*sin(t*.45)*(1-hit))
		elseif n=="GedoJaw" then
			j.Transform=CFrame.Angles(.17+.032*breath-.25*weight*(1-roar)-.57*roar+.022*roar*sin(cast*18),0,0)
		elseif n=="GedoArm-1" then j.Transform=left
		elseif n=="GedoElbow-1" then j.Transform=elbowL
		elseif n=="GedoHand-1" then j.Transform=palmL
		elseif n=="GedoArm1" then j.Transform=right
		elseif n=="GedoElbow1" then j.Transform=elbowR
		elseif n=="GedoHand1" then j.Transform=palmR
		end
	end
end

function View.pose(key:string,joints:{Motor6D},t:number,speed:number,age:number,cast:number,mouthLeft:number,range:number?,stridePhase:number?)
	local profile=profiles[key]
	if key=="RinneStatue" or key=="WalkingStatue" then return statuePose(joints,t,age,cast,profile,range,speed,stridePhase or t) end
	local size=profile.scale
	local bird=key=="WarBird" or key=="RinneBird"
	local hound=key=="RinneHound" or key=="SplitHound"
	local rhino=key=="RinneRhino"
	local ox=key=="RinneOx"
	local lizard=key=="RinneChameleon"
	local impact=smooth(age/.13)*smooth((.54-age)/.41)
	local brace=smooth(age/.09)*smooth((.69-age)/.34)
	local mouth=smooth((3.2-mouthLeft)/.15)*smooth(mouthLeft/.22)
	local step=sin(t)*speed
	local breath=sin(t*.78)
	local stroke=sin(t*1.36)
	local gait=speed*(1-.74*impact)
	for _,j in joints do
		local n=j.Name
		local side=if j.C0.X<0 then -1 else 1
		if n=="Body" then
			local y=profile.sole*size-profile.height
			local x,z,pitch,yaw,roll=0,0,0,0,0
			if bird then
				y=size*(.23*cos(t*1.36)-.49*impact)+.49
				pitch=-.07*speed-.12*impact+.03*stroke
				roll=.065*step
			elseif hound then
				y+=size*(.21*speed*(1+sin(t-.7))+.14*impact)
				pitch=.068*step-.055*impact
				z=-.71*impact
			elseif rhino or ox then
				y+=size*.10*gait*(1+cos(2*t))
				roll=.045*step
				z=-(if ox then .43 else .67)*impact
			elseif key=="RinnePanda" then
				y-=size*.14*brace
				pitch=-.105*brace
			elseif lizard then
				yaw=.086*step
				z=-.17*mouth
			elseif key=="RinneCrab" then
				x=.11*step
				y+=size*.043*gait*(1+cos(2*t))
				roll=.038*step
				z=-.16*impact
			else
				yaw=.062*step
				z=-.58*impact
			end
			j.Transform=CFrame.new(x,y,z*size)*CFrame.Angles(pitch,yaw,roll)
		elseif n=="Head" then
			local pitch,yaw=.042*breath,.048*sin(t*.44)
			if rhino then pitch+=.30*impact-.18*speed
			elseif ox then pitch+=.24*impact-.095*speed;yaw+=.32*impact
			elseif lizard then pitch+=.087*mouth;yaw*=1-mouth
			elseif bird then pitch+=.057*stroke-.072*impact
			elseif key=="RinnePanda" then pitch-=.21*brace
			else pitch+=.11*speed-.27*impact end
			j.Transform=CFrame.Angles(pitch,yaw,0)
		elseif n=="Tail" then
			j.Transform=CFrame.Angles(.12*sin(t-.8),.34*sin(t*.77)+.23*step,.11*breath)
		elseif n:find("Paw") then
			local hind=n:sub(-1)=="2"
			local phase=t+(if side<0 then math.pi else 0)+(if hind then math.pi else 0)
			if hound then phase=t+(if hind then math.pi else 0)+side*.37 end
			local swing=sin(phase)*gait
			local lift=math.max(0,cos(phase))*gait
			local angle=if lizard then .23 elseif hound then .49 else .35
			j.Transform=CFrame.new(0,size*.16*lift,0)*CFrame.Angles(angle*swing,if lizard then side*.24*swing else 0,0)
		elseif n:find("Dorsal") then
			j.Transform=CFrame.Angles(-.21*speed,.03*breath,side*(.085*breath+.18*impact))
		elseif n:find("GuardArm") then
			j.Transform=CFrame.Angles(.13+1.04*brace,side*.22*brace,-side*(.08+.49*brace))
		elseif n:find("CrabFeet") then
			local phase=t+(if n:sub(-1)=="1" then math.pi else 0)
			j.Transform=CFrame.Angles(0,.24*sin(phase)*gait,side*.17*math.max(0,side*cos(phase))*gait)
		elseif n:find("Claw") then
			j.Transform=CFrame.Angles(.09*side*breath+.23*impact,side*(.36*impact+.08*breath),0)
		elseif n:find("Pincer") then
			j.Transform=CFrame.Angles(.08*impact,-side*(.79*impact+.07*breath),0)
		elseif n:find("Mandible") then
			j.Transform=CFrame.Angles(0,side*(.51*impact+.07*breath),0)
		elseif n:find("LegPair") or n:find("Segment") then
			local index=tonumber(n:match("%d+")) or 0
			if n:find("LegPair") then
				local wave=t*1.44-index*.83
				j.Transform=CFrame.Angles(0,sin(wave)*.29*gait,cos(wave)*.105*gait)
			else
				j.Transform=CFrame.Angles(0,sin(t*.92-index*.76)*(.027+.091*speed),0)
			end
		elseif n:find("DogWing") then
			j.Transform=CFrame.Angles(-.19*speed,0,side*(.11*breath+.21*impact))
		elseif n:find("Wing") then
			local rear=n:find("Hind")~=nil
			local phase=t*1.36-(if rear then .81 else 0)
			local flap=sin(phase)+.13*sin(phase*2)
			j.Transform=CFrame.Angles(-.09*cos(phase),-side*(.13*speed+.10*cos(phase)),side*(.14+.46*flap+.18*impact))
		elseif n=="Fan" then j.Transform=CFrame.Angles(.10*stroke-.35*impact,.08*step,0)
		elseif n=="LowerBill" then j.Transform=CFrame.Angles(-.075-.025*breath-.24*impact,0,0)
		elseif n:find("BirdLeg") then j.Transform=CFrame.Angles(-.23-.46*speed+.13*stroke+.55*impact,0,0)
		elseif n:find("Hound") then
			local index=tonumber(n:match("-?%d+")) or 0
			local elapsed=age-math.abs(index)*.045-math.max(0,index)*.045
			if n:find("Jaw") then
				local bite=smooth(elapsed/.095)*smooth((.26-elapsed)/.165)
				j.Transform=CFrame.Angles(-.055-.037*sin(t+index)-.41*bite,0,0)
			else
				local snap=smooth(elapsed/.18)*smooth((.49-elapsed)/.31)
				j.Transform=CFrame.new(0,0,-.26*size*snap)*CFrame.Angles(.06*sin(t+index)-.24*snap,-index*.16*(1-snap)+.062*sin(t*.71+index),0)
			end
		elseif n=="LizardJaw" then j.Transform=CFrame.Angles(-.03-.28*mouth,0,0)
		elseif n:find("Fin") then j.Transform=CFrame.Angles(.09*breath,0,side*(.11*step+.26*mouth))
		elseif n:find("Serpent") then
			local head=n=="SerpentHead"
			j.Transform=CFrame.Angles(.08*sin(t)+.16*mouth,.22*sin(t*.9+(if head then .77 else 0)),0)
		end
	end
end

local seen:{[Model]:boolean}={}
local actors:{[Model]:{key:string,deferred:number,joints:{Motor6D},solid:{BasePart},root:BasePart,anchor:BasePart,previous:Vector3,speed:number,phase:number,stridePhase:number}}={}
local function show(model:Model)
	local spirit=model:GetAttribute("DragonStart")~=nil
	if seen[model] or not (spirit or model:GetAttribute("NativeNagatoSummon")) then return end
	seen[model]=true
	local root=model:FindFirstChild("HumanoidRootPart") or model:WaitForChild("HumanoidRootPart",5)
	if not root or not root:IsA("BasePart") or not model.Parent then seen[model]=nil;return end
	if spirit then
		model.Destroying:Once(function() seen[model]=nil end)
		require(script.Parent.NagatoPathVisuals).dragon(model,root)
		return
	end
	local key=model:GetAttribute("NagatoVisualKind") or model:GetAttribute("NagatoSummonKind")
	if typeof(key)~="string" then seen[model]=nil;return end
	model.Destroying:Once(function() seen[model]=nil;actors[model]=nil end)
	local source=template(key);if not model.Parent then return end
	local visual=source:Clone()
	visual:ScaleTo(profiles[key].scale)
	visual:PivotTo(root.CFrame);local anchor=assert(visual.PrimaryPart)
	anchor.Anchored=true
	local joints,solid={},{}
	for _,p in visual:GetDescendants() do
		if p:IsA("Motor6D") then table.insert(joints,p) elseif p:IsA("BasePart") and p.Transparency<1 then table.insert(solid,p) end
	end
	View.pose(key,joints,0,0,100,100,0)
	visual.Parent=model
	local edge=Instance.new("Highlight");edge.Name="Silhouette";edge.Adornee=visual;edge.DepthMode=Enum.HighlightDepthMode.Occluded;edge.FillTransparency=1;edge.OutlineColor=Color3.fromRGB(56,46,55);edge.OutlineTransparency=.48;edge.Parent=visual
	local function visibility()
		local hidden=if model:GetAttribute("NagatoHidden") then 1 else 0
		edge.Enabled=hidden==0
		for _,p in solid do p.Transparency=hidden end
	end
	model:GetAttributeChangedSignal("NagatoHidden"):Connect(visibility);visibility()
	actors[model]={key=key,deferred=0,joints=joints,solid=solid,root=root,anchor=anchor,previous=root.Position,speed=0,phase=math.random()*3,stridePhase=0}
end
function View.start()
	local function listen(folder:Instance)
		if folder.Name~="HeroSummons" then return end
		local function track(item:Instance)
			if item:IsA("Model") and (item:GetAttribute("NativeNagatoSummon") or item:GetAttribute("DragonStart")) then task.spawn(show,item)
			elseif item.Name=="HumanoidRootPart" and item.Parent and item.Parent:IsA("Model") then task.spawn(show,item.Parent) end
		end
		folder.DescendantAdded:Connect(track)
		for _,m in folder:GetChildren() do track(m) end
	end
	workspace.ChildAdded:Connect(listen)
	local existing=workspace:FindFirstChild("HeroSummons");if existing then listen(existing) end
	Run.PreSimulation:Connect(function(dt)
		local camera=workspace.CurrentCamera
		local now=workspace:GetServerTimeNow()
		for model,a in actors do
			if not model.Parent then actors[model]=nil;seen[model]=nil;continue end
			local target=a.root.CFrame
			local near=not camera or (target.Position-camera.Focus.Position).Magnitude<=240
			local pose=a.anchor.CFrame
			-- Keep distant summons moving at a lower update rate.
			local elapsed=dt+a.deferred
			if not near and elapsed<.10 then
				a.deferred=elapsed
				continue
			end
			a.deferred=0
			local delta=target.Position-pose.Position
			local snap=delta.Magnitude>16 or elapsed>.25
			local frame=if snap then target else pose:Lerp(target,1-math.exp(-elapsed*22))
			a.anchor.CFrame=frame
			local step=frame.Position-a.previous
			local travel=if snap then 0 else Vector2.new(step.X,step.Z).Magnitude
			local walking=a.key=="WalkingStatue"
			local stride=math.clamp(travel/((if walking then Definitions.StatueSpeed else 20)*math.max(elapsed,.001)),0,1)
			if walking then a.stridePhase+=travel*math.pi/(2*strideRadius*profiles[a.key].scale) end
			a.previous=frame.Position
			a.speed+=(stride-a.speed)*(1-math.exp(-elapsed*12))
			a.phase+=elapsed*(3.3+profiles[a.key].rate*a.speed)
			local age=now-((model:GetAttribute("NagatoStrikeAt") or 0) :: number)
			local cast=now-((model:GetAttribute("NagatoDragonCastAt") or 0) :: number)
			local mouth=((model:GetAttribute("NagatoMouthUntil") or 0) :: number)-now
			local range=if walking or a.key=="RinneStatue" then model:GetAttribute("StatueReach") :: number? else nil
			View.pose(a.key,a.joints,a.phase,a.speed,age,cast,mouth,range,a.stridePhase)
		end
	end)
end
return View
