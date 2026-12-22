-- Run in Studio Edit. A fresh controller tree avoids the Edit require cache.
assert(not game:GetService("RunService"):IsRunning(), "Run in Edit mode")
local client = game.StarterPlayer.StarterPlayerScripts.Client
local c = client.Controllers:Clone()
c.Name = "KatonTest"
c.Parent = client
local camera = workspace.CurrentCamera
local oldView, oldFocus = camera.CFrame, camera.Focus
local fixture = Instance.new("Folder", workspace)
fixture.Name = "KatonTest"
local fx = Instance.new("Folder", fixture)
local caster = Instance.new("Model", fixture)
local origin = Vector3.new(0,1800,0)
local function part(parent, name, at)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Position, p.Parent = name, true, at, parent
	return p
end
local root = part(caster,"HumanoidRootPart",origin)
caster.PrimaryPart = root
local head = part(caster,"Head",origin+Vector3.yAxis*2)
local appearance = Instance.new("Folder",caster)
appearance.Name = "HeroAppearance"
local lip = part(appearance,"Lip",head.Position)
local function look(point)
	camera.CFrame = CFrame.lookAt(point+Vector3.new(0,95,50),point)
	camera.Focus = CFrame.new(point)
end
local frames, checks = 0, 0
local function check(condition, message)
	assert(condition,message)
	checks += 1
end
local S
local ok, result = xpcall(function()
	S = require(c.SasukeSpellEffects)
	local E = require(c.KatonEffects)
	local Visual = require(c.KatonVisual)
	local Madara = require(c.MadaraEffects)
	S.Start(fx,{})
	look(origin)
	local function update(t)
		S.Update(t)
		frames += 1
	end
	local function safe(parent)
		for _,p in parent:GetDescendants() do
			if p:IsA("BasePart") then
				check(p.Anchored and not (p.CanTouch or p.CanQuery or p.CanCollide or p.CastShadow),p.Name.." physics")
				check(p.Position.Magnitude < 5000 and p.Size.Magnitude < 500,"invalid transform")
			end
		end
	end
	local shapes = {"Sun","Jet","Phoenix","Dragon","Spiral","Ward","Black","Ash","Burst","Shuriken"}
	local solid = {Dragon=true,Shuriken=true}
	-- Inspect the actual displayed cel. A moving or rotating plane carrying the
	-- same still image must fail, both with EditableImage and with gradient rows.
	local function cel(anchor,forceFallback)
		local gui=anchor:FindFirstChild("Flame")
		check(gui and gui:IsA("BillboardGui") and gui.Enabled,anchor.Name.." billboard")
		local plane=gui:FindFirstChild("Plane")
		check(plane and plane:IsA("Frame") and plane.BackgroundTransparency==1,anchor.Name.." opaque plane")
		local label=plane:FindFirstChild("BlenderFlow",true) or plane:FindFirstChildWhichIsA("ImageLabel",true)
		if label then
			check(not forceFallback,anchor.Name.." fallback still uses an image")
			check(label.ImageRectSize.X>0 and label.ImageRectSize.Y>0,anchor.Name.." invalid crop")
			return tostring(label.ImageRectOffset),true
		end
		local samples={}
		for _,row in plane:GetDescendants() do
			if row:IsA("UIGradient") then
				if forceFallback and anchor.Name~="Wake" then check(math.abs(row.Parent.BackgroundTransparency-.1)<.001,"gradient alpha") end
				for _,key in row.Transparency.Keypoints do table.insert(samples,tostring(key.Value)) end
				for _,key in row.Color.Keypoints do table.insert(samples,tostring(key.Value)) end
			end
		end
		check(#samples>0,anchor.Name.." missing gradient rows")
		return table.concat(samples,"|"),false
	end
	local cf=CFrame.lookAlong(origin,Vector3.xAxis)
	local size=Vector3.new(4,3,9)
	local function animated(h,forceFallback)
		local first,changed,image
		for _,age in {.1,.17,.24,.35,.49} do
			Visual.draw(h,cf,size,.1,age)
			local name=if solid[h.name] then "Wake" else h.name
			local anchor=h.anchor
			check(anchor and anchor.Name==name and anchor.Parent==fx,h.name.." missing "..name)
			local current,usesImage=cel(anchor,forceFallback)
			image=usesImage
			if first and first~=current then changed=true; break end
			first=current
		end
		check(changed,h.name.." static atlas")
		return image
	end
	local handles = {}
	for _,name in shapes do
		local simple = Visual.new(fx,name,true)
		animated(simple,true)
		check(not simple.mesh and (#simple.parts>0)==(solid[name]==true),"wrong fallback "..name)
		safe(fx)
		Visual.release(simple)
		check(#fx:GetChildren()==0,"fallback leaked "..name)
	end
	for _,name in shapes do table.insert(handles,Visual.new(fx,name)) end
	local ready, deadline = 0, os.clock()+8
	repeat
		task.wait()
		ready=0
		for _,h in handles do
			Visual.draw(h,cf,size,.1,.1)
			if h.mesh then ready+=1 end
		end
	until ready==2 or os.clock()>deadline
	local images=0
	for _,h in handles do
		if animated(h,false) then images+=1 end
		if solid[h.name] then
			check(h.mesh or #h.parts>0,h.name.." missing projectile")
		else
			check(not h.mesh and #h.parts==0,h.name.." unexpected solid flame")
		end
	end
	safe(fx)
	for _,h in handles do Visual.release(h) end
	check(#fx:GetChildren()==0,"recipe pool leaked")
	local Flow=require(c.KatonFlow)
	local strips={"FireBreath","FireLine","FireFront","ObitoRanbu"}
	local started=os.clock()
	local loaded=0
	deadline=os.clock()+8
	repeat
		loaded=0
		for _,id in strips do if Flow.ready(id,5) then loaded+=1 end end
		task.wait()
	until loaded==#strips or os.clock()>deadline
	check(loaded==4,"could not decode the four Blender strips in Studio")
	local loadTime=os.clock()-started
	for _,id in strips do
		local e={id=id,folder=fx}
		local previous=nil
		local seen={}
		for frame=0,59 do
			local tip=origin-Vector3.zAxis*42
			check(Flow.draw(e,origin,tip,(frame+.1)/24,0),"no page for "..id)
			local image=e.flow.image
			check(e.flow.track==id and #e.flow.layers==5,id.." must retain five separate pages")
			check(not seen[image] or seen[image]==image.ImageContent,id.." rebound an active texture")
			seen[image]=image.ImageContent
			check(image.ImageRectOffset==Vector2.new(frame%2*480,math.floor(frame%6/2)*288),id.." crop")
			check((image.ImageContent~=previous)==(frame%6==0),id.." wrong page switch")
			previous=image.ImageContent
		end
		-- The centre is moved towards the eye to prevent floor clipping.
		-- Its screen position must still put the first lit pixel on the lips.
		local gui=e.flow.gui
		local c2=camera:WorldToViewportPoint(origin+gui.StudsOffsetWorldSpace)
		local a2=camera:WorldToViewportPoint(origin)
		local length=Vector2.new(c2.X-a2.X,c2.Y-a2.Y).Magnitude
		check(math.abs(length-gui.Size.X.Offset*.475)<1,id.." detached source")
		Flow.release(e.flow)
	end
	for serial,dir in {Vector3.xAxis, Vector3.new(-3,0,4).Unit, -Vector3.zAxis} do
		if serial==3 then lip:Destroy() end
		local start=serial*5
		S.Message({id="FireBreath",character=caster,position=origin,at=start,duration=4,
			extra={origin=origin,direction=dir,fireSerial=serial,black=serial==2}})
		local firstJet,advanced,pageOne
		for frame=0,479 do
			local age=frame/120
			head.Position=origin+Vector3.yAxis*(2+.15*math.sin(age*9))
			if lip.Parent then lip.Position=head.Position-Vector3.yAxis*.28+dir*(.64+.12*math.sin(age*4)) end
			update(start+age)
			local jet=fx.FireBreath:FindFirstChild("Jet")
			if frame>2 then
				check(jet and jet:IsA("Part") and jet.Transparency==1,"missing breath anchor")
				if frame==11 or frame==85 then
					local label=jet:FindFirstChild("BlenderFlow",true)
					check(label and label.ImageRectSize==Vector2.new(480,288),"missing full resolution strip")
					if frame==11 then
						check(label.ImageRectOffset==Vector2.new(0,288),"incorrect 24 fps crop")
						pageOne=label.ImageContent
					else
						check(label.ImageContent~=pageOne,"page transition missing")
					end
				end
				local mouth=jet.Position
				local face=if lip.Parent then lip else head
				check(math.abs(mouth.Y-face.Position.Y)<.001,"mouth height")
				check((mouth-head.Position):Dot(dir)>=.649,"inside head")
				check((mouth-face.Position):Dot(dir)>=.014,"behind lips")
				check(jet.Flame.StudsOffsetWorldSpace:Dot(dir)>0,"jet points back at caster")
				if not advanced and frame%7==0 then
					local current=cel(jet,false)
					advanced=firstJet and current~=firstJet
					firstJet=current
				end
			end
			if frame==120 then
				safe(fx)
				check((fx.FireBreath:FindFirstChild("Black")~=nil)==(serial==2),"wrong variation")
				look(origin+Vector3.xAxis*1500)
				update(start+age)
				check(not fx:FindFirstChild("FireBreath"),"offscreen draw")
				look(origin)
			end
		end
		check(advanced,"breath did not advance its atlas during spell updates")
		update(start+4)
		check(#fx:GetChildren()==0,"leaked channel")
	end
	local function play(id, token)
		E.message({id=id,at=20,duration=3,origin=origin,character=caster,victim=caster,
			position=origin+Vector3.xAxis*90,token=token},fx)
	end
	caster:SetAttribute("ObitoBarrierUntil",23)
	caster:SetAttribute("ObitoChannelUntil",23)
	for i,id in {"FireLine","FireFront","Ash","ObitoRanbu","ObitoBarrier","FlameShot","FireBreath","FireLine","FireFront","FireBreath"} do
		play(id,i)
	end
	update(20)
	update(20.4)
	check(#fx:GetChildren()==10,"ten simultaneous effects")
	for _,id in strips do
		check(fx[id]:FindFirstChild("BlenderFlow",true),"missing full strip for "..id)
	end
	safe(fx)
	E.message({id="FireEnd",character=caster,token=6,position=origin,at=20.5},fx)
	E.message({id="FireEnd",character=caster,token=1,position=origin,at=20.5},fx)
	caster:SetAttribute("ObitoBarrierUntil",0)
	update(20.55)
	check(fx.FlameShot:FindFirstChild("Burst") and not fx:FindFirstChild("ObitoBarrier"),"impact or ward cancellation")
	update(20.8)
	check(#fx:GetChildren()==7,"token isolation")
	for i=1,140 do update(20.8+i/60) end
	check(#fx:GetChildren()==0,"overlapping casts leaked")
	for n=1,14 do
		S.Message({id="Projectile",character=caster,position=origin,at=30,duration=1.33,
			extra={spell="PhoenixFlowers",fan=true,serial=n,finish=origin+Vector3.xAxis*62}})
	end
	update(30.31)
	check(#fx:GetChildren()==14 and fx.Projectile:FindFirstChild("Shuriken") and fx.Projectile:FindFirstChild("Jet") and fx.Projectile:FindFirstChild("Wake"),"missing fan or wake")
	S.Message({id="ProjectileEnd",character=caster,extra={serial=5}})
	check(#fx:GetChildren()==13,"cancelled wrong blade")
	update(32)
	for _,duration in {1,4.5} do
		S.Message({id="KirinPrepare",character=caster,position=origin,at=33,duration=duration})
		update(33.62)
		check(fx.KirinPrepare:FindFirstChild("Dragon") and fx.KirinPrepare:FindFirstChild("Wake"),"sky launch or wake")
		if duration>4 then
			check(fx.KirinPrepare:FindFirstChild("Jet"),"missing sky trail")
			update(34.3)
			check(fx.KirinPrepare:FindFirstChild("Ash"),"missing cloud")
		end
		S.Message({id="KirinPrepareEnd",character=caster})
		check(#fx:GetChildren()==0,"cancelled sky launch leaked")
	end
	S.Message({id="BlackBurn",character=caster,position=origin,at=40,duration=10,extra={fireSerial=55,target=caster}})
	check(fx:FindFirstChild("BlackBurn"),"burn")
	S.Message({id="FireEnd",character=caster,extra={fireSerial=55}})
	check(#fx:GetChildren()==0,"extinguished burn")
	local token="katon-test/yasaka/1"
	Madara.play({id="Magatama",origin=origin,character=caster,position=origin+Vector3.xAxis*10,
		duration=2,at=workspace:GetServerTimeNow(),token=token})
	check(workspace:FindFirstChild("MadaraMagatama"),"bead")
	Madara.play({id="FireEnd",character=caster,token=token})
	check(not workspace:FindFirstChild("MadaraMagatama"),"Yasaka flew past impact")
	return {frames=frames,checks=checks,meshes=ready,images=images,recipes=#shapes,strips=loaded,loadSeconds=loadTime}
end,debug.traceback)
if S then S.Clear() end
fixture:Destroy()
c:Destroy()
camera.CFrame,camera.Focus=oldView,oldFocus
if not ok then error(result) end
return result
