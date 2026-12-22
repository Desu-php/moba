--!strict
-- A continuous, solid Arena supports the fight. These vertex-painted sheets
-- follow the route in ValleyPlan without adding a stair or a targeting surface.
local Assets = game:GetService("AssetService")
local Plan = require(game:GetService("ReplicatedStorage").Shared.Game.ValleyPlan)
local V = Vector3.new
local rgb = Color3.fromRGB
local Surface = {}

-- Branches reach the shop fronts, then join the original paved courts.
-- Both the painted ground and the low-memory version use this street plan.
local function streets(side: number, draw: (Vector3,Vector3,number)->())
	for _,bank in {-1,1} do
		for _,street in Plan.Streets do
			local row=street.route
			for i=2,#row do
				local a,b=row[i-1],row[i]
				draw(V(side*a[1],0,bank*a[2]),V(side*b[1],0,bank*b[2]),street.width)
			end
		end
	end
end

-- Shared between painted and reduced terrain. Stop at the water line.
local function trails(side: number, draw: (Vector3,Vector3,number)->())
	for _,trail in Plan.Trails do
		if math.sign(trail[1][1])~=side then continue end
		for i=2,#trail do
			local a,b=trail[i-1],trail[i]
			draw(V(a[1],0,a[2]),V(if b[1]==0 then side*18 else b[1],0,b[2]),Plan.TrailWidth)
		end
	end
end

local function decor(part: BasePart, parent: Instance)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow, part.Material = false, Enum.Material.SmoothPlastic
	part.Parent = parent
end

local function simple(parent: Instance, origin: Vector3)
	local function patch(cf: CFrame, size: Vector3, color: Color3, name: string)
		local part = Instance.new("Part")
		part.Name, part.Size, part.CFrame, part.Color = name, size, CFrame.new(origin)*cf, color
		decor(part, parent)
	end
	for i = 2, #Plan.Route do
		local a,b = Plan.Route[i-1],Plan.Route[i]
		local p,q = V(a[1],.018,a[2]),V(b[1],.018,b[2])
		local w = if p.X==0 or q.X==0 then Plan.LaneWidth+8 else Plan.LaneWidth
		patch(CFrame.lookAt((p+q)/2,q),V(w,.05,(q-p).Magnitude+1),rgb(208,174,125),"Track")
	end
	for _,side in {-1,1} do
		streets(side,function(a,b,width)
			local at=(a+b)*.5+V(0,.054,0)
			patch(CFrame.lookAlong(at,b-a),V(width,.04,(a-b).Magnitude+.8),if side<0 then rgb(198,165,120) else rgb(147,136,132),"Street")
		end)
	end
	for _,side in {-1,1} do
		trails(side,function(a,b,width)
			patch(CFrame.lookAlong((a+b)*.5+V(0,.048,0),b-a),V(width,.04,(a-b).Magnitude+2),rgb(159,148,104),"ForestTrail")
		end)
	end
	-- Show hand-painted camp positions even without editable meshes.
	for i,p in Plan.Camps do
		if i==#Plan.Camps then break end
		for j=0,11 do
			local turn=CFrame.new(p[1],.11,p[2])*CFrame.Angles(0,j*math.pi/6,0)
			patch(turn*CFrame.new(0,0,9),V(3.9,.05,1.1),if p[2]<0 then rgb(221,184,105) else rgb(137,191,155),"CampRim")
		end
	end
	for z = -Plan.RiverReach,Plan.RiverReach,8 do
		local x = Plan.riverCenter(z)
		patch(CFrame.new(x,.05,z),V(Plan.riverHalfWidth(z)*2,.06,8.1),rgb(65,165,170),"Ford")
	end
	for k=1,24 do
		if k%7==1 then continue end
		local turn = CFrame.Angles(0,k*math.pi/12,0)
		patch(turn*CFrame.new(0,.116,10),V(2.4,.05,1.3),rgb(148,170,151),"BrokenSeal")
	end
end

type Sheet = { poly: ({Vector3},Color3,Color3?)->(), finish: (string)->() }
local function sheet(parent: Instance, origin: Vector3, mesh: EditableMesh, xOffset: number): Sheet
	local normal = mesh:AddNormal(Vector3.yAxis)
	local indices: {[Vector3]: number} = {}
	local colors: {[Color3]: number} = {}
	local offset=V(xOffset,0,0)
	local pivot=origin+offset
	local function vertex(p: Vector3): number
		local index = indices[p]
		if index then return index end
		local id = mesh:AddVertex(p-offset)
		indices[p] = id
		return id
	end
	local function paint(color: Color3)
		if not colors[color] then colors[color]=mesh:AddColor(color,1) end
		return colors[color]
	end
	local function poly(points: {Vector3}, color: Color3, far: Color3?)
		local one,two = paint(color),paint(far or color)
		local p = points[1]
		local a = vertex(p)
		for i=3,#points do
			local q,r = points[i-1],points[i]
			local winding = (q-p):Cross(r-p).Y
			if math.abs(winding)<1e-5 then continue end
			local b,c = vertex(q),vertex(r)
			local inner = if i==3 then one else two
			local f = if winding>0 then mesh:AddTriangle(a,b,c) else mesh:AddTriangle(a,c,b)
			mesh:SetFaceNormals(f,{normal,normal,normal})
			mesh:SetFaceColors(f,if winding>0 then {one,inner,two} else {one,two,inner})
		end
	end
	local function finish(name: string)
		local status,content=Assets:CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(status==Enum.CreateContentResult.Success and content,"valley surface bake")
		-- The silhouette alone is enough to simplify the roads. On the
		-- river automatic LOD collapses the coloured bands to the sand rim.
		local fidelity=if name=="Shallows" then Enum.RenderFidelity.Precise else Enum.RenderFidelity.Automatic
		local p=Assets:CreateMeshPartAsync(content,{CollisionFidelity=Enum.CollisionFidelity.Box,RenderFidelity=fidelity})
		p.Name,p.Color,p.Position = name,Color3.new(1,1,1),pivot
		decor(p,parent)
	end
	return {poly=poly,finish=finish}
end

local function detail(s: Sheet, rng: Random)
	local function line(a: Vector3,b: Vector3,width: number, color: Color3, taper: number?)
		local d=(b-a).Unit:Cross(Vector3.yAxis)*width*.5
		s.poly({a+d,a-d,b-d*(taper or 1),b+d*(taper or 1)},color)
	end
	local function patch(p: Vector3,x: number,z: number,color: Color3)
		local points = {}
		for k=1,7 do
			local angle = k*math.pi*2/7
			local radius = rng:NextNumber(.78,1.1)
			table.insert(points,p+V(math.cos(angle)*x,0,math.sin(angle)*z)*radius)
		end
		s.poly(points,color)
	end
	local function arc(center: Vector3, start: number, stop: number, r: number, w: number, color: Color3)
		local n=math.max(2,math.ceil((stop-start)*r*.93))
		local function at(a: number,d: number)
			return center+V(math.cos(a)*d,0,math.sin(a)*d)
		end
		for i=1,n do
			local a,b=start+(stop-start)*(i-1)/n,start+(stop-start)*i/n
			s.poly({at(a,r),at(b,r),at(b,r+w),at(a,r+w)},color)
		end
	end
	return line,patch,arc
end

local function fields(s: Sheet, rng: Random, first: number, last: number)
	local line,patch,arc=detail(s,rng)
	local lane,trim = rgb(206,170,124),rgb(178,147,103)
	local side=math.sign(first+last)
	local tower=if side<0 then Plan.Towers.Blue else Plan.Towers.Red
	local village=Plan.VillageStartX
	local function flare(x: number): number
		return math.max(0,1-math.abs(x)/(.6*math.abs(tower[1])))*7
	end
	local points = {} :: {Vector3}
	for x=first,last,5 do
		local east = math.clamp((x+72)/144,0,1)
		local green = rgb(113,143,75):Lerp(rgb(117,125,106),east)
		local dark = rgb(68,109,72):Lerp(rgb(73,83,93),east)
		local dust = lane:Lerp(rgb(181,157,134),east)
		local z = Plan.centerZ(x)
		local width = Plan.LaneWidth/2+flare(x)+math.sin(x*.13)*.9
		local edge = Plan.halfWidth(x)
		local offsets = {-edge-24,-edge+2,z-width-7,z-width-2,z-width+1,z-width+5,z,z+width-5,z+width-1,z+width+2,z+width+7,edge-2,edge+24}
		local palette={dark,dark,green,green,trim,dust,dust,dust,trim,green,green,dark,dark}
		local row = {} :: {Vector3}
		for i,offset in offsets do
			local noise=if i==1 or i==13 then 0 else rng:NextNumber(-1.25,1.25)
			row[i]=V(x,.024,offset+noise)
			if x>first and i>1 and math.abs(x-2.5)>15 then
				local tone=rng:NextNumber(0,if i==7 or i==8 then .026 else .057)
				s.poly({points[i-1],row[i-1],row[i],points[i]},palette[i-1]:Lerp(dark,tone),palette[i]:Lerp(dark,tone))
			end
		end
		points=row
	end
	-- Preserve the density of grass and worn paint as the lane changes length.
	for _=1,math.round((last-first)*1.08) do
		local x=rng:NextNumber(first,last)
		if math.abs(x)<25 or math.abs(x)>Plan.CourtyardX-5 then continue end
		local bank=if rng:NextNumber()>.5 then 1 else -1
		local t=rng:NextNumber()
		local d = 10+flare(x)+t*15
		local p = V(x,rng:NextNumber(.034,.053),Plan.centerZ(x)+bank*d)
		local grass = if x<0 then rgb(133,151,75) else rgb(129,130,108)
		local sand = if x<0 then rgb(195,159,110) else rgb(170,147,122)
		patch(p,rng:NextNumber(.5,3.4),rng:NextNumber(.22,1.2),if t>.64 then grass else sand)
	end
	for _=1,math.round((last-first)*.19) do
		local x=rng:NextNumber(first,last)
		if math.abs(x)<25 or math.abs(x)>Plan.CourtyardX-6 then continue end
		local p=V(x,.065,Plan.centerZ(x)+rng:NextNumber(-12,12))
		local color=if x<0 then rgb(199,160,114) else rgb(177,149,126)
		line(p,p+V(rng:NextNumber(1,6),0,rng:NextNumber(-.5,.5)),rng:NextNumber(.06,.26),color,.13)
	end
	-- Moss shoulders and sand rims guide both flanks. Keep the bright
	-- central road wider than every neutral approach.
	local sand=if side<0 then rgb(177,161,103) else rgb(155,145,119)
	local moss=if side<0 then rgb(94,121,66) else rgb(91,105,92)
	trails(side,function(a,b,width)
		local delta=(b-a).Unit
		local flank=delta:Cross(Vector3.yAxis)
		local p,q=a-delta*1.45+V(0,.07,0),b+delta*1.45+V(0,.07,0)
		line(p,q,width+3,moss)
		line(p+V(0,.018,0),q+V(0,.018,0),width,sand:Lerp(moss,.41),.97)
		line(p+V(0,.035,0),q+V(0,.035,0),width*.72,sand,.96)
		for j=1,5 do
			local at=p:Lerp(q,j/6)+flank*rng:NextNumber(-4.5,4.5)+V(0,.049,0)
			patch(at,rng:NextNumber(.6,1.9),rng:NextNumber(.36,.76),sand:Lerp(moss,rng:NextNumber(.1,.45)))
		end
	end)
	for _,camp in Plan.Camps do
		if math.sign(camp[1])~=side then continue end
		local c=V(camp[1],.118,camp[2])
		local ink=rgb(77,91,71)
		local trimColor=if camp[2]<0 then rgb(221,184,105) else rgb(137,191,155)
		patch(c,15,15,moss)
		patch(c+V(0,.016,0),13,13,sand:Lerp(moss,.22))
		for j=0,7 do
			local a=j*math.pi/4
			arc(c+V(0,.034,0),a+.04,a+.69,8.5,1.06,ink)
			arc(c+V(0,.05,0),a+.06,a+.65,8.74,.58,trimColor)
			local tip=V(math.cos(a),0,math.sin(a))
			local mid=c+V(0,.06,0)
			line(mid+tip*7.9,mid+tip*9.95,.97,ink,.16)
		end
	end
	-- Stone streets meet the lane between the ford and each village.
	local pavingColor=if side<0 then rgb(205,177,129) else rgb(154,143,137)
	local rim=if side<0 then rgb(157,131,90) else rgb(99,99,105)
	streets(side,function(a,b,width)
		local v=(b-a).Unit
		local flank=v:Cross(Vector3.yAxis)
		local p,q=a-v*1.32+V(0,.125,0),b+v*1.32+V(0,.125,0)
		line(p,q,width+1.4,rim)
		line(p+V(0,.023,0),q+V(0,.023,0),width,pavingColor)
		for i=2,math.floor(((a-b).Magnitude-2)/3) do
			local x=p+v*(i*3)+V(0,.047,0)
			local deck=if i%3==0 then .33 else .21
			for _,sign in {-1,1} do
				local stone=x+flank*(width*.5+.31)*sign
				line(stone,stone+v*2.65,.82,rim:Lerp(pavingColor,.53))
				line(x+flank*sign*.15,x+flank*(width*.5-.14)*sign,deck,pavingColor:Lerp(rim,.47))
			end
		end
	end)
	-- The main road fans out into a single paved square. Cover the ends
	-- of the side streets so the forks join without overlapping curbs.
	local function corner(x:number,z:number)
		return V(side*(village+x),.21,z)
	end
	local square=pavingColor:Lerp(if side<0 then rgb(245,210,143) else rgb(149,156,178),.48)
	s.poly({corner(-3,-4),corner(4,-10),corner(31,-16),corner(51,-13),
		corner(51,13),corner(31,16),corner(4,10),corner(-3,4)},pavingColor,square)
	local inset=V((village+21)*side,.26,0)
	for i=0,11 do
		local a=i*math.pi/6
		arc(inset,a,a+.49,8.9,.92,rim:Lerp(square,.48))
		arc(inset,a,a+.49,7.95,.24,rim)
	end
	local ink=if side<0 then rgb(168,118,75) else rgb(114,80,87)
	for i=0,3 do
		local a=i*math.pi/2
		local f=V(math.cos(a),0,math.sin(a))
		local r=f:Cross(Vector3.yAxis)
		s.poly({inset+f*1.4,inset+f*3+r*1.38,inset+f*6.7,inset+f*3-r*1.38},ink,ink:Lerp(square,.38))
	end
	for _,mid in {37,math.abs(tower[1])} do
		local m=mid*side
		local z=Plan.centerZ(m)
		for row=-4,4 do
			for col=-4,4 do
				if rng:NextNumber() < (if m==tower[1] then .15 else .29) + math.abs(col)*.065 then continue end
				local a=V(m+col*4.6+(row%2)*2.3,.076+rng:NextNumber(0,.012),z+row*3.15)
				if math.abs(a.X)<24 then continue end
				local color=rgb(166,153,130):Lerp(rgb(222,201,166),rng:NextNumber(.12,.86))
				if side>0 then color=color:Lerp(rgb(141,145,151),.48) end
				local cut=rng:NextNumber(.1,.78)
				local paving={a+V(-2,0,-1.13),a+V(-1.7,0,-1.43),a+V(2-cut,0,-1.43),a+V(2.14,0,cut-1.43),a+V(2,0,1.35),a+V(-2.13+cut,0,1.4),a+V(-2.14,0,1.4-cut)}
				s.poly(paving,color)
				line(paving[2]+V(0,.015,.08),paving[3]+V(0,.015,.08),.11,color:Lerp(rgb(245,223,197),.54))
			end
		end
	end
	for _,p in Plan.Covers do
		if math.sign(p[1])==side then
			local a=V(p[1],.086,p[2])
			patch(a,8.4,6.9,rgb(95,109,79))
			patch(a+V(0,.025,0),6.7,5.9,rgb(69,84,67))
		end
	end
	-- A pair of narrow side streams runs below the cedar lookouts.
	if side<0 then
		for _,bank in {-1,1} do
			local function stream(i:number)
				local turn=math.max(0,i-14)
				return V(tower[1]-40+i*4,.13,bank*(32+math.sin(i*.56)*2.65+i*.16+turn*turn*.6))
			end
			for i=1,18 do
				local a,b=stream(i-1),stream(i)
				line(a,b,3.4,rgb(90,136,124))
				line(a+V(0,.011,0),b+V(0,.011,0),2.5,rgb(100,182,171))
				if i%3~=0 then
					line(a+V(0,.023,.55),a:Lerp(b,.69)+V(0,.023,.55),.15,rgb(185,221,192),.18)
				end
			end
		end
	end
	local base=V(tower[1],.12,tower[3])
	for k=0,7 do
		local theta=k*math.pi/4
		arc(base,theta,theta+.736,7.75,1.16,rgb(103,104,93))
		arc(base,theta,theta+.736,8.68,.15,rgb(220,182,110))
	end
	for _,x in {49,math.abs(tower[1])-40,math.abs(tower[1])+8} do
		local p=V(x*side,.119,Plan.centerZ(x*side)+side*(if x%2==0 then 11 else -9))
		for k=1,5 do
			local angle=rng:NextNumber(0,6.28)
			local q=p
			for j=1,3 do
				angle+=rng:NextNumber(-.78,.78)
				local t=q+V(math.cos(angle),0,math.sin(angle))*rng:NextNumber(.7,2.5)
				line(q,t,.24/j,rgb(107,95,81),.42)
				q=t
			end
		end
	end
end

local function channel(s: Sheet, rng: Random)
	local line,patch,arc=detail(s,rng)
	local previous={} :: {Vector3}
	local tones = {rgb(164,143,101),rgb(212,194,140),rgb(152,209,185),rgb(94,187,180),
		rgb(56,148,159),rgb(49,128,146),rgb(56,148,159),rgb(94,187,180),rgb(152,209,185),rgb(212,194,140),rgb(164,143,101)}
	local extent=Plan.RiverReach+10
	for z=-extent,extent,3 do
		local x,w=Plan.riverCenter(z),Plan.riverHalfWidth(z)
		local row={} :: {Vector3}
		for i,d in {-w-4,-w-1,-w,-w+2,-w+6,0,w-6,w-2,w,w+1,w+4} do
			row[i]=V(x+d+rng:NextNumber(-.52,.52),.08,z)
			if i>1 and z>-extent then
				s.poly({previous[i-1],row[i-1],row[i],previous[i]},tones[i-1],tones[i])
			end
		end
		previous=row
	end
	for i=1,255 do
		local z=rng:NextNumber(-Plan.RiverReach,Plan.RiverReach)
		local d=rng:NextNumber(-1,1)
		local p=V(Plan.riverCenter(z)+d*(Plan.riverHalfWidth(z)-1),.109,z)
		local tint=if math.abs(d)>.76 then rgb(173,226,201) else rgb(97,187,187)
		line(p,p+V(math.cos(z*.092)*.55,0,rng:NextNumber(.4,3.5)),rng:NextNumber(.035,.28),tint,.12)
	end
	for _,islet in {{-12,-31},{12,29},{13,-44},{-15,40}} do
		local p=V(islet[1],.115,islet[2])
		patch(p,6,8,rgb(173,223,202))
		patch(p+V(0,.016,0),5,7.3,rgb(190,174,126))
		patch(p+V(0,.032,0),4,6,rgb(132,156,87))
	end
	-- Flat stepping stones show the route across the shallows. No props
	-- protrude through the collision plane or obscure ability previews.
	for _,bank in {-1,1} do
		for i=-4,4 do
			local at=V(i*4.6,.144,bank*(55+math.sin(i*1.4)*1.05))
			patch(at,2.72,3.12,rgb(60,124,132))
			patch(at+V(0,.02,0),2.21,2.54,rgb(171,181,153))
			line(at+V(-1.3,.036,-1.2),at+V(1.1,.036,-1.3),.32,rgb(215,211,174),.28)
		end
	end
	-- Three nested current marks at the serpent's pool.
	local pool=V(0,.144,Plan.Camps[5][2])
	for j=0,2 do
		local a=j*math.pi*2/3
		arc(pool,a,a+1.83,10,.83,rgb(42,114,128))
		arc(pool+V(0,.014,0),a+.19,a+1.75,10.14,.41,rgb(163,220,194))
		arc(pool,a+.54,a+1.85,7,.46,rgb(126,204,186))
	end
	-- Cracked sun-wheel, two missing voussoirs and an interrupted spiral.
	local ink,stone,gold=rgb(67,102,103),rgb(157,172,153),rgb(231,203,136)
	local c=V(0,.136,0)
	for i=0,21 do
		local a=i*math.pi/11
		local r=9.35+rng:NextNumber(-.2,.2)
		if i==6 or i==17 then continue end
		arc(c,a,a+.272,r,2.07,ink)
		arc(c+V(0,.027,0),a+.016,a+.256,r+.12,1.83,stone)
		arc(c+V(0,.049,0),a+.016,a+.256,r+.31,.19,gold)
	end
	for j=0,3 do
		local a=j*math.pi*.5+.23
		arc(c,a,a+1.33,6.75,.38,ink)
		arc(c,a,a+1.33,7.13,.18,gold)
		local p=V(math.cos(a),0,math.sin(a))
		line(c+p*6,c+p*8.8,.53,ink)
		line(c+p*7.84,c+p*8.54,.73,gold)
	end
	local q=c
	for k=1,64 do
		local a=k*.152
		local p=c+V(math.cos(a),0,math.sin(a))*(k*.084)
		line(q,p,.34,ink)
		q=p
	end
	for k=1,3 do
		local a=k*(math.pi*2/3)
		local p=V(math.cos(a),0,math.sin(a))
		patch(c+p*5.65+V(0,.035,0),.71,.71,gold)
	end
end

function Surface.build(parent: Instance, origin: Vector3)
	local folder=Instance.new("Folder")
	folder.Name="ValleySurface"
	local bank=Instance.new("Part")
	bank.Name,bank.Color="GorgeFloor",rgb(62,89,88)
	bank.Size,bank.Position=V(Plan.Width+170,25,316),origin-V(0,13,0)
	decor(bank,parent)
	local rng=Random.new(177)
	-- Paint one full grid cell beyond the last playable point on each bank.
	local extent=math.ceil(Plan.Width/10)*5+5
	for _,side in {0,-1,1} do
		local mesh: EditableMesh?=nil
		local ok,problem=pcall(function()
			local m=assert(Assets:CreateEditableMesh(),"editable mesh unavailable")
			mesh=m
			local surface=sheet(folder,origin,m,side*extent/2)
			if side==0 then
				channel(surface,rng)
			else
				fields(surface,rng,if side<0 then -extent else 0,if side<0 then 0 else extent)
			end
			surface.finish(if side==0 then "Shallows" elseif side<0 then "WestPath" else "EastPath")
		end)
		if mesh then (mesh :: EditableMesh):Destroy() end
		if not ok then
			folder:ClearAllChildren()
			simple(folder,origin)
			folder:SetAttribute("Simplified",true)
			warn("Valley surface",problem)
			break
		end
		task.wait()
	end
	folder.Parent=parent
end
return Surface
