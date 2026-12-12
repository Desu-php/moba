--!nonstrict
-- Pure primitives: both low and high quality clients see the same silhouettes.
local Run = game:GetService("RunService")
local Debris = game:GetService("Debris")
local v,cf,rot = Vector3.new,CFrame.new,CFrame.Angles
local ivory = Color3.fromHex("FFFAD9")
local ink = Color3.fromHex("1C2549")
local Beasts = {}
local wave=require(game.ReplicatedStorage.Shared.Abilities.GuyDefinitions).Tiger
local charging = {}

function Beasts.launch(msg)
	local windup=msg.id=="GuyNight"
	local dragon = windup or msg.id=="Dragon"
	local caster=msg.character
	if msg.id=="Dragon" and charging[caster] then
		-- Reuse the head already rising behind the caster. Only the server confirms the dash.
		charging[caster].flight=msg
		return
	end
	local duration = if dragon then .4 else wave.flight
	local start = if windup then msg.start+2 elseif dragon then msg.at else msg.start+wave.launch
	local a,b=msg.origin,msg.point
	if (b-a).Magnitude<.05 or workspace:GetServerTimeNow()>=start+duration then return end
	local body = if dragon then Color3.fromHex("FF3821") else Color3.fromHex("ABEFFF")
	local bright = if dragon then Color3.fromHex("FFB338") else Color3.fromHex("F5FFFF")
	local stripe = if dragon then Color3.fromHex("941932") else Color3.fromHex("2F79AD")
	local state={}
	if windup then charging[caster]=state end
	local model = Instance.new("Model")
	model.Name=if dragon then "CrimsonDragon" else "AirTiger"
	local head,jaw={},{}
	local function part(group,name,size,frame,color,opacity,wedge)
		local p=Instance.new(if wedge then "WedgePart" else "Part")
		if not wedge then
			-- PartType.Ball renders at the smallest axis, losing long features and tapered wakes.
			local mesh=Instance.new("SpecialMesh")
			mesh.MeshType=Enum.MeshType.Sphere
			mesh.Parent=p
		end
		p.Name=name; p.Anchored=true; p.CanCollide=false; p.CanTouch=false; p.CanQuery=false
		local glow=name=="Pupil" or name=="Horn" or name=="Tine" or name=="Whisker" or name=="Wake" and color==bright
		p.CastShadow=false; p.Material=if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Color=color; p.Transparency=opacity or .1
		p.Size=size; p.CFrame=frame; p.Parent=model
		if group then group[p]=frame end
		return p
	end
	local muzzle=if dragon then -3.1 else -2.35
	part(head,"Skull",v(5.8,4.3,5.1),cf(),body,.32)
	part(head,"Muzzle",v(3.4,1.55,3.75),cf(0,-.38,muzzle+.48),bright)
	part(head,"Nose",v(1.7,.84,1.1),cf(0,-.1,muzzle-1.12),ink)
	part(jaw,"Chin",v(3.75,1.18,4.2),cf(0,-.43,-1.94),body)
	part(jaw,"Mouth",v(3.4,.62,3.9),cf(0,0,-2),ink)
	for _,s in {-1,1} do
		part(head,"Brow",v(2.72,.69,1.15),cf(1.43*s,1.07,-1.68)*rot(0,-s*.38,s*.43),stripe)
		part(head,"Eye",v(1.32,.5,.52),cf(1.34*s,.62,-2.06)*rot(0,-s*.36,s*.38),ink,0)
		part(head,"Pupil",v(.3,.45,.27),cf(1.26*s,.64,-2.33),ivory,0)
		part(head,"Fang",v(.54,.68,1.76),cf(1.22*s,-1.34,muzzle-.43)*rot(0,s*1.5,-s*.1)*rot(-math.pi/2,0,0),ivory,0,true)
		part(jaw,"Tooth",v(.42,.51,.93),cf(s*1.12,.42,-3.15)*rot(0,s*1.5,0)*rot(math.pi/2,0,0),ivory,.05,true)
		if dragon then
			part(head,"Horn",v(.78,1.04,4.7),cf(s*2.18,2.98,1.27)*rot(.84,0,-s*.45)*rot(math.pi/2,0,0),bright,.05,true)
			part(head,"Tine",v(.48,.63,2.34),cf(s*2.9,3.73,1.38)*rot(.24,0,-s*.24)*rot(math.pi/2,0,0),ivory,.12,true)
			part(head,"Whisker",v(.15,.17,7.9),cf(s*3.5,-.32,-.64)*rot(.12,s*.69,0),bright)
		else
			part(head,"Ear",v(1.82,1.94,.98),cf(s*2,1.86,.3)*rot(.28,0,-s*.53),stripe)
			part(head,"Paw",v(2.4,2.3,5.1),cf(3.43*s,-2,.96)*rot(-.42,.21*s,0),body,.24)
			for i=-1,1 do
				part(head,"Claw",v(.42,.58,1.95),cf(3.12*s+.56*i,-2.94,-1.59)*rot(-.35,.1*s,0),ivory,.1,true)
			end
		end
		for i=1,3 do
			part(head,"Ruff",v(1.13,.82,5.84),cf(s*3.08,2.63-1.35*i,1.43)*rot((2-i)*-.38,.47*s,0),if i==2 then stripe else bright,.22)
			part(head,"Mark",v(1.14,.34,3.4),cf(s*(1.73+.46*i),2.39-i*.81,-.24)*rot(.33,s*.29,-s*.52),stripe,.08)
		end
	end
	-- Connected, tapered segments bend through the wake rather than pivoting with the head.
	local segments={}
	local count=if dragon then 11 else 6
	for i=1,count do
		local w=(if dragon then 4.5 else 6.4)*(1-(i-1)/count)
		segments[i]=part(nil,"Wake",v(w,w,4.9),cf(),if i%3==0 then bright else body,.37+i/count*.42)
	end
	local direction=CFrame.lookAt(a,b).Rotation
	local function frameAt(t)
		if t<0 then
			local rise=math.clamp(1+t/.75,0,1)
			return cf(a)*direction*cf(1.8*math.sin(rise*math.pi),1+3.7*rise,8-5*rise)*rot(.49-.68*rise,0,.27*(1-rise))
		end
		local lift=math.sin(math.pi*t)
		local turn=if dragon then math.sin(t*math.pi*2)*lift else 0
		local pos=a:Lerp(b,t)+v(0,lift*(if dragon then 2.2 else 3.25),0)+direction.RightVector*turn
		if windup then pos+=(direction.ZVector*3+v(0,4.7,0))*(1-t)^3 end
		return cf(pos)*direction*rot(.18*math.cos(t*math.pi),turn*.14,turn*.19)
	end
	local function draw(t)
		local frame=frameAt(t)
		local mandible=frame*cf(0,-1,-.1)*rot(-.18-.61*math.sin(math.max(0,t)*2.65),0,0)
		for p,offset in head do p.CFrame=frame*offset end
		for p,offset in jaw do p.CFrame=mandible*offset end
		local prev=frame.Position
		local camera=workspace.CurrentCamera
		for i,p in segments do
			local bend=if dragon then 2.6*math.sin(8*t-.72*i) else 0
			local pos=frame* v(bend*i/count,math.sin(6*t-.7*i)*i/count*2.1,2.34*i)
			p.CFrame=CFrame.lookAt((prev+pos)*.5,prev)
			-- Keep the wake out of the chase camera on point-blank casts.
			if camera then p.LocalTransparencyModifier=math.clamp(1-(pos-camera.CFrame.Position).Magnitude/9,0,1) end
			prev=pos
		end
	end
	draw(if windup then -.75 else 0)
	model.Parent=workspace
	Debris:AddItem(model,duration+(if windup then 1.15 else .2))
	task.spawn(function()
		while model.Parent and msg.character.Parent do
			local now=workspace:GetServerTimeNow()
			if dragon and (caster:GetAttribute("CombatState")=="Stunned" or caster:GetAttribute("SoulHeld")) then break end
			if windup and charging[caster]==state then
				if state.flight then
					a,b,start=state.flight.origin,state.flight.point,state.flight.at
					if (a-b).Magnitude>.05 then direction=CFrame.lookAt(a,b).Rotation end
					charging[caster]=nil
				elseif now>start+.15 or caster:GetAttribute("GuyCast")~="GuyNight" then break end
			end
			local t=if windup and not state.flight then math.min(-.001,now-start) else math.max(0,(now-start)/duration)
			if t>=1 then break end
			draw(t)
			Run.PreRender:Wait()
		end
		if charging[caster]==state then charging[caster]=nil end
		model:Destroy()
	end)
end
return Beasts
