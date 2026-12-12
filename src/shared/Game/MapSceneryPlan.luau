--!strict
-- War-inspired MOBA layout, not a literal reconstruction of canonical geography.
local Plan = { Version = 6, PartBudget = 1400, Width = 820, Depth = 620, LaneWidth = 28 }
export type Point = { number }
export type Piece = {
	name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number,
	yaw: number, palette: string, shape: string, material: string, solid: boolean, pitch: number?,
	treeStyle: string?, treeHeight: number?,
}
Plan.Routes = {
	Top = { {-340,-17}, {-335,-45}, {-300,-84}, {-276,-158}, {-230,-210}, {-156,-218}, {-86,-192}, {0,-204}, {86,-192}, {156,-218}, {230,-210}, {276,-158}, {300,-84}, {326,-40}, {338,-16} },
	Mid = { {-339,0}, {-305,-5}, {-268,0}, {-202,24}, {-124,30}, {-64,8}, {0,0}, {64,-8}, {124,-30}, {202,-24}, {268,0}, {305,5}, {339,0} },
	Bottom = { {-338,16}, {-326,40}, {-300,84}, {-276,158}, {-230,210}, {-156,218}, {-86,192}, {0,204}, {86,192}, {156,218}, {230,210}, {276,158}, {300,84}, {335,45}, {340,17} },
} :: { [string]: { Point } }
Plan.Paths = {
	West = { {-156,-218}, {-164,-166}, {-160,-112}, {-144,-52}, {-124,30}, {-146,86}, {-160,144}, {-156,218} },
	East = { {156,-218}, {160,-144}, {146,-86}, {124,-30}, {144,52}, {160,112}, {164,166}, {156,218} },
	North = { {-160,-112}, {-112,-126}, {-52,-112}, {16,-100}, {84,-112}, {160,-144} },
	South = { {-160,144}, {-84,112}, {-16,100}, {52,112}, {112,126}, {160,112} },
} :: { [string]: { Point } }
Plan.Camps = { {-110,-138}, {110,138}, {-110,138}, {110,-138} }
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
	return math.abs(x)<290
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
		local h=20+index%4*3;local burnt=x>40
		local seed=math.floor(x/7)+math.floor(z/11)+index*13
		add(id,x,1+h/2,z,3.8,h,3.8,if burnt then "Ash" else "Bark","Cylinder",(seed*137.5)%360,"Wood",inside)
		local treePiece=pieces[#pieces]
		treePiece.treeStyle=if burnt and index%3==0 then "Bare" elseif seed%5==0 then "Cedar" elseif seed%2==0 then "Leaning" else "Forked"
		treePiece.treeHeight=h+(if inside then 7 else 15)
	end
	for side=-1,1,2 do
		for i=0,26 do tree("Forest"..side.."_"..i,-390+i*30,side*(327+i%2*14),i) end
		for i=0,15 do
			local x=-410+i*54;local h=35+i%4*13
			add("Ridge"..side.."_"..i,x,h/2-3,side*370,78,h,64,if side<0 then "SandRock" else "Rock","Ball",i%3*13,"Rock")
			add("RidgeCap"..side.."_"..i,x-8,h*.68,side*370,48,h*.55,38,if side<0 then "SandRock" else "Moss","Ball",i%3*13,"Rock")
		end
	end
	-- Jungle islands leave a broad, tested corridor around every road and camp.
	for ix=-8,8 do for iz=-9,9 do
		local x=ix*32+(iz%2)*8;local z=iz*30
		if math.abs(z)>48 and z>-238 and Plan.Clear(x,z,12) then
			tree("Jungle"..ix.."_"..iz,x,z,math.abs(ix*7+iz),true)
			add("FernBed"..ix.."_"..iz,x,1.08,z,17,.1,15,"Moss","Ball",ix*21,"Grass")
			if (ix+iz)%3==0 then add("Outcrop"..ix.."_"..iz,x+3,5,z+3,12,8,10,"Rock","Ball",ix*13,"Rock",true) end
		end
	end end
	-- Traversable scorched battlefield: visual crater rims cannot trap units.
	for i=0,4 do
		local x=-176+i*88;local z=-270+(i%2)*8
		add("CraterFloor"..i,x,1.04,z,56,.08,42,"Scorch","Ball",nil,"Ground")
		for j=0,11 do
			local a=j*math.pi/6
			add("CraterRim"..i.."_"..j,x+math.cos(a)*28,1.7,z+math.sin(a)*21,9,2.5,7,"SandRock","Ball",j*30,"Rock")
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
	assert(#pieces<=Plan.PartBudget,"Map scenery exceeds part budget")
	return pieces
end
return table.freeze(Plan)
