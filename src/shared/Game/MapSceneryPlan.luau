--!strict
-- War-inspired MOBA layout, not a literal reconstruction of canonical geography.
local Plan = { Version = 9, TreeRadius = 7, PartBudget = 2800, Width = 820, Depth = 620, LaneWidth = 28 }
export type Point = { number }
export type Piece = {
	name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number,
	yaw: number, palette: string, shape: string, material: string, solid: boolean, pitch: number?,
	treeStyle: string?,
}
Plan.Routes = {
	Top = { {-340,-17}, {-335,-45}, {-300,-84}, {-276,-158}, {-230,-210}, {-156,-218}, {-86,-192}, {0,-204}, {86,-192}, {156,-218}, {230,-210}, {276,-158}, {300,-84}, {326,-40}, {338,-16} },
	Mid = { {-339,0}, {-305,-5}, {-268,0}, {-202,24}, {-124,30}, {-64,8}, {0,0}, {64,-8}, {124,-30}, {202,-24}, {268,0}, {305,5}, {339,0} },
	Bottom = { {-338,16}, {-326,40}, {-300,84}, {-276,158}, {-230,210}, {-156,218}, {-86,192}, {0,204}, {86,192}, {156,218}, {230,210}, {276,158}, {300,84}, {335,45}, {340,17} },
} :: { [string]: { Point } }
Plan.Camps = {} :: {Point}
Plan.Paths = {} :: {[string]: {Point}}
Plan.Brush = {} :: {Point}
Plan.Seals = {{18,-100},{-18,100}}
local half = {{-210,-84},{-126,-127},{-61,-76},{-69,103},{-148,136},{-218,99}}
-- Each half has an inside loop, two river crossings and an exposed outer pass.
local tracks:{[string]:{Point}} = {
	Cedar={half[1],{-165,-91},{-151,-121},half[2],{-89,-130},{-85,-99},half[3]},
	Ford={half[3],{-41,-46},{-42,5},{-46,62},half[4]},
	Reeds={half[4],{-109,108},half[5],{-186,142},half[6]},
	Return={half[6],{-249,72},{-260,4},{-246,-55},half[1]},
	Gate={{-299,-85},{-246,-55}}, Stair={half[1],{-216,-149},{-169,-166},{-156,-218}},
	Shrine={{-169,-166},half[2]}, Bend={{-165,-91},{-167,-41},{-132,-26},{-124,30}},
	Hollow={{-132,-26},{-98,-53},half[3]}, Flank={{-89,-130},{-66,-165},{-45,-198}},
	River={half[3],{-21,-100},{18,-100}}, Bank={{-46,62},{-18,100}},
	Bridge={half[4],{-49,151},{-51,197}}, Bamboo={{-109,108},{-148,82},{-191,76},{-202,24}},
	Creek={{-191,76},half[6]}, South={half[5],{-176,178},{-164,217}}, Exit={{-299,85},{-249,72}},
	Pass={{-205,-212},{-187,-261},{-109,-275},{-43,-248},{0,-204}},
}
local function mirror(points:{Point},side:number):{Point}
	local out={};for _,q in points do table.insert(out,{q[1]*side,q[2]*side}) end;return out
end
for _,side in {1,-1} do
	for _,q in mirror(half,side) do table.insert(Plan.Camps,q) end
	for name,path in tracks do Plan.Paths[name..side]=mirror(path,side) end
	for _,q in mirror({{-58,-165},{-161,-43},{-43,51},{-176,174},{-245,75},{-46,-245},{-196,-155}},side) do table.insert(Plan.Brush,q) end
end
table.insert(Plan.Camps,{-109,-275});table.insert(Plan.Camps,{109,275})
function Plan.Distance(x: number, z: number, route: { Point }): number
	local best=math.huge
	for i=1,#route-1 do
		local a,b=route[i],route[i+1];local dx,dz=b[1]-a[1],b[2]-a[2]
		local t=math.clamp(((x-a[1])*dx+(z-a[2])*dz)/(dx*dx+dz*dz),0,1)
		best=math.min(best,math.sqrt((x-a[1]-dx*t)^2+(z-a[2]-dz*t)^2))
	end
	return best
end
function Plan.Clear(x: number,z: number,radius: number): boolean
	for _,route in Plan.Routes do if Plan.Distance(x,z,route)<Plan.LaneWidth/2+radius+5 then return false end end
	for _,route in Plan.Paths do if Plan.Distance(x,z,route)<10+radius+3 then return false end end
	for _,p in Plan.Camps do if (x-p[1])^2+(z-p[2])^2<(32+radius)^2 then return false end end
	for _,tower in {{102,214},{102,-214},{218,230},{218,-230},{124,-47},{229,-29}} do
		for _,side in {-1,1} do
			if (x-side*tower[1])^2+(z-side*tower[2])^2 < (14+radius)^2 then return false end
		end
	end
	return math.abs(x)<286 and math.abs(x)>23
end
function Plan.Build(): { Piece }
	local pieces: { Piece }={}
	local function add(name: string,x: number,y: number,z: number,sx: number,sy: number,sz: number,palette: string,shape: string?,yaw: number?,material: string?,solid: boolean?)
		table.insert(pieces,{name=name,x=x,y=y,z=z,sx=sx,sy=sy,sz=sz,palette=palette,shape=shape or "Block",yaw=yaw or 0,material=material or "Slate",solid=solid==true})
	end
	add("BackdropBedrock",0,-19.05,0,1010,40,810,"DarkRock",nil,nil,"Rock")
	local function branch(name: string,x: number,y: number,z: number,bx: number,by: number,bz: number,width: number,palette: string)
		local dx,dy,dz=bx-x,by-y,bz-z;local horizontal=math.sqrt(dx*dx+dz*dz)
		add(name,(x+bx)/2,(y+by)/2,(z+bz)/2,width,math.sqrt(horizontal^2+dy^2),width,palette,"Cylinder",math.deg(math.atan2(dx,dz)),"Wood")
		pieces[#pieces].pitch=math.deg(math.atan2(horizontal,dy))
	end
	local function tree(id: string,x: number,z: number,index: number,inside: boolean?)
		local burnt = x > 40
		local seed = math.floor(x/7) + math.floor(z/11) + index*13
		local style = if burnt and index%3 == 0 then "Bare" elseif seed%5 == 0 then "Cedar" elseif seed%2 == 0 then "Leaning" else "Forked"
		-- One shared height for the mesh and the vertical blocker. Keep the
		-- existing paired footprints. Slender cedars can be a little taller.
		local height = (if style == "Cedar" then 12.4 else 10) + (index*7%9)*.175
		add(id,x,1+height/2,z,3.8,height,3.8,if burnt then "Ash" else "Bark","Cylinder",(seed*137.5)%360,"Wood",inside)
		pieces[#pieces].treeStyle = style
	end
	for side=-1,1,2 do
		for i=0,26 do tree("Forest"..side.."_"..i,-390+i*30,side*(327+i%2*14),i) end
		for i=0,15 do
			local x=-410+i*54;local h=35+i%4*13
			add("Ridge"..side.."_"..i,x,h/2-3,side*370,78,h,64,if side<0 then "SandRock" else "Rock","Ball",i%3*13,"Rock")
			add("RidgeCap"..side.."_"..i,x-8,h*.68,side*370,48,h*.55,38,if side<0 then "SandRock" else "Moss","Ball",i%3*13,"Rock")
		end
	end
	-- Sample in pairs so the playable collision footprint is rotationally symmetric.
	local index=0
	for ix=2,14 do for iz=-14,14 do
		local x=-ix*20+((7*iz+ix)%9)-4;local z=iz*20+((5*ix+iz)%9)-4
		if Plan.Clear(x,z,4) and Plan.Clear(-x,-z,4) then
			index+=1
			for _,side in {1,-1} do
				local tx,tz=x*side,z*side
				local key=side.."_"..index
				local cliff=index%4==0 and Plan.Clear(tx,tz,10) and Plan.Clear(-tx,-tz,10)
				if cliff then
					local h=10+index%11
					add("Outcrop"..key,tx,h*.48,tz,13,h,13,"Rock","Block",index*13,"Slate",true)
					add("Cap"..key,tx,h*.93,tz,13.7,h*.24,13.7,if side==1 then "Moss" else "DarkRock","Block",index*13,"Rock")
				else
					tree("Jungle"..key,tx,tz,index,true)
				end
			end
		end
	end end
	-- Traversable scorched battlefield: visual crater rims cannot trap units.
	for i=0,4 do
		local x=-275+i*13;local z=-285+(i%2)*10
		add("CraterFloor"..i,x,1.04,z,25,.08,19,"Scorch","Ball",nil,"Ground")
		for j=0,5 do
			local a=j*math.pi/3
			add("CraterRim"..i.."_"..j,x+math.cos(a)*12,1.7,z+math.sin(a)*9,9,2.5,7,"SandRock","Ball",j*30,"Rock")
		end
	end
	local river: {Point}={{-18,-310},{0,-204},{18,-100},{0,0},{-18,100},{0,204},{18,310}}
	for i=1,#river-1 do
		local a,b=river[i],river[i+1];local dx,dz=b[1]-a[1],b[2]-a[2]
		add("River"..i,(a[1]+b[1])/2,1.055,(a[2]+b[2])/2,21,.08,math.sqrt(dx*dx+dz*dz)+2,"Water",nil,math.deg(math.atan2(dx,dz)),"Glass")
	end
	for _,z in {-204,0,204} do
		add("BridgeDeck"..z,0,1.28,z,42,.08,33,"Bark",nil,nil,"WoodPlanks")
		for side=-1,1,2 do
			add("BridgeEdge"..z.."_"..side,0,1.8,z+side*17.5,43,1,.9,"Rock")
			for _,x in {-21,21} do add("BridgePost"..z.."_"..side.."_"..x,x,3.2,z+side*18,2,4,2,"Rock") end
		end
		for i=-8,8 do add("BridgeBoard"..z.."_"..i,i*2.4,1.35,z,.12,.04,32.8,"Ash",nil,nil,"Wood") end
	end
	-- Keep the eastern landmark outside the fortress, scaled as one unit around its roots.
	local landmarkStart = #pieces + 1
	add("DivineTreeTrunk",452,51,0,34,100,35,"Bone","Cylinder",nil,"Wood")
	branch("DivineUpperTrunk",452,82,0,460,133,5,26,"Bone")
	for i=0,9 do
		local a=i*math.pi/5
		local dx,dz=math.cos(a),math.sin(a)
		local lean = a + 0.28 + i%3*0.07
		local x,z = 452+math.cos(lean)*17,math.sin(lean)*17
		local y = 48+i%4*6
		local wood = if i%2==0 then "Heartwood" else "Bone"
		branch("DivineBark"..i,452+dx*22,6,dz*22,x,y,z,11,wood)
		branch("DivineRidge"..i,x,y-3,z,452+dx*15,91+i%3*5,dz*15,10,wood)
		branch("DivineRoot"..i,452+dx*15,20,dz*15,452+dx*42,5,dz*42,13,"Bone")
		branch("DivineRootTip"..i,452+dx*42,5,dz*42,452+dx*65,1,dz*65,7,"Bone")
		local fork = a-0.23
		local fx,fz = 452+math.cos(fork)*36,math.sin(fork)*36
		local fy = 91+i%3*7
		branch("DivineBranch"..i,452+dx*12,66+i%3*9,dz*12,fx,fy,fz,13,wood)
		branch("DivineFork"..i,fx,fy-4,fz,452+dx*52,116+i%3*6,dz*52,9,wood)
		branch("DivineTwig"..i,452+dx*52,115+i%3*6,dz*52,452+dx*68,128+i%3*6,dz*68,5,"Ash")
		add("DivineCrown"..i,452+dx*55,129+i%3*6,dz*55,58,21,42,"DarkLeaf","Foliage",-i*36,"Grass")
	end
	add("DivineBud",460,150,5,27,37,27,"Enemy","Ball",nil,"Neon")
	local scale = .08
	for i = landmarkStart, #pieces do
		local p = pieces[i]
		p.x, p.y, p.z = 420 + (p.x-452)*scale, 1 + (p.y-1)*scale, p.z*scale
		p.sx, p.sy, p.sz = p.sx*scale, p.sy*scale, p.sz*scale
	end
	assert(#pieces<=Plan.PartBudget,"Map scenery exceeds part budget")
	return pieces
end
return table.freeze(Plan)
