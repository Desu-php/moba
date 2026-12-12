--!nonstrict
local Tween = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Motion = require(script.Parent.GuyMotion)
local Beasts = require(script.Parent.GuyBeasts)
local v,cf,rot=Vector3.new,CFrame.new,CFrame.Angles
local white=Color3.fromHex("FFF9DC")
local flame=Color3.fromHex("FF6018")
local gold=Color3.fromHex("FFCD51")
local Effects={}
local D=require(game.ReplicatedStorage.Shared.Abilities.GuyDefinitions)
local studs=require(game.ReplicatedStorage.Shared.Abilities.WorldUnits).toStuds

local function part(frame,size,color)
	local p=Instance.new("Part")
	p.Name="GuyFX"; p.Anchored=true; p.CanCollide=false; p.CanTouch=false; p.CanQuery=false
	p.CastShadow=false; p.Material=Enum.Material.Neon; p.Color=color
	local mesh=Instance.new("SpecialMesh")
	mesh.MeshType=Enum.MeshType.Sphere; mesh.Parent=p
	p.Size=size; p.CFrame=frame; p.Parent=workspace
	return p
end
local function fade(p,duration,goal,linear)
	Tween:Create(p,TweenInfo.new(duration,if linear then Enum.EasingStyle.Linear else Enum.EasingStyle.Quad,Enum.EasingDirection.Out),goal):Play()
	Debris:AddItem(p,duration+.04)
end
local function flash(frame,size,goal,final,color,duration,opacity)
	local p=part(frame,size,color)
	p.Transparency=opacity or .27
	fade(p,duration,{CFrame=goal,Size=final,Transparency=1})
end

-- Four tangent Bezier arcs use a single invisible anchor. The middle stays transparent.
local function ring(frame,from,to,width,color,duration,linear)
	local anchor=part(frame,v(.1,.1,.1),color)
	anchor.Transparency=1
	local attachments={}
	for i=1,4 do
		local a=Instance.new("Attachment")
		a.CFrame=rot(0,i*math.pi*.5,0)*cf(0,0,from)
		a.Parent=anchor
		attachments[i]=a
		fade(a,duration,{Position=a.Position*(to/from)},linear)
	end
	for i=1,4 do
		local beam=Instance.new("Beam")
		beam.Attachment0=attachments[i]; beam.Attachment1=attachments[i%4+1]
		beam.Width0=width; beam.Width1=width; beam.FaceCamera=true; beam.Segments=10
		beam.CurveSize0=.5523*from; beam.CurveSize1=.5523*from
		beam.Color=ColorSequence.new(color); beam.LightEmission=.8
		beam.Transparency=NumberSequence.new(.16); beam.Parent=anchor
		fade(beam,duration,{Width0=0,Width1=0,CurveSize0=.5523*to,CurveSize1=.5523*to},linear)
	end
	Debris:AddItem(anchor,duration+.05)
end
local function trail(limb,color,width,duration,life)
	if not limb then return end
	local t=Instance.new("Trail")
	for _,s in {-1,1} do
		local a=Instance.new("Attachment")
		a.Position=v(0,width*.5*s,0); a.Parent=limb
		if s==1 then t.Attachment0=a else t.Attachment1=a end
		Debris:AddItem(a,duration+life+.06)
	end
	t.Name="GuyTrail"; t.Color=ColorSequence.new(white,color)
	t.LightEmission=.84; t.FaceCamera=true; t.Lifetime=life
	t.Transparency=NumberSequence.new(.04,1); t.WidthScale=NumberSequence.new(1,0)
	t.MinLength=.03; t.Parent=limb
	task.delay(duration,function() t.Enabled=false end)
	Debris:AddItem(t,duration+life+.04)
end
local function burst(pos,color,radius,count)
	for i=1,count do
		local f=cf(pos)*rot(0,i*math.pi*2/count,0)*rot(.09+.41*(i%3),0,0)
		local len=radius*(.68+.16*(i%3))
		flash(f,v(.42,.32,1),f*cf(0,0,-len),v(.04,.06,len*.72),if i%3==1 then white else color,.32)
	end
end
local function smoke(pos,color,radius)
	local a=part(cf(pos),v(.1,.1,.1),color)
	a.Transparency=1
	local puff=Instance.new("ParticleEmitter")
	puff.Texture="rbxasset://textures/particles/smoke_main.dds"; puff.Rate=0
	puff.Lifetime=NumberRange.new(.29,.59); puff.Speed=NumberRange.new(radius,2.7*radius)
	puff.SpreadAngle=Vector2.new(82,82); puff.Drag=3; puff.Rotation=NumberRange.new(-180,180)
	puff.Color=ColorSequence.new(white,color); puff.LightEmission=.25
	puff.Size=NumberSequence.new(radius*.38,radius*1.08)
	puff.Transparency=NumberSequence.new(.41,1); puff.Parent=a; puff:Emit(13)
	Debris:AddItem(a,.68)
end
local function hands(m,c,seconds)
	for _,side in {"LeftHand","RightHand"} do trail(m:FindFirstChild(side),c,.85,seconds,.14) end
end
-- blackblink + ThunderClapCaster on the two reversals, FlakTarget at fist contacts.
local function uraVolley(msg,at)
	local ura=Motion.ura
	local m=msg.character
	local scale=msg.duration/ura.duration
	local ink=Color3.fromHex("17213C")
	local function center()
		if not msg.target or not msg.target.Parent then return nil end
		return ura.center(m,workspace:GetServerTimeNow())
	end
	for _,t in ura.contacts do
		at(t*scale,function()
			local pos=center()
			if not pos then return end
			local f=cf(pos+v(0,.32,0))
			flash(f,v(.86,.86,.86),f,v(1.43,1.43,1.43),white,.095)
			for i=1,4 do
				local ray=f*rot(0,t*4+i*math.pi/2,0)*rot(math.sin(i+t*7),0,0)
				flash(ray,v(.17,.17,.44),ray*cf(0,0,-2.15),v(.025,.025,1.42),gold,.115)
			end
		end)
	end
	for i=1,2 do
		local blink=i*ura.cycle
		at((blink-.045)*scale,function()
			if not center() then return end
			-- Leave a short, dark silhouette without cloning the avatar, joints or scripts.
			for _,name in {"Head","UpperTorso","RightLowerArm","LeftLowerArm","RightUpperLeg","LeftUpperLeg"} do
				local limb=m:FindFirstChild(name)
				if not limb then continue end
				local ghost=part(limb.CFrame,limb.Size*1.12,ink)
				ghost.Material=Enum.Material.SmoothPlastic
				ghost.Transparency=.27
				fade(ghost,.19,{CFrame=limb.CFrame+v(0,.55,0),Size=limb.Size*v(.16,1.9,.16),Transparency=1})
			end
		end)
		at(blink*scale,function()
			local pos=center()
			if not pos then return end
			ring(cf(pos)*rot(.35*i,0,-.39*i),.55,4,.53,white,.19)
			burst(pos,Color3.fromHex("BDEAFF"),3.6,7)
		end)
	end
	at(2.105*scale,function()
		local pos=center()
		if pos then burst(pos,white,2.9,6) end
	end)
	at(1.68*scale,function()
		if center() then trail(m:FindFirstChild("LeftFoot"),gold,.86,.39,.17) end
	end)
end

local function uraImpact(msg)
	-- DustWavefx and the central EarthSmash surrounded by five at 72-degree intervals.
	local pos=msg.point
	local params=RaycastParams.new()
	params.FilterDescendantsInstances={msg.character,msg.target}
	params.RespectCanCollide=true
	local hit=workspace:Raycast(pos,-Vector3.yAxis*10,params)
	local ground=if hit then hit.Position else pos-v(0,2.6,0)
	local color=if hit and hit.Instance:IsA("BasePart") then hit.Instance.Color else Color3.fromHex("947052")
	ring(cf(ground+v(0,.23,0)),.65,18.75,1.13,white,.45)
	smoke(ground,color,5.5)
	burst(ground+v(0,.4,0),gold,6,9)
	for i=1,5 do
		local frame=cf(ground)*rot(0,i*math.pi*2/5,0)*cf(0,.18,-3.125)
		smoke(frame.Position,color,2.2)
		for j=1,2 do
			local chunk=part(frame*rot(.2*i,.6*j,0),v(.68,.44,.57)*j,color)
			chunk:FindFirstChildOfClass("SpecialMesh"):Destroy()
			chunk.Material=Enum.Material.Slate
			local high=frame*cf(.6*j,1.25+j*.73,-.68*j)*rot(.6*i,1.7,j)
			local up=Tween:Create(chunk,TweenInfo.new(.15,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{CFrame=high})
			up.Completed:Once(function()
				if not chunk.Parent then return end
				local down=TweenInfo.new(.32,Enum.EasingStyle.Quad,Enum.EasingDirection.In)
				Tween:Create(chunk,down,{CFrame=frame*cf(j,-.5,-2*j)*rot(i,2.4,j),Transparency=1}):Play()
			end)
			up:Play()
			Debris:AddItem(chunk,.55)
		end
	end
end

local function impact(msg,c)
	if msg.cast=="GuyUra" then uraImpact(msg);return end
	local p=msg.point
	local big=msg.cast=="GuyTiger" or msg.cast=="GuyNight"
	local radius=if msg.cast=="GuyTiger" then studs(D.Tiger.startRadius)
  elseif big or msg.cast=="GuySenpu" or msg.cast=="GuySekizo" then studs(D.Spells[msg.cast].radius) else 8
	local floor=cf(p-v(0,2.34,0))
	if msg.cast=="GuyTiger" then
		local age=math.max(0,workspace:GetServerTimeNow()-msg.at)
		if age<D.Tiger.seconds then
			ring(floor,studs(D.tigerRadius(age)),studs(D.tigerRadius(D.Tiger.seconds)),1.55,c,D.Tiger.seconds-age,true)
		end
	end
	ring(floor,.8,radius,if big then 2.3 else .92,c,if big then .54 else .34)
	burst(p,c,radius*.66,if big then 15 else 8)
	if msg.cast~="GuySekizo" or msg.step==5 then smoke(floor.Position,c,if big then 8 else 4) end
	if big or msg.step==5 and msg.cast=="GuySekizo" then
		ring(cf(p)*rot(1.21,0,.4),1,radius*.51,1.42,white,.38)
		flash(cf(p),v(3,3,3),cf(p),v(19,19,19),c,.27,.48)
	end
end
function Effects.play(msg)
	local m,id,a,b=msg.character,msg.id,msg.origin,msg.point
	local cam=workspace.CurrentCamera
	if not m or not m.Parent or not cam or math.min((cam.CFrame.Position-a).Magnitude,(cam.CFrame.Position-b).Magnitude)>210 then return end
	local root=m:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local c=Color3.fromHex(if msg.gate==8 then "FF3B24" elseif msg.gate==7 then "76DFFF" else "6BFFB4")
	local function at(offset,fn)
		local deadline=msg.at+offset
		local function play()
			if not root.Parent or not m.Parent or m:GetAttribute("CombatState")=="Stunned" or m:GetAttribute("SoulHeld") then return end
			local serial=m:GetAttribute("GuyCastAt")
			if serial and serial>msg.start+.001 or serial==msg.start and not m:GetAttribute("GuyCast") then return end
			if workspace:GetServerTimeNow()-deadline<.2 then fn() end
		end
		local delay=deadline-workspace:GetServerTimeNow()
		if delay>0 then task.delay(delay,play) else play() end
	end
	if id=="Impact" then impact(msg,c); return end
	if id=="Dragon" then Beasts.launch(msg); return end
	if (id=="Launch" or id=="GuyAsa") and msg.target then
		Motion.link(m,msg.target,msg.cast,msg.at,msg.at+msg.duration,b.Y,b-a)
	end
	if id=="GuyTiger" then
		hands(m,c,.52)
		at(.19,function() ring(root.CFrame*cf(0,.6,-2)*rot(math.pi/2,0,0),4,.34,.6,c,.24) end)
		at(D.Tiger.launch,function()
			Beasts.launch(msg)
			ring(root.CFrame*cf(0,.6,-3)*rot(math.pi/2,0,0),.5,7,1,white,.27)
		end)
	elseif id=="GuyNight" or id=="GuyGate" then
		local night=id=="GuyNight"
		local power=if night then 3 elseif msg.gate>=6 then 2 else 1
		hands(m,c,.46)
		for i=1,power do
			at(if night then (i-1)*.65 else .18+.065*(i-1),function()
				local floor=root.CFrame*cf(0,-2.48,0)
				ring(floor,if night then 8 else 1,if night then .7 elseif msg.gate==6 then 25 else 6*power,.95,c,if night then .56 else .36)
				for j=1,8 do
					local f=floor*rot(0,j*math.pi/4+i,0)*cf(0,0,-2.44)
					flash(f,v(.44,1,.5),f*cf(0,5+i,1),v(.04,10+2*i,.12),c,.46)
				end
			end)
		end
		if night then
			at(1.25,function() Beasts.launch(msg) end)
			at(1.93,function()
				trail(m:FindFirstChild("RightFoot"),gold,1.44,.56,.27)
				trail(m:FindFirstChild("UpperTorso"),c,2.92,.53,.33)
				burst(root.Position,c,9,10)
			end)
		end
	elseif id=="GuyAsa" then
		hands(m,flame,1.54)
		-- Alternating fists fan out from the moving hands, with a hot core and ember tail.
		for i=1,D.Barrage.hits do
			at(i*D.Barrage.interval,function()
				local side=if i%2==0 then 1 else -1
				local hand=m:FindFirstChild(if side==1 then "RightHand" else "LeftHand")
				if not hand or not msg.target or not msg.target.Parent then return end
				local pos=hand.Position
				local angle=math.pi*((i-1)%9)/8
				local f=cf(pos)*root.CFrame.Rotation*rot(.06+math.sin(angle)*.77,math.cos(angle)*1.19,0)
				flash(f,v(1.12,1.12,2),f*cf(0,0,-10.5),v(.46,.46,8),flame,.42)
				flash(f,v(.58,.58,1.6),f*cf(0,0,-9.4),v(.22,.22,6.2),gold,.31)
				if i%5==0 then burst(msg.target:GetPivot().Position+v(0,Motion.arc(id,i*D.Barrage.interval/1.65),0),gold,3,5) end
			end)
		end
	elseif id=="GuySekizo" and (b-a).Magnitude>.05 then
		local right=msg.step%2==1
		trail(m:FindFirstChild(if right then "RightHand" else "LeftHand"),white,1.4,.33,.17)
		at(.155,function()
			local endPos=if msg.target and msg.target.Parent then msg.target:GetPivot().Position else b
			local f=cf(a)*CFrame.lookAt(a,b).Rotation
			local len=(endPos-a).Magnitude
			local w=if msg.step==5 then 6.6 else 3.6
			flash(f,v(.7,.7,1),f*cf(0,0,-len*.5),v(w,w,len),white,.22,.42)
			for i=1,3 do
				ring(f*cf(0,0,-len*i/4)*rot(math.pi/2,0,0),.32,w*i*.38,.54,white,.19+.04*i)
			end
		end)
	elseif id=="GuyJump" or id=="GuySenpu" then
		local kick=id=="GuySenpu"
		trail(m:FindFirstChild("RightFoot"),c,if kick then 1.28 else .67,.47,.22)
		trail(m:FindFirstChild(if kick then "RightLowerLeg" else "LeftFoot"),white,.46,.44,.13)
		ring(cf(a-v(0,2,0)),.5,5,.47,c,.25)
		at(if kick then .25 else .3,function()
			if kick then ring(root.CFrame*rot(-.36,0,.28),1,5.9,.77,white,.22)
			else smoke(root.Position-v(0,2,0),c,3) end
		end)
	elseif id=="GuyNingame" then
		at(.43,function()
			local f=root.CFrame*cf(0,-2.53,-3)
			ring(f,.3,5,.84,white,.36)
			smoke(f.Position,white,6)
		end)
	elseif id=="GuyNunchaku" then
		trail(m:FindFirstChild("Swing",true) or m:FindFirstChild("RightHand"),gold,.56,.36,.11)
	elseif id=="GuyOmote" or id=="GuyUra" then
		trail(m:FindFirstChild("RightFoot"),white,.84,.49,.16)
	elseif id=="Launch" then
		if msg.cast=="GuyUra" then uraVolley(msg,at);return end
		hands(m,white,msg.duration)
		burst(b,c,4,6)
		for i=1,5 do
			local u=.44+.08*i
			at(msg.duration*u,function()
				local target=msg.target
				if not target or not target.Parent then return end
				local pos=target:GetPivot().Position+v(0,Motion.arc(msg.cast,u),0)
				ring(cf(pos)*rot(.31*i,0,.45),2.6,1.16,.42,white,.26)
			end)
		end
	end
end
return Effects
