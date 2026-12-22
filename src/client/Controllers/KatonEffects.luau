--!strict
-- Shared channel, travelling dragon and barrier choreography. Called by the
-- existing spell update; no per-cast frame listeners or delayed cleanup.
local Shared=game.ReplicatedStorage.Shared
local Camera=require(Shared.Combat.CombatCameraRules)
local Fire=require(Shared.Abilities.SasukeFireRules)
local K=require(Shared.Abilities.MadaraKaton)
local Footprint=require(Shared.Abilities.KatonFootprint)
local Visual=require(script.Parent.KatonVisual)
local Flow=require(script.Parent.KatonFlow)
local Boundary=require(script.Parent.KatonBoundary)
local Visibility=require(script.Parent.KamuiVisibility)
local player=game:GetService("Players").LocalPlayer
local V,up,rot=Vector3.new,Vector3.yAxis,CFrame.Angles
local sin,cos,pi=math.sin,math.cos,math.pi
local Effects={}
local active:{any}={}
local kinds={FireBreath=true,FireLine=true,FireFront=true,Ash=true,FlameShot=true,ObitoRanbu=true,ObitoBarrier=true}

local function remove(i:number)
	local e=active[i]
	if e.boundary then Boundary.release(e.boundary) end
	if e.flow then Flow.release(e.flow) end
	for _,h in e.handles do Visual.release(h) end
	e.folder:Destroy()
	table.remove(active,i)
end
function Effects.clear()
	for i=#active,1,-1 do remove(i) end
end

local function frontOfFace(e:any,dir:Vector3):Vector3
	local head=e.head
	if not head or not head.Parent then return e.source end
	local lip=e.lip
	if lip and lip.Parent then
		return lip.Position+dir*math.max(.015,.65-(lip.Position-head.Position):Dot(dir))
	end
	return head.Position+dir*.65
end

local function elevation(model:Model):number
	local h=model:FindFirstChildOfClass("Humanoid")
	local root=model:FindFirstChild("HumanoidRootPart")
	if h and root and root:IsA("BasePart") then return h.HipHeight+root.Size.Y*.5-.15 end
	return 2.5
end

function Effects.message(m:any,parent:Instance):boolean
	if m.id=="FireEnd" then
		local token=m.token or (m.extra and m.extra.fireSerial)
		if token~=nil then
			for i=#active,1,-1 do
				local e=active[i]
				if e.token==token and e.model==m.character then
					if e.id=="FlameShot" and m.position and e.folder.Parent then
						e.impact=m.position
						e.stop=m.at+.23
						e.at=m.at
						e.token=nil
					else remove(i) end
				end
			end
		end
		return true
	end
	if not kinds[m.id] then return false end
	local model=m.character
	if not model or not model.Parent or (m.id=="ObitoBarrier" and not m.victim) then return true end
	local id=m.id
	local extra=m.extra or {}
	local origin:Vector3=m.origin or extra.origin
	local aim:Vector3=extra.direction or m.position-origin
	if aim.Magnitude<.001 then aim=model:GetPivot().LookVector end
	aim*=V(1,0,1)
	local dir=if aim.Magnitude>.001 then aim.Unit else -Vector3.zAxis
	local at=m.at or workspace:GetServerTimeNow()
	local appearance=model:FindFirstChild("HeroAppearance")
	local folder=Instance.new("Folder")
	folder.Name=id
	local ward=if id=="ObitoBarrier" then m.victim else nil
	local e:any={id=id,at=at,stop=at+m.duration,duration=m.duration,token=m.token or extra.fireSerial,life=m.life,
		model=model,ward=ward,head=model:FindFirstChild("Head"),lip=appearance and appearance:FindFirstChild("Lip"),
		source=if extra.origin then m.position else origin+up*1.55+dir*.65,origin=origin,finish=m.position,
		drop=elevation(ward or model),dir=dir,folder=folder,parent=parent,black=extra.black,handles={}}
	if id~="FlameShot" then e.boundary=Boundary.new(folder,id) end
	if id=="ObitoRanbu" or ward then
		e.owner=ward or model
		e.attribute=if ward then "ObitoBarrierUntil" else "ObitoChannelUntil"
	end
	table.insert(active,e)
	return true
end

-- Allocate a layer on first visibility. The folder can leave the camera and
-- re-enter at the correct phase without rescheduling or restarting anything.
local function draw(e:any,i:number,name:string,cf:CFrame,size:Vector3,alpha:number)
	local h=e.handles[i]
	if not h then
		if alpha>=1 then return end
		h=Visual.new(e.folder,name)
		e.handles[i]=h
	end
	Visual.draw(h,cf,size,alpha,e.age+i*.137)
end
local function flowing(e:any,mouth:Vector3,tip:Vector3,age:number,fade:number):boolean
	if not Flow.draw(e,mouth,tip,age,fade) then return false end
	if not e.usingFlow then
		e.usingFlow=true
		for i,h in e.handles do
			if h.name~="Black" then Visual.release(h); e.handles[i]=nil end
		end
	end
	return true
end
local function bridge(e:any,a:Vector3,b:Vector3,width:number,roll:number,alpha:number)
	local delta=b-a
	if delta.Magnitude<.01 then
		if e.handles[1] then Visual.draw(e.handles[1],CFrame.identity,Vector3.one,1) end
		return
	end
	local cf=CFrame.lookAlong((a+b)*.5,delta)*rot(0,0,roll)
	draw(e,1,"Jet",cf,V(width,width*.82,delta.Magnitude),alpha)
end

local function breath(e:any,age:number,ground:Vector3,fade:number,light:boolean)
	local dir:Vector3=e.dir
	local mouth=frontOfFace(e,dir)
	local front=e.id=="FireFront"
	local normal=e.id=="FireBreath"
	local t=math.clamp(age/.16,0,1)
	local rise=t*t*(3-2*t)
	local pulse=sin(age*15)
	local tick=math.max(1,math.floor(age/K.Tick))
	local depth,radius,span
	if normal then
		local far=Fire.BreathCircles[#Fire.BreathCircles]
		local hold=math.clamp((age-.94)/.13,0,1)
		depth=(Fire.front(math.min(age,1))*(1-hold)+far[1]*hold)/16
		radius=(Fire.radius(age)*(1-hold)+far[2]*hold)/16
		span=radius*.61
	else
		local forward,lateral,r=K.zone(front,tick,if front then 3 else 1)
		depth,radius=forward/16,r/16
		span=if front then (r+lateral)/16 else radius*.63
	end
	local reach=math.max(.02,(e.origin+dir*depth-mouth):Dot(dir))*rise
	local width=math.min(reach*.88,(if normal then radius*.73 else radius*.44)*rise)
	local focus=mouth+dir*reach
	focus+=up*((ground.Y+2.4+width*.13-mouth.Y)*rise)
	local tip=if normal or front then focus else focus+dir*(radius*.42*rise)
	local full=flowing(e,mouth,tip,age,fade)
	if full and not e.black then return end
	if not full then
		bridge(e,mouth,focus,math.max(.06,width*(if normal then .65 else 1.25)),age*3.4,.1+.46*fade)
	end
	local axis=CFrame.lookAlong(focus,dir)
	local side=axis.RightVector
	if normal then
		-- A round rolling front with a trailing mantle, then skimming tongues.
		local length=math.min(reach*1.28,width*1.73)
		if not full then
			draw(e,2,"Sun",axis*CFrame.new(0,0,length*.18)*rot(0,0,age*2.7),
				V(width*(1+.035*pulse),width*.72,length),.065+.78*fade)
		end
		if e.black then
			-- The cool fringe distinguishes the cast. The actual three ground
			-- fires arrive separately, exclusively on authoritative area events.
			for j=-1,2 do
				local phase=age*3.2+j*pi*.5
				local point=focus+side*(width*.36*cos(phase))-dir*(width*.34*sin(phase))+up*width*.11
				local scale=width*.43
				local cam=workspace.CurrentCamera
				if full and cam and e.coronaCenter then
					local view=cam.CFrame
					scale=e.coronaScale
					point=e.coronaCenter
						+(view.RightVector*(1.55*cos(phase))+view.UpVector*(1.32*sin(phase)))*scale
				end
				draw(e,20+j,"Black",CFrame.new(point)*rot(-.32,j+age,0),
					V(scale*1.32,scale*1.92,scale),.045+.95*fade)
			end
		end
	else
		-- Messhitsu fans out along the ground. Mekkyaku forks into two wings
		-- which curl outwards at the leading edge of the advancing wall.
		for j=-1,1,2 do
			local curl=sin(9*age+j)*.035
			local flank=focus+side*(j*span*((if front then .52 else .34)+curl)*rise)
				+dir*((if front then 0 else radius*.18)*rise)
			local v=flank-mouth
			local cf=if v.Magnitude>.01 then CFrame.lookAlong((mouth+flank)*.5,v) else axis
			draw(e,if j<0 then 2 else 3,"Jet",cf*rot(0,0,j*age*2.8),
				V(width*(if front then 2.18 else 1.52),width*.61,v.Magnitude),.21+.56*fade)
		end
	end
	if full then return end
	local count=if front then 11 elseif normal then 5 else 7
	local power=math.clamp((age-.08)/.32,0,1)
	for i=1,count do
		local k=(i-1)*2/(count-1)-1
		local phase=(age*1.67+i*.382)%1
		local crest=sin(phase*pi)
		-- Keep a continuous crest across the wall. The low wave breaks
		-- along the ground, while the ball sheds isolated embers.
		local distance=if front then (.02+.11*phase-.23*k*k)
			elseif normal then (.18+.46*phase-.34*k*k)
			else (.14+.16*phase-.29*k*k)
		local point=ground+dir*(depth+radius*distance)*rise+side*(span*k*.89*rise)
		local h=(if front then 15.6 elseif normal then 5.15 else 8.6)*(1+.22*sin(13*age+i*2))*power*(.63+.48*crest)
		local w=span*(if front then .38 elseif normal then .39 else .54)*power*(.78+.25*crest)
		local alpha=.1+.38*(1-crest)+fade*.73
		if light and i%2==0 then alpha=1 end
		draw(e,i+5,"Burst",CFrame.lookAlong(point+up*(h*.41),dir)*rot(.38,phase*1.3,-k*.22),V(w,h,if normal then w else w*1.35),alpha)
	end
end

local function ranbu(e:any,age:number,fade:number)
	local dir:Vector3=e.dir
	-- A knockback cannot drag the original server channel across the map.
	local mouth=frontOfFace(e,dir)
	if (mouth-e.source).Magnitude>1.5 then mouth=e.source end
	local lane=Footprint.at(e.id,age).lane
	local depth=if lane then lane.finish else 0
	-- The reference coil widens while travelling. Interpolate inside the
	-- last authorised step so the tip never leads the server's last node.
	if lane then
		local step=(age-.12)/.2
		local previous=Footprint.at(e.id,math.max(0,age-.2)).lane
		local from=if previous then previous.finish else 0
		depth=from+(depth-from)*math.clamp((step%1)*1.4,0,1)
	end
	if flowing(e,mouth,mouth+dir*depth,age,fade) then return end
	-- Each knot travels outwards on a widening helix, then dissipates.
	-- Separate world positions provide parallax without a rotating solid tube.
	local reach=math.max(.04,depth)
	local radius=math.min(reach*.35,13.8)
	local cf=CFrame.lookAlong(mouth,dir)
	bridge(e,mouth,mouth+dir*reach,radius*1.02,0,.22+fade*.76)
	local count=if #active>4 then 8 else 14
	for i=1,14 do
		local t=((i-1)/count+age*.78)%1
		local turn=t*2*pi*1.47-age*5.4
		local r=radius*(.14+.86*t)
		local offset=Vector3.new(cos(turn)*r,sin(turn)*r*.66,-reach*t)
		local w=math.min(1.1+r*.82,reach*t*.99)
		local strength=math.min(1,t*13,(1-t)*7)
		local v=dir*reach+(cf.RightVector*(-sin(turn))+cf.UpVector*cos(turn)*.66)*r*8
		local pos=cf:PointToWorldSpace(offset)
		local frame=if v.Magnitude>.01 then CFrame.lookAlong(pos,v) else cf
		draw(e,i+1,"Spiral",frame,V(w,w,w*2.3),
			if i>count then 1 else 1-.94*strength*(1-fade))
	end
end

local function field(e:any,age:number,ground:Vector3,fade:number,light:boolean)
	local ash=e.id=="Ash"
	local radius=if ash then K.ashRadius(math.floor(age/K.Tick))/16 else Footprint.at(e.id,age).arcs[1].circle.r
	local rise=math.clamp(age/.19,0,1)
	if ash then
		-- Hot dust only burns while expanding. Keep the middle open after it settles.
		local hot=math.clamp(1-age/(21*K.Tick),0,1)
		local mouth=frontOfFace(e,e.dir)
		local diff=e.dir*radius*.54
		draw(e,1,"Ash",CFrame.lookAlong(mouth+diff*.5,e.dir),V(radius*.28,4,diff.Magnitude),1-hot*.52)
		for i=1,16 do
			local a=i*pi/8+.43*age
			local distance=radius*(.59+.15*cos(7*i)+.052*sin(4*age+i))
			local point=ground+V(cos(a),0,sin(a))*distance
			local w=radius*(.88+.09*sin(3*age+i))
			local skip=light and i%2==0
			draw(e,i+1,"Ash",CFrame.new(point+up*1.45)*rot(0,a,0),V(w,w*(.73+.12*sin(age*8+i)),w),
				if skip then 1 else .29+.71*fade)
			draw(e,i+17,"Burst",CFrame.new(point+up)*rot(0,-a,0),V(w*.36,w*.43,w*.36),if light then 1 else 1-.87*hot)
		end
	else
		-- Leave the inside of the red enclosure clear for the protected unit.
		for i=1,20 do
			local a=i*pi/10+age*.22
			local h=rise*radius*(.68+.135*sin(age*8+i))
			local center=ground+V(cos(a),0,sin(a))*radius*(.86+.026*sin(i*5+age*4))
			draw(e,i,"Ward",CFrame.new(center+up*h*.39)*rot(0,-a,0),
				V(3.45,h,radius*.51),if light and i%2==0 then 1 else .08+.92*fade)
		end
	end
end

local function projectile(e:any,age:number)
	if e.impact then
		draw(e,1,"Dragon",CFrame.identity,Vector3.one,1)
		local t=math.min(1,age/.23)
		local width=3+5*t
		draw(e,2,"Burst",CFrame.new(e.impact)*rot(0,t,0),V(width,6-4*t,width),t)
		if e.handles[3] then Visual.draw(e.handles[3],CFrame.identity,Vector3.one,1) end
		return
	end
	local t=age/e.duration
	local expand=math.clamp(age/.13,0,1)
	local point=frontOfFace(e,e.dir):Lerp(e.origin:Lerp(e.finish,t),expand)
	local size=(.24+.76*expand)*(1+.035*sin(age*19))
	local cf=CFrame.lookAlong(point,e.dir)*CFrame.new(0,0,2.35*size)*rot(.02*sin(age*13),0,.09*sin(age*18))
	local fade=math.clamp((t-.92)/.08,0,1)
	draw(e,1,"Dragon",cf,V(5.2,4.3,10.6)*size,fade)
	local length=math.min((point-e.origin).Magnitude,14*size)
	draw(e,3,"Jet",cf*CFrame.new(0,0,length*.5+1.4*size),V(4*size,3*size,length),fade)
end


local function expired(e:any,now:number):boolean
	if now>=e.stop or not e.model.Parent or (e.life and e.model:GetAttribute("LifeId")~=e.life) then return true end
	if e.owner then
		if not e.owner.Parent then return true end
		local untilAt=e.owner:GetAttribute(e.attribute)
		-- Attribute replication may follow the reliable start event.
		if untilAt and math.abs(untilAt-e.stop)<.18 then e.confirmed=true
		elseif e.confirmed or now-e.at>.32 then return true end
	end
	if e.id~="FlameShot" then
		local h=e.model:FindFirstChildOfClass("Humanoid")
		if h and h.Health<=0 then return true end
	end
	return false
end

function Effects.update(now:number)
	if #active==0 then return end
	local view=Camera.view(workspace.CurrentCamera)
	local light=#active>4
	for i=#active,1,-1 do
		local e=active[i]
		if expired(e,now) then remove(i);continue end
		local age=math.max(0,now-e.at)
		e.age=age
		local center:Vector3=if e.ward then e.ward:GetPivot().Position else e.origin
		local point:Vector3=if e.id=="FlameShot" then e.impact or e.origin:Lerp(e.finish,age/e.duration) else center
		local visible=if e.id=="FlameShot" then Camera.intersects(view,point,11)
			elseif e.ward then Camera.intersects(view,point,16) and (not player or not Visibility.hidden(e.ward))
			elseif e.id=="Ash" then Camera.intersects(view,point,40)
			else Camera.crosses(view,center,center+e.dir*106,52)
		if not visible then
			if e.folder.Parent then e.folder.Parent=nil end
			continue
		end
		if e.folder.Parent~=e.parent then e.folder.Parent=e.parent end
		local fade=math.clamp(1-(e.stop-now)/.18,0,1)
		local ground=center-up*e.drop
		if e.boundary then Boundary.update(e.boundary,ground,e.dir,age) end
		if e.id=="FlameShot" then projectile(e,age)
		elseif e.id=="ObitoRanbu" then ranbu(e,age,fade)
		elseif e.ward or e.id=="Ash" then field(e,age,ground,fade,light)
		else breath(e,age,ground,fade,light) end
	end
end
return Effects
