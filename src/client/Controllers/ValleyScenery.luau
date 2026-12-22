--!strict
-- The visual layer uses the same ground coordinates as the server. Positions
-- are the feet of each kit in studs. The local forward side is +Z.
local Plan = require(game:GetService("ReplicatedStorage").Shared.Game.ValleyPlan)
local V = Vector3.new
export type Piece = {kit: string, foot: CFrame, scale: Vector3, tint: Color3, cover: number?}
local function layout(): {Piece}
	local out = {} :: {Piece}
	local rng = Random.new(591)
	local function random(a:number,b:number) return rng:NextNumber(a,b) end
	local function prop(name:string, x:number, y:number, z:number, yaw:number, scale:number|Vector3, cover:number?)
		local tint=Color3.new(1,1,1)
		if name=="Cliff" or name=="Mesa" or name=="Boulder" then
			tint=Color3.fromRGB(250,246,222):Lerp(Color3.fromRGB(184,188,217),math.clamp((x+66)/150,0,1))
		elseif name=="Brush" or name=="Tuft" or name=="Pine" then
			tint=if x>50 then Color3.fromRGB(212,192,180) else Color3.fromRGB(246,252,211)
		end
		table.insert(out,{kit=name,foot=CFrame.new(x,y,z)*CFrame.Angles(0,yaw,0),
			scale=if typeof(scale)=="number" then V(scale,scale,scale) else scale,tint=tint,cover=cover})
	end

	for i,p in Plan.Covers do
		prop("Boulder",p[1],-.18,p[2],p[1]*.042,V(1.11,1.08,1.11),i)
		for j=1,3 do
			local a=i+j*1.9
			prop("Brush",p[1]+4.8*math.cos(a),0,p[2]+4.8*math.sin(a),a,random(.66,1.09))
		end
	end

	-- Split the ridge around the lip of the cascade. The shelf on the
	-- opposite bank stays low enough for the fixed diagonal combat view.
	local extent=Plan.Width/2
	local village=Plan.VillageStartX
	for _,s in {-1,1} do
		local blue=s<0
		local tower=if blue then Plan.Towers.Blue[1] else Plan.Towers.Red[1]
		local lookout=tower-30*s
		local grove=tower-52*s
		local flag=if blue then "SunBanner" else "MoonBanner"
		local light=if blue then "SunLamp" else "MoonLamp"
		local toward=-s*math.pi/2
		local function tree(i:number)
			if blue then return ({"Maple","Pine","Sakura","Maple","Bamboo","Pine"})[i%6+1] end
			return ({"DeadTree","Pine","DeadTree","Bamboo","DeadTree"})[i%5+1]
		end
		-- Hashirama stands on the Alliance bank. Madara's longer hair shifts
		-- his mesh centre behind the feet. Align the plinths, not the bounds.
		local shore = Plan.RiverReach
		local facing = toward * .54
		local offset = if blue then 1.45 else -2.6
		prop(if blue then "WestGuardian" else "EastGuardian",
			s*33 + math.sin(facing)*offset, -1, -shore-12 + math.cos(facing)*offset, facing, 1.13)
		prop("Mesa",s*31,-8,-shore-28,.24*s,V(1.33,2.61,1.28))
		prop("Cliff",s*18,-5,-shore-29,.13*s,V(1.48,3,1.64))
		prop("Cliff",s*59,-8,-shore-22,-s*.32,V(1.4,2.1,1.27))
		prop("Pine",s*47,11,-shore-6,1.3*s,1.02)
		prop("Boulder",s*22,-1,-shore-1,.4*s,V(1.45,1.7,1.31))
		prop("Boulder",s*19,-.9,-shore+2,-s*.73,.73)
		prop("Cliff",s*27,-12,shore+10,math.pi,V(1.05,.91,1.13))
		prop("Boulder",s*12,-2.2,shore+4,s*.3,V(2.4,1.02,1.76))
		prop("Boulder",s*5,-1.2,shore+10,s*.8,V(1.6,.87,1.92))
		-- Frame the camps with low river reeds and two distinct silhouettes.
		-- All tall decorations sit beyond the playable perimeter.
		for j=1,5 do
			prop("Brush",s*(21+6*j),.035,-shore+random(1,5),s*j,random(.91,1.66))
			prop("Tuft",s*(23+5*j),.02,shore-random(1,6),s*j,random(.82,1.33))
			prop("Bamboo",s*(43+6*j),-.3,shore+random(1,4),s*j,random(1.1,1.52))
		end
		-- Stagger the cedar crowns above the clearings. Break the steep,
		-- diagonal rock seam with a second ridge, especially at the inlets.
		for _,bank in {-1,1} do
			for i=0,5 do
				local x=50+i*16
				local face=if bank<0 then 0 else math.pi
				local edge=Plan.halfWidth(x)
				prop(if i%2==0 then "Cliff" else "Mesa",s*x,-8,bank*(edge+24),face+s*bank*.38,V(1.42,1.46,1.62))
				prop(if bank<0 then "Pine" else "Maple",s*(x-4),-.46,bank*(edge+2),i*.87,V(1.06,1.2,1.02))
				prop(if i==1 and blue then "Sakura" else "Pine",s*(x+4),1.7,bank*(edge+7),i*.54,V(.92,1.29,1.06))
			end
			for i=1,3 do
				prop(if i==2 then "Pine" else "Bamboo",s*(47+4*i),-.2,bank*(shore-1+math.sin(i*3)),i*.84,1.04)
			end
		end
		for _,z in {-1,1} do
			for j=0,6 do
				local a=j*.69-.55
				local x=66+math.cos(a)*11.8
				local bankZ=68+math.sin(a)*11.4
				prop(if j%3==0 then "Boulder" else "Tuft",s*x,-.14,z*bankZ,a,
					if j%3==0 then V(.34,.28,.32) else V(1.36,1.5,1.29))
			end
		end
		for _,bank in {-1,1} do
			local angle=if bank<0 then 0 else math.pi
			-- Distinct sawtooth silhouettes in the far, middle and near rows.
			for i=if blue then 0 else 1,math.round(extent/53) do
				local x=(i*53+random(-10,10))*s
				prop(if i%2==0 then "Mesa" else "Cliff",x,-15,bank*(math.max(129,Plan.halfWidth(x)+60)+random(-7,11)),angle+random(-.57,.57),
					V(random(2.4,3.6),random(2.64,5.25),random(2.4,3.1)))
			end
			for i=0,math.ceil((extent-51)/21.6) do
				local x=(51+i*21.6+random(-2,2))*s
				local edge=Plan.halfWidth(x)
				local yaw=angle+random(-.25,.25)
				if math.abs(x)>village and math.abs(x)<Plan.CourtyardX then yaw-=bank*s*.64 end
				local h=random(.78,1.38)
				local depth=if math.abs(x)>village-5 and math.abs(x)<Plan.CourtyardX+2 then 1.55 else 1.13
				prop(if i%3==1 then "Mesa" else "Cliff",x,-7,bank*(edge+9),yaw,V(1.15,h,depth))
				if i%2==0 then
					prop("Mesa",x+s*8,-5,bank*(edge+28),yaw-.21,V(2,random(1.54,2.68),2))
				end
				if i%3~=1 then
					prop("Boulder",x+4,-1,bank*(Plan.halfWidth(x+4)+1),yaw,V(1.54,random(.59,1.75),1.12))
				end
				-- Leave the two silhouettes on each short approach unobstructed.
				if i>0 and math.abs(x-lookout)>12 and math.abs(x-grove)>10 then
					prop(tree(i+bank),x-4,0,bank*(Plan.halfWidth(x-4)+random(.4,3)),yaw+random(-1.5,1.5),random(.79,1.27))
					if blue or i%2==1 then prop(tree(i+2),x+3,h*13-6,bank*(edge+12),yaw,random(.57,1)) end
				end
			end
			for i=1,math.round(village/9.75) do
				local x=(i*9.75+random(-3,3))*s
				local d=Plan.halfWidth(x)
				if i>2 then
					prop("Brush",x,.02,bank*(d-random(.5,4)),random(-3,3),random(.92,1.8))
					prop("Tuft",x,.033,Plan.centerZ(x)+bank*(random(18,25)+math.max(0,5-.043*math.abs(x))),i,random(.88,1.47))
				end
				if i>3 and i%3==1 then
					prop("Boulder",x,-.42,bank*(d-random(0,3)),i,V(.56,.47,.45))
				end
			end

			-- The towers are the existing destructible structures. No
			-- dressing is attached to their targetable parts or attack rings.
			local face=angle-bank*s*.32
			prop(flag,tower-17*s,0,bank*31,face,1.18)
			prop(light,tower-14*s,0,bank*31,face,.98)
			prop(light,tower+14*s,0,bank*32,face,.91)
			prop(if blue then "WatchHouse" else "Ruin",lookout,9,bank*(Plan.halfWidth(lookout)+11),face,1.07)
			prop(if blue then "Sakura" else "DeadTree",grove,0,bank*(Plan.halfWidth(grove)+3),face,1.18)
			-- The village starts at the widening of the pass. Lamps follow
			-- the side streets, with no gate or decorative wall across them.
			prop(flag,s*(village+9),0,bank*24,toward,1.18)
			prop(if blue then "Sakura" else "Pine",s*(village+10),0,bank*34,face,1.04)
			prop(if blue then "Bamboo" else "DeadTree",s*(village+32),0,bank*33,face,.88)
			for _,p in {{19,17},{40,19},{57,44},{80,55},{107,54},{131,56},{141,14}} do
				prop(light,s*(village+p[1]),0,bank*p[2],toward,1.13)
			end
			for _,p in {{19,43},{58,68},{82,63},{106,63},{130,69},{141,36}} do
				local x=village+p[1]
				local kind=if blue then (if x%2==0 then "Sakura" else "Maple") else (if x%3==0 then "DeadTree" else "Pine")
				prop(kind,s*x,0,bank*p[2],face,.92)
				prop("Brush",s*(x-1),.035,bank*(p[2]-1),face,1.1)
			end
		end
		for i=-3,3 do
			prop("Mesa",s*(extent+21),-27,i*24,toward+random(-.3,.3),V(1.77,random(2.4,3.9),1.8))
			if i%2~=0 then
				prop(if blue then "Relief" else "DeadTree",s*(extent+7),10,i*19,toward,if blue then 1.62 else 2.84)
			end
		end
		prop(if blue then "Sakura" else "DeadTree",(extent+1)*s,0,1,toward,1.6)
		for i=0,26 do
			local z=(i-13)*6.6
			local x=Plan.riverCenter(z)+s*(Plan.riverHalfWidth(z)+random(-.48,1.45))
			if math.abs(z)<15 or math.abs(math.abs(z)-55)<8 then continue end
			prop("Boulder",x,-.58,z,random(-1,1),random(.17,.54))
			if i%2==1 then prop("Brush",x+s*2,.07,z,1.4*s,random(.79,1.19)) end
		end
	end
	for _,p in {{-12,-31},{12,29},{13,-44},{-15,40}} do
		prop("Boulder",p[1],-.5,p[2],p[1]*.2,.43)
		prop("Brush",p[1]+1,.1,p[2]+2.8,p[2],1.03)
	end
	return out
end
return layout
