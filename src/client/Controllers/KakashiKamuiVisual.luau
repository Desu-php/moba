--!strict
local Run = game:GetService("RunService")
local Chakra = require(script.Parent.Fx.Chakra)
local Warp = {}
local channels: {[Model]: Folder} = {}

-- A tapered helix in the plane perpendicular to the gaze, with its throat receding in depth.
function Warp.play(msg:any)
	local caster:Model=msg.character
	local id=msg.id
	if id=="KamuiCancel" then
		local old=channels[caster]
		if old and old:GetAttribute("CastAt")==msg.duration then old:Destroy() end
		return
	end
	local attack=id=="KakashiKamui"
	local transfer=id=="KamuiArrive" or id=="KamuiDepart"
	local protective=not attack and not transfer
	local duration=if id=="ObitoVortex" then msg.duration elseif transfer then .42 elseif attack then 2.5 else 2
	local folder=Instance.new("Folder");folder.Name="KakashiSpatialWarp";folder.Parent=workspace
	if protective then
		local previous=channels[caster];if previous then previous:Destroy() end
		channels[caster]=folder;folder:SetAttribute("CastAt",msg.at)
	end
	local anchor=Instance.new("Part");anchor.Name="Focus";anchor.Size=Vector3.one*.05
	anchor.Anchored=true;anchor.Transparency=1;anchor.CanQuery=false;anchor.CanTouch=false;anchor.CanCollide=false;anchor.Parent=folder
	if id=="KamuiDepart" and msg.victim then
		local delta=msg.position-msg.origin
		require(script.Parent.KakashiAfterimage).play(msg.victim,msg.position,if msg.victim~=caster and delta.Magnitude>.1 then delta.Unit else caster:GetPivot().LookVector,true)
	end
	local lens=Instance.new("Part");lens.Name="DistortedAir";lens.Shape=Enum.PartType.Ball; lens.Size=Vector3.one*.05
	lens.Anchored=true;lens.CanTouch=false;lens.CanCollide=false;lens.CanQuery=false;lens.CastShadow=false
	lens.Material=Enum.Material.Glass;lens.Color=Color3.fromRGB(197,196,209);lens.Transparency=.83;lens.Parent=folder
	local strands:{{Attachment}}={}
	for arm=1,5 do
		local knots:{Attachment}={};table.insert(strands,knots)
		for j=0,6 do
			local node=Instance.new("Attachment");node.Parent=anchor
			local prev=knots[j]
			if prev then
				local beam=Instance.new("Beam");beam.Attachment0=prev;beam.Attachment1=node;beam.FaceCamera=true
				beam.Segments=1;beam.LightInfluence=.36;beam.LightEmission=.12
				beam.Color=ColorSequence.new(if arm%2==0 then Color3.fromRGB(196,190,206) else Color3.fromRGB(55,49,71))
				local u=(j-.5)/6
				beam.Width0=.06+.32*math.sin(u*math.pi);beam.Width1=beam.Width0*.83
				beam.Transparency=NumberSequence.new(.19+.55*u);beam.Parent=anchor
			end
			table.insert(knots,node)
		end
	end
	local head=caster:FindFirstChild("Head")
	local at=msg.at or workspace:GetServerTimeNow()
	-- Beads dragged into the focus; the borrowed Obito vortex keeps its own look.
	if id~="ObitoVortex" then
		Chakra.swirl(folder,function():Vector3? return anchor.Position end,Color3.fromRGB(150,112,190),
			if attack then 6 else 3.4,at,duration,id~="KamuiArrive")
	end
	local conn:RBXScriptConnection
	conn=Run.PreRender:Connect(function()
		local age=workspace:GetServerTimeNow()-at
		if age>=duration or not folder.Parent or not caster.Parent then folder:Destroy();return end
		local t=math.clamp(age/duration,0,1)
		local point:Vector3=msg.position
		local subject:Model?=msg.victim
		if protective and subject and subject.Parent and not subject:GetAttribute("ObitoRealm") then
			local body=subject:FindFirstChild("UpperTorso") or subject.PrimaryPart
			if body and body:IsA("BasePart") then point=body.Position end
		end
		local eye=if head and head:IsA("BasePart") then head.CFrame:PointToWorldSpace(Vector3.new(-.25,.085,-.66)) else msg.origin
		local delta=point-eye
		local dir=if delta.Magnitude>.8 and subject~=caster then delta.Unit else caster:GetPivot().LookVector
		local up=if math.abs(dir.Y)>.96 then Vector3.xAxis else Vector3.yAxis
		anchor.CFrame=CFrame.lookAt(point,point+dir,up)
		local open=math.sin(math.pi*t)^.7
		if id=="KamuiArrive" then open=math.sin(math.pi*t^.65) end
		local radius=(if attack then math.clamp(msg.radius*.37,2.8,5.2) elseif transfer then 2.9 else 2.35)*open
		lens.CFrame=anchor.CFrame;lens.Size=Vector3.new(1.58,1.58,.65)*math.max(.04,radius)
		lens.Transparency=1-.18*open
		for arm,knots in strands do
			for j,node in knots do
				local u=(j-1)/6
				local spin=if id=="KamuiArrive" then -1 else 1
				local angle=arm*2*math.pi/#strands+spin*(u*4.65+age*(2.3+3*t))
				local r=radius*(.018+u^1.35)
				node.Position=Vector3.new(math.cos(angle)*r,math.sin(angle)*r,(-1.2+2*u)*radius*.43)
			end
		end
	end)
	folder.Destroying:Once(function()
		conn:Disconnect()
		if channels[caster]==folder then channels[caster]=nil end
	end)
end
return Warp
