--!strict
local Run=game:GetService("RunService")
local S=require(script.Parent.NagatoSculpt)
local Art=require(script.Parent.NagatoCreatureArt)
local View={}
type Bone={name:string,parent:string,at:Vector3,surface:S.Surface}
local templates:{[string]:Model}={}
local building:{[string]:BindableEvent}={}
local function pivot(name:string,cf:CFrame):Part
	local p=Instance.new("Part");p.Name=name;p.Size=Vector3.one*.1;p.Transparency=1;p.CFrame=cf
	p.CanCollide=false;p.CanQuery=false;p.CanTouch=false;p.Massless=true;return p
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
		local parts=Instance.new("Folder");parts.Name="Surface";parts.Parent=node;S.bake(b.surface,parts)
		for _,part in parts:GetChildren() do if part:IsA("BasePart") then
			part.Material=Enum.Material.Plastic
			local cf=part.CFrame;part.Anchored=false;part.Massless=true;part.CFrame=node.CFrame*cf
			local weld=Instance.new("Weld");weld.Part0=node;weld.Part1=part;weld.C0=cf;weld.Parent=part
		end end
	end
	templates[key]=visual;building[key]=nil;done:Fire();task.defer(function() done:Destroy() end)
	return visual
end
local seen:{[Model]:boolean}={}
local actors:{[Model]:{joints:{Motor6D},solid:{BasePart},root:BasePart,anchor:BasePart,previous:Vector3,speed:number,phase:number}}={}
local function show(model:Model)
	if seen[model] or not model:GetAttribute("NativeNagatoSummon") then return end
	seen[model]=true
	local root=model:FindFirstChild("HumanoidRootPart") or model:WaitForChild("HumanoidRootPart",5)
	if not root or not root:IsA("BasePart") or not model.Parent then seen[model]=nil;return end
	local key=model:GetAttribute("NagatoVisualKind") or model:GetAttribute("NagatoSummonKind")
	if typeof(key)~="string" then seen[model]=nil;return end
	model.Destroying:Once(function() seen[model]=nil;actors[model]=nil end)
	local source=template(key);if not model.Parent then return end
	local visual=source:Clone()
	visual:ScaleTo(if key=="SplitHound" then .62 else 1)
	visual:PivotTo(root.CFrame);local anchor=assert(visual.PrimaryPart)
	anchor.Anchored=true
	local joints,solid={},{}
	for _,p in visual:GetDescendants() do
		if p:IsA("Motor6D") then table.insert(joints,p) elseif p:IsA("BasePart") and p.Transparency<1 then table.insert(solid,p) end
	end
	visual.Parent=model
	local edge=Instance.new("Highlight");edge.Name="Silhouette";edge.Adornee=visual;edge.DepthMode=Enum.HighlightDepthMode.Occluded;edge.FillTransparency=1;edge.OutlineColor=Color3.fromRGB(56,46,55);edge.OutlineTransparency=.48;edge.Parent=visual
	local function visibility()
		local hidden=if model:GetAttribute("NagatoHidden") then 1 else 0
		edge.Enabled=hidden==0
		for _,p in solid do p.Transparency=hidden end
	end
	model:GetAttributeChangedSignal("NagatoHidden"):Connect(visibility);visibility()
	actors[model]={joints=joints,solid=solid,root=root,anchor=anchor,previous=root.Position,speed=0,phase=math.random()*3}
end
function View.start()
	local function listen(folder:Instance)
		if folder.Name~="HeroSummons" then return end
		local function track(item:Instance)
			if item:IsA("Model") and item:GetAttribute("NativeNagatoSummon") then task.spawn(show,item)
			elseif item.Name=="HumanoidRootPart" and item.Parent and item.Parent:IsA("Model") then task.spawn(show,item.Parent) end
		end
		folder.DescendantAdded:Connect(track)
		for _,m in folder:GetChildren() do track(m) end
	end
	workspace.ChildAdded:Connect(listen)
	local existing=workspace:FindFirstChild("HeroSummons");if existing then listen(existing) end
	Run.PreSimulation:Connect(function(dt)
		local camera=workspace.CurrentCamera
		for model,a in actors do
			if not model.Parent then actors[model]=nil;seen[model]=nil;continue end
			local target=a.root.CFrame
			local near=not camera or (target.Position-camera.CFrame.Position).Magnitude<=240
			if not near then a.anchor.CFrame=target;a.previous=target.Position;continue end
			local pose=a.anchor.CFrame
			-- Smooth the visible rig only. Hit detection uses the authoritative root.
			local frame=if (pose.Position-target.Position).Magnitude>16 then target else pose:Lerp(target,1-math.exp(-dt*22))
			a.anchor.CFrame=frame
			local stride=math.clamp((frame.Position-a.previous).Magnitude/(20*math.max(dt,.001)),0,1)
			a.previous=frame.Position
			a.speed+=(stride-a.speed)*(1-math.exp(-dt*12))
			a.phase+=dt*(3.3+5*a.speed)
			local t=a.phase
			local now=workspace:GetServerTimeNow()
			local age=now-((model:GetAttribute("NagatoStrikeAt") or 0) :: number)
			local impact=if age>=0 and age<.58 then math.sin(math.pi*(age/.58)^.63)^2 else 0
			local kind=model:GetAttribute("NagatoSummonKind")
			for _,j in a.joints do
				local n=j.Name;local side=if j.C0.X<0 then -1 else 1
				if n:find("Wing") then
					local rear=n:find("Hind")~=nil
					local flap=math.sin(t*(if n:find("Dog") then .75 else 1.55)-(if rear then .72 else 0))
					j.Transform=CFrame.Angles(0,side*.06*flap,side*flap*(if n:find("Dog") then .11 else .41))
				elseif n:find("Paw") then
					local step=math.sin(t+side*1.57+(if n:sub(-1)=="2" then math.pi else 0))*a.speed
					j.Transform=CFrame.Angles(step*.35,0,0)
				elseif n:find("HoundJaw") then
					local delay=(tonumber(n:match("-?%d+")) or 0)*.048
					local bite=math.clamp((age-delay)/.50,0,1)
					j.Transform=CFrame.Angles(-.065-.035*math.sin(t+delay*19)-.29*math.sin(bite*math.pi)^2,0,0)
				elseif n=="LowerBill" then j.Transform=CFrame.Angles(-.14-.035*math.sin(t)-.29*impact,0,0)
				elseif n=="LizardJaw" then
					local held=if ((model:GetAttribute("NagatoMouthUntil") or 0) :: number)>now then .25 else 0
					j.Transform=CFrame.Angles(-.03-math.max(held,.34*impact),0,0)
				elseif n:find("Pincer") then
					j.Transform=CFrame.Angles(.07*impact,-side*(.73*impact+.08*math.sin(t+side)),0)
				elseif n:find("GuardArm") then j.Transform=CFrame.Angles(1.04*impact,side*.14*impact,-side*.35*impact)
				elseif n:find("BirdLeg") then j.Transform=CFrame.Angles(.25+.14*math.sin(t*1.55)-.48*impact,0,0)
				elseif n:find("LegPair") then
					local index=tonumber(n:match("%d+")) or 0
					local wave=math.sin(t*1.8-index*.78)*(.13+.28*a.speed)
					j.Transform=CFrame.Angles(0,wave,wave*.37)
				elseif n:find("HoundHead") then j.Transform=CFrame.Angles(math.sin(t*1.1+j.C0.X)*.06-.17*impact,math.sin(t*.63+j.C0.X)*.11,0)
				elseif n:find("Segment") then
					local index=tonumber(n:match("%d+")) or 1
					j.Transform=CFrame.Angles(0,math.sin(t*.89-index*.65)*(.04+a.speed*.06),0)
				elseif n:find("Claw") then j.Transform=CFrame.Angles(-.10*math.sin(t+side)+.15*impact,side*(.09*math.sin(t)-.27*impact),0)
				elseif n:find("Serpent") then j.Transform=CFrame.Angles(.07*math.sin(t),.18*math.sin(.8*t+(if n=="SerpentHead" then .65 else 0)),0)
				elseif n=="GedoJaw" then
					local castAt=model:GetAttribute("NagatoDragonCastAt")
					local elapsed=if typeof(castAt)=="number" then now-castAt else math.huge
					local open=math.clamp(math.min(elapsed/.18,(1.9-elapsed)/.36),0,1)
					j.Transform=CFrame.Angles(-.42*open-.08*impact*(1-open),0,0)
				elseif n:find("GedoArm") then j.Transform=CFrame.Angles(.035*math.sin(t*.72)+.22*impact,side*.10*impact,-side*.07*impact)
				elseif n=="GedoHead" or n=="Head" then j.Transform=CFrame.Angles(math.sin(t*.7)*.045+(if kind=="RinneOx" or kind=="RinneRhino" then .32 else -.17)*impact,math.sin(t*.37)*.055,0)
				elseif n=="Body" then j.Transform=CFrame.new(0,math.sin(t)*(.045+.07*a.speed),-.28*impact) end
			end
		end
	end)
end
return View
