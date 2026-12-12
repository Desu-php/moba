--!strict
local S=require(script.Parent.NagatoSculpt)
local rgb=Color3.fromRGB
local v=Vector3.new
local oval,tube,tri=S.oval,S.tube,S.tri
local ink,ivory,iris=rgb(36,31,36),rgb(226,211,173),rgb(187,161,205)
local feather,wing,cream=rgb(125,135,145),rgb(62,70,85),rgb(189,189,171)
local gold,ochre=rgb(228,183,72),rgb(132,89,42)
local fur,dark,mane=rgb(148,105,80),rgb(77,56,54),rgb(103,72,59)
local moss,belly,wrap=rgb(123,141,95),rgb(178,179,129),rgb(195,185,153)
local bark,barkDark,grain=rgb(156,119,97),rgb(91,67,60),rgb(188,148,119)
type Surface=S.Surface
type Bone=(string,string,Vector3)->Surface
local Art={}
local function spike(s:Surface,base:Vector3,mid:Vector3,tip:Vector3,r:number,color:Color3)
	tube(s,{{base.X,base.Y,base.Z,r},{mid.X,mid.Y,mid.Z,r*.64},{tip.X,tip.Y,tip.Z,.015}},color,7)
end
local function bar(s:Surface,a:Vector3,b:Vector3,r:number,col:Color3)
	tube(s,{{a.X,a.Y,a.Z,r},{b.X,b.Y,b.Z,r}},col,8)
end
local function eye(s:Surface,x:number,y:number,z:number,r:number,side:number,angle:number?)
	local frame=CFrame.new(x,y,z)*CFrame.Angles(0,side*(angle or .72),0)
	S.eye(s,frame,r,ink,iris)
end
local function bird(bone:Bone,war:boolean)
	local s=bone("Body","Root",v(0,0,0))
	tube(s,{{0,.08,2.85,.20,.24},{0,.16,1.8,1.12,1.0},{0,.20,-.2,1.55,1.49},{0,.45,-1.55,1.17,1.41},{0,.99,-2.4,.65,.92}},feather,14)
	oval(s,0,-.35,-1.02,2.14,2.1,3.35,cream)
	local tail=bone("Fan","Body",v(0,.3,1.28))
	for i=-2,2 do
		local x=i*.34;tri(tail,v(x-.38,.13,.04),v(x+.40,0,0),v(x*1.65,-.18,3.81-math.abs(i)*.47),wing)
	end
	local head=bone("Head","Body",v(0,.9,-2.12))
	tube(head,{{0,-.2,.38,.79,.72},{0,.46,-.36,.98,1.06},{0,.55,-1.11,.87,.88},{0,.22,-1.68,.68,.57}},cream,14)
	local bill=bone("LowerBill","Head",v(0,-.10,-1.34))
	tube(bill,{{0,.02,0,.51,.19},{0,-.04,-.70,.54,.19},{0,-.14,-1.64,.37,.15},{0,-.25,-2.69,.22,.11},{0,-.31,-3.46,.025,.04}},ochre,9)
	tube(bill,{{0,.14,-.08,.45,.07},{0,.09,-.82,.46,.065},{0,-.02,-1.64,.31,.045},{0,-.18,-2.66,.10,.025}},rgb(97,58,54),9)
	tube(head,{{0,.19,-1.36,.67,.53},{0,.13,-2,.64,.44},{0,-.08,-3.5,.39,.31},{0,-.32,-4.69,.21,.18},{0,-.62,-5.39,.018,.025}},gold,8)
	for _,d in {-1,1} do
		tri(head,v(d*.59,.32,-1.53),v(d*.45,.46,-2.47),v(d*.46,1.28,-1.95),gold)
		eye(head,d*.92,.67,-1.24,.78,-d,1.03)
		spike(head,v(d*.58,.92,-1.48),v(d*.85,1.03,-1.16),v(d*.94,1.00,-.82),.11,wing)
		for k=0,3 do spike(head,v(d*.74,.10+k*.16,-.42),v(d*.90,.07+k*.16,-.14),v(d*1.07,-.07+k*.15,.23),.17,feather) end
		for j=0,4 do local z=-1.91-j*.53;local x=d*(.61-j*.087);local y=.09-j*.065
			tri(head,v(x,y,z),v(x*.94,y-.30,z-.22),v(x*.89,y-.04,z-.42),ochre)
		end
	end
	bar(head,v(-.8,.18,-2.08),v(.8,.18,-2.08),.10,ink)
	bar(head,v(-.64,.02,-2.77),v(.64,.02,-2.77),.085,ink)
	bar(head,v(-1.20,.19,-.08),v(.85,.59,-.03),.14,ink)
	bar(s,v(.61,.73,1.03),v(2.15,1.09,1.18),.17,ink)
	for _,d in {-1,1} do
		for row=1,if war then 2 else 1 do
			local rear=row==2;local k=if rear then .68 else 1
			local w=bone((if rear then "HindWing" else "Wing")..d,"Body",v(d*1.04,.78,if rear then 1.2 else -.63))
			local function wingPoint(f:number,chord:number):Vector3
				local depth=(1-f*.74)*2.8*k
				return v(d*f*6.9*k,.14+math.sin(f*math.pi)*.44-chord*.24,(f*f*1.87-.50)*k+chord*depth)
			end
			-- Cambered leading edge and overlapping vanes, all expressed in the wing plane.
			for j=0,8 do
				local t=j/9;local u=(j+1)/9
				local a,b=wingPoint(t,0),wingPoint(u,0)
				local c,g=wingPoint(u,1),wingPoint(t,1)
				local ridgeA,ridgeB=wingPoint(t,.28)+v(0,.20,0),wingPoint(u,.28)+v(0,.20,0)
				tri(w,a,b,ridgeB,feather);tri(w,a,ridgeB,ridgeA,feather)
				tri(w,ridgeA,ridgeB,c,wing);tri(w,ridgeA,c,g,wing)
				local root=wingPoint(t,.47)
				local left=wingPoint(t,.92)-v(d*.23*k,0,0)
				local right=wingPoint(u,.85)
				local tip=wingPoint(u+.027,1)+v(d*.38*k,-.19,(1.2+t*.68)*k)
				local spine=(left+right)*.5+v(0,.10,0)
				tri(w,root,left,spine,feather);tri(w,root,spine,right,wing)
				tri(w,left,tip,spine,feather);tri(w,spine,tip,right,rgb(99,94,104))
			end
			for j=0,7 do
				local a=j*.71*k;local b=(j+1.45)*.71*k
				local top=v(d*a,.19+math.sin(j*.44)*.33,.1+a*.15);local outer=v(d*b,.16+math.sin((j+1)*.44)*.33,.12+b*.15)
				local tip=v(d*(b+.24+j*.087),-.28,2.75*k+a*.20-math.max(0,j-4)*.23)
				local ridge=(top+outer)*.5+v(0,.16,0)
				tri(w,top,ridge,tip,if j%2==0 then feather else wing)
				tri(w,ridge,outer,tip,if j%2==0 then rgb(100,95,104) else rgb(89,85,96))
				tri(w,top,tip,v(d*(a-.13),-.11,1.76*k+a*.20),wing)
			end
			-- The native renderer uses solid wedges. Keep a continuous leading edge and
			-- distinct primary feathers without rebuilding all three layers of vanes.
			local outline=S.surface()
			for j=0,2 do
				local a,b=j/3,(j+1)/3
				tri(outline,wingPoint(a,0),wingPoint(b,0),wingPoint(b,1),feather)
				tri(outline,wingPoint(a,0),wingPoint(b,1),wingPoint(a,1),feather)
			end
			for j=0,8 do
				local a,b=j/9,(j+1)/9
				local tip=wingPoint(b+.027,1)+v(d*.38*k,-.19,(1.2+a*.68)*k)
				tri(outline,wingPoint(a,.58),wingPoint(b,.54),tip,if j%2==0 then wing else rgb(99,94,104))
			end
			w.native=outline.native
		end
	end
	local legs=if war then 4 else 3
	for i=1,legs do
		local x=if i==3 and not war then 0 elseif i%2==0 then .74 else -.74
		local leg=bone("BirdLeg"..i,"Body",v(x,-.72,if i<3 then -.54 else 1.22))
		tube(leg,{{0,0,0,.31},{0,-.61,.30,.20},{.03,-1.18,.09,.14}},ochre,8)
		for j=-1,1 do spike(leg,v(0,-1.13,.09),v(j*.23,-1.29,-.27),v(j*.34,-1.49,-.46),.11,ivory) end
	end
end
local function hound(bone:Bone,small:boolean)
	local s=bone("Body","Root",v(0,0,0))
	tube(s,{{0,.09,3.15,.42,.69},{0,.43,2.13,1.30,1.53},{0,.45,.71,1.22,1.13},{0,.63,-1.02,1.73,1.73},{0,.76,-2.1,1.23,1.41}},fur,14)
	local tail=bone("Tail","Body",v(0,.47,2.73))
	tube(tail,{{0,0,0,.48},{0,.63,.90,.40},{0,1.40,1.35,.23},{0,2.09,1.49,.16},{0,2.60,1.22,.03}},mane)
	for _,d in {-1,1} do
		local w=bone("DogWing"..d,"Body",v(d*.93,1.34,.36))
		tube(w,{{0,0,0,.36},{d*.92,.76,.18,.23},{d*1.83,1.27,.74,.065}},dark)
		for j=0,3 do
			tri(w,v(d*(.18+j*.34),.44+j*.20,.17+j*.1),v(d*(.72+j*.37),.77+j*.21,.43+j*.12),v(d*(.82+j*.42),.03+j*.17,1.47+j*.2),if j%2==0 then mane else dark)
		end
		for pair=1,2 do
			local hind=pair==2;local leg=bone("Paw"..d.."_"..pair,"Body",v(d*1.15,.28,if hind then 1.95 else -1.48))
			tube(leg,{{0,0,0,.60,.65},{d*.09,-.86,if hind then -.39 else .14,.42},{0,-1.61,if hind then .32 else .14,.27},{0,-2.53,-.13,.24}},fur)
			oval(leg,0,-2.52,-.39,.80,.51,1.16,dark)
			for j=-1,1 do spike(leg,v(j*.19,-2.49,-.64),v(j*.21,-2.51,-.91),v(j*.23,-2.60,-1.06),.088,ivory) end
		end
	end
	for index=if small then 0 else -1,if small then 0 else 1 do
		local x=index;local head=bone("HoundHead"..x,"Body",v(x*1.79,1.44-math.abs(x)*.55,-2.02+math.abs(x)*.28))
		tube(head,{{0,-.08,.46,.91,1.14},{x*.13,.54,-.35,1.06,1.19},{x*.19,.51,-1.21,.88,.80},{x*.29,.19,-1.7,.72,.52}},mane,12)
		local jaw=bone("HoundJaw"..x,"HoundHead"..x,Vector3.zero)
		local offset=x*.21
		for tuft=-2,2 do
			local xx=tuft*.27
			spike(head,v(xx,1.29,-.41),v(xx*.97,1.41,-.77),v(xx*1.13,1.27-math.abs(tuft)*.09,-1.25),.28,mane)
		end
		-- Two tapering lip planes expose the gum line and leave a gap between the jaws.
		tube(head,{{offset,.20,-1.03,.74,.54},{offset,.21,-1.59,.64,.37},{offset,.07,-2.23,.50,.30},{offset,.12,-2.55,.39,.19}},fur,10)
		tube(head,{{offset,.14,-2.38,.44,.20},{offset,.19,-2.54,.36,.13},{offset,.15,-2.65,.34,.12}},ink,8)
		tube(jaw,{{offset,-.14,-1.09,.59,.27},{offset,-.39,-1.60,.54,.21},{offset,-.48,-2.14,.40,.16}},rgb(70,42,47),9)
		tube(jaw,{{offset,-.31,-1.11,.61,.34},{offset,-.62,-1.69,.57,.19},{offset,-.64,-2.18,.45,.15},{offset,-.55,-2.41,.33,.10}},fur,10)
		tube(jaw,{{offset,-.44,-1.65,.35,.09},{offset,-.48,-2.08,.34,.095},{offset,-.47,-2.27,.24,.055}},rgb(154,94,97),8)
		for i=-2,2 do
			local k=i*.15
			spike(head,v(offset+k,.00,-2.42),v(offset+k,-.13,-2.44),v(offset+k*.95,-.23,-2.45),.093,ivory)
			spike(jaw,v(offset+k,-.54,-2.34),v(offset+k,-.46,-2.38),v(offset+k*.98,-.39,-2.37),.075,ivory)
		end
		for _,d in {-1,1} do
			spike(head,v(d*.73,1.16,-.05),v(d*.89,1.43,.03),v(d*1.01,1.69,.21),.34,dark)
			local socket=CFrame.new(x*.18+d*.71,.79,-1.57)*CFrame.Angles(0,-d*.58,d*.23)
			S.eye(head,socket,.64,ink,iris,.24)
			-- Brow and cheek fold meet at the outer corner of the squint.
			tube(head,{{x*.17+d*.27,.82,-1.67,.09},{x*.17+d*.55,.97,-1.56,.13},{x*.17+d*.82,1.09,-1.33,.12},{x*.17+d*1.01,1.11,-.91,.07}},mane,8)
			tube(head,{{x*.17+d*.62,.46,-1.63,.065},{x*.17+d*.87,.54,-1.26,.09},{x*.17+d*1.01,.65,-.86,.018}},dark,7)
			tri(head,v(d*.52,1.26,-.35),v(d*.91,1.55,.06),v(d*.87,1.16,-.28),rgb(130,88,87))
			tube(head,{{offset+d*.50,.02,-2.33,.075},{offset+d*.57,-.01,-1.90,.089},{offset+d*.71,.12,-1.60,.070}},dark,7)
			tube(head,{{d*.30,.99,-1.53,.045},{d*.57,1.09,-1.33,.13},{d*.85,1.13,-.97,.19},{d*.96,1.10,-.64,.06}},dark,8)
			for j=0,6 do local z=-2.32+j*.13
				spike(head,v(x*.2+d*.55,-.01,z),v(x*.2+d*.56,-.18,z),v(x*.2+d*.52,if j==1 then -.46 else -.24,z-.04),if j==1 then .13 else .085,ivory)
				spike(jaw,v(x*.2+d*.43,-.55,z+.02),v(x*.2+d*.45,-.43,z+.015),v(x*.2+d*.43,-.32,z-.02),.081,ivory)
			end
			for j=0,3 do
				local z=-.33+j*.27
				spike(head,v(d*.82,.60,z),v(d*1.02,.46,z+.19),v(d*(1.22+j*.035),.16,z+.53),.28,if j%2==0 then fur else mane)
			end
			for j=0,2 do spike(head,v(d*.74,.50-j*.33,.12),v(d*.96,.33-j*.36,.34),v(d*1.17,.01-j*.38,.63),.36,mane) end
		end
		bar(head,v(-1.28,1.00,-.64),v(1.25,1.24,-.55),.115,ink)
	end
end
local function chameleon(bone:Bone)
	local s=bone("Body","Root",v(0,0,0))
	tube(s,{{0,-.08,3.52,.34,.44},{0,.1,2.59,1.38,1.15},{0,.34,.91,1.86,1.49},{0,.37,-1.12,1.63,1.37},{0,.35,-2.23,1.13,.94}},moss,14)
	for j=0,3 do
		local z=.05+j*.31
		tube(s,{{0,.34,z,1.90,1.54},{0,.34,z+.24,1.88,1.53},{0,.34,z+.30,1.84,1.49}},if j%2==0 then wrap else Color3.fromRGB(165,157,132),16)
	end
	for _,d in {-1,1} do for j=0,5 do
		local z=-1.8+j*.61
		if z<0 or z>1.27 then
			local x=d*(if z<-.9 then 1.48 else 1.67)
			for row=0,2 do oval(s,x,.27+row*.32,z+(row%2)*.13,.33,.22,.44,if (j+row)%2==0 then rgb(102,123,85) else belly,0,d*.24) end
		end
	end end
	local head=bone("Head","Body",v(0,.35,-2.16))
	tube(head,{{0,.09,.61,1.33,1.06},{0,.34,-.46,1.74,1.22},{0,.10,-1.49,1.50,.82},{0,-.10,-2.48,1.00,.42},{0,-.14,-2.75,.41,.16}},moss,12)
	local jaw=bone("LizardJaw","Head",v(0,-.24,-.52))
	oval(jaw,0,-.04,-1.25,2.59,.42,1.81,ink);oval(jaw,0,-.18,-1.22,2.53,.41,1.74,belly)
	for _,d in {-1,1} do
		oval(head,d*1.38,.67,-.97,1.22,1.34,1.23,belly)
		if d==-1 then eye(head,d*1.88,.76,-1.20,.70,-d,1.16)
		else oval(head,1.77,.73,-1.27,.47,.56,.28,ochre,0,-1.03) end
		for k=0,2 do
			local y=1.11+.14*k
			bar(head,v(d*.92,y,.34),v(d*1.69,y+.08,.58),.09,wrap)
		end
		local h=if d==-1 then 2.48 else 1.30
		tube(head,{{d*.94,.93,.11,.46},{d*1.36,1.46,.48,.43},{d*1.42,h,.92,if d==-1 then .23 else .38}},if d==-1 then belly else wrap)
		if d==-1 then for j=0,3 do bar(head,v(-1.73,1.49+j*.25,.54+j*.09),v(-1.04,1.52+j*.25,.56+j*.09),.08,ink) end end
		local wingArt=bone("Fin"..d,"Body",v(d*1.28,1.23,1.21))
		local base=v(0,0,0);local tip=v(d*2.15,2.25,1.71)
		bar(wingArt,base,tip,.085,belly)
		for j=0,3 do
			local a=v(d*j*.36,j*.12,j*.18);local b=v(d*(j+1)*.36,(j+1)*.12,(j+1)*.18)
			local mid=v(d*(.31+j*.50),.94+j*.13,.74+j*.27)
			local rag=v(d*(.39+j*.53),1.32+j*.15,1.16+j*.32)
			tri(wingArt,a,b,mid,moss);tri(wingArt,b,rag,mid,belly)
			tri(wingArt,mid,rag,tip,moss)
		end
		for pair=1,2 do local leg=bone("Paw"..d.."_"..pair,"Body",v(d*1.13,-.12,if pair==1 then -1.43 else 2.04))
			tube(leg,{{0,0,0,.50},{d*.86,-.31,.28,.36},{d*1.19,-1.02,-.28,.25},{d*1.46,-1.39,-.39,.18}},moss)
			for j=0,3 do spike(leg,v(d*1.34,-1.34,-.37),v(d*(1.28+j*.17),-1.44,-.66),v(d*(1.1+j*.31),-1.48,-1.04+j*.07),.115,ivory) end
		end
	end
	local tail=bone("SerpentTail","Body",v(0,0,2.71))
	tube(tail,{{0,0,0,.77},{.23,.12,1.14,.64},{.95,.65,2.07,.53},{1.55,1.60,2.25,.42},{1.62,2.46,1.82,.34},{1.42,2.85,1.09,.29}},moss,12)
	local snake=bone("SerpentHead","SerpentTail",v(1.42,2.85,1.11))
	tube(snake,{{0,0,.25,.35,.29},{0,.08,-.13,.69,.40},{0,.02,-.69,.58,.36},{0,-.09,-1.4,.29,.15}},belly)
	for _,d in {-1,1} do oval(snake,d*.24,.10,-1.06,.15,.09,.22,ink) end
	oval(snake,0,-.18,-.85,.86,.11,.71,ink)
	tube(snake,{{0,-.18,-1.17,.067},{0,-.22,-1.53,.053},{0,-.24,-1.72,.034}},rgb(151,77,92),7)
	for _,d in {-1,1} do spike(snake,v(0,-.24,-1.70),v(d*.09,-.25,-1.83),v(d*.17,-.22,-1.98),.045,rgb(151,77,92)) end
	for _,d in {-1,1} do eye(snake,d*.55,.17,-.71,.32,-d,.64) end
end
local function statue(bone:Bone)
	local s=bone("Body","Root",v(0,0,0))
	tube(s,{{0,-5.13,.22,.70,1.01},{0,-3.81,.78,2.08,1.50},{0,-1.67,.41,2.11,1.46},{0,.66,.32,2.71,1.75},{0,2.64,-.13,3.21,1.91},{0,3.67,-.68,1.72,1.42}},bark,16)
	for _,d in {-1,1} do
		for j=0,3 do
			local x=d*(.38+.39*j)
			tube(s,{{x,2.88,-1.52,.12},{x*1.18,2.46,-1.90,.16},{x*1.32,2.13,-1.79,.072}},barkDark,7)
		end
		for j=0,5 do tube(s,{{d*.17,1.85-j*.55,-1.52,.12},{d*1.14,2.04-j*.58,-1.59,.21},{d*2.26,2.35-j*.55,-.77,.14}},grain) end
		for j=0,4 do
			local y=2.81-j*1.01;local x=d*(1.12+(j%2)*.75)
			local tip=v(x*(2.17+j*.10),y+4.10+(j%2)*.91,4.53+j*.30)
			spike(s,v(x,y,1.02),v(x*1.68,y+2.39,2.73),tip,.76,bark)
			spike(s,v(x*1.68,y+2.39,2.73),v(x*1.91,y+2.94,3.15),v(x*2.45,y+3.28,3.35),.30,barkDark)
		end
		for j=0,3 do
			tube(s,{{d*(.22+j*.32),-3.78,.11-j*.32,.12},{d*(.41+j*.39),-2.31,-1.32,.14},{d*(.62+j*.42),-.82,-1.55,.095}},if j%2==0 then barkDark else grain)
		end
		local arm=bone("GedoArm"..d,"Body",v(d*2.39,2.29,-.16))
		tube(arm,{{0,0,0,1.25},{d*1.21,-.86,-.49,1.15},{d*1.78,-2.87,-.37,.66},{d*2.02,-4.42,-1.67,.88},{d*2.22,-6.71,-2.63,.54}},bark,12)
		for k=0,1 do
			local y=-5.77-.50*k
			tube(arm,{{d*2.16,y,-2.28-k*.20,.79},{d*2.18,y-.22,-2.38-k*.20,.80}},barkDark,12)
		end
		oval(arm,d*2.26,-6.88,-2.94,1.56,1.05,2.03,bark)
		tube(arm,{{d*1.69,-6.79,-2.79,.31},{d*1.24,-7.04,-3.05,.24},{d*1.19,-7.32,-3.47,.14}},bark,8)
		for j=0,3 do local x=d*(1.74+j*.32)
			tube(arm,{{x,-6.85,-3.49,.20},{x+d*.15,-7.48,-3.91,.17},{x+d*.23,-7.75,-4.39+j*.13,.08}},grain)
		end
		tube(s,{{d*.98,-3.01,.59,1.20},{d*1.74,-4.62,-.87,1.19},{d*1.76,-5.74,1.31,.83},{d*1.46,-6.44,1.78,.49}},bark)
	end
	local head=bone("GedoHead","Body",v(0,3.17,-1.08))
	local jaw=bone("GedoJaw","GedoHead",v(0,.9,-.52))
	tube(head,{{0,1.08,1.63,.94,1.01},{0,1.78,.63,2.01,2.12},{0,1.73,-.54,2.10,1.91},{0,1.56,-1.33,1.71,1.63}},bark,16)
	oval(head,0,.98,-1.49,3.30,2.75,.69,barkDark)
	oval(head,0,.74,-1.81,2.84,2.42,.17,ink)
	oval(jaw,0,-.66,-1.36,1.76,.48,.15,Color3.fromRGB(87,56,61))
	tube(jaw,{{-1.46,.23,-.14,.30},{-1.32,-.54,-.96,.27},{-.86,-.96,-1.38,.25},{0,-1.03,-1.46,.24},{.86,-.96,-1.38,.25},{1.32,-.54,-.96,.27},{1.46,.23,-.14,.30}},bark,10)
	for _,d in {-1,1} do bar(head,v(d*.70,3.27,-1.34),v(d*1.96,2.59,-1.30),.18,barkDark) end
	for j=-3,3 do local x=j*.37
		spike(head,v(x,1.59,-1.99),v(x,1.32,-2.03),v(x,.99+math.abs(j)*.055,-2),.16,ivory)
		spike(jaw,v(x,-1+math.abs(j)*.045,-1.44),v(x,-.82,-1.52),v(x,-.52,-1.49),.13,ivory)
	end
	-- The statue summoned against Hanzo wears a creased wrap across its entire brow.
	for row=0,4 do
		local top=row==4
		local cloth=if row%2==0 then rgb(151,132,111) else rgb(120,102,87)
		local course={}
		for j=0,24 do
			local a=j*math.pi/12
			local yy=1.98+row*.26+.16*math.sin(a+.7)+.055*math.sin(3*a+row*.54)
			table.insert(course,{2.09*math.sin(a),yy,-.13-1.76*math.cos(a),if top then .17 else .20,.20})
		end
		tube(head,course,cloth,8)
	end
	for _,d in {-1,1} do
		tube(head,{{d*.32,1.81,-1.91,.13},{d*.45,1.67,-2.00,.20},{d*.69,1.61,-1.94,.16}},grain,8)
		for j=0,3 do
			local x=d*(.31+j*.40)
			tube(head,{{x,3.01,-1.55+j*.12,.064},{x*.92,3.43,-1.40+j*.11,.095},{x*.74,3.65,-1.07+j*.09,.035}},barkDark,7)
		end
	end
	for _,d in {-1,1} do
		for j=0,3 do tube(head,{{d*.96,2.03-j*.34,-1.57,.085},{d*1.61,1.77-j*.44,-1.44,.11},{d*1.83,1.33-j*.49,-.92,.07}},grain) end
	end
	tube(head,{{-1.56,2.48,-.91,.10},{-2.08,1.42,-.91,.10},{-2.09,.62,-1.07,.10}},dark)
	bar(head,v(-2.38,.61,-1.19),v(-1.79,.58,-1),.23,wrap)
end
function Art.draw(kind:string,bone:Bone)
	if kind=="RinneBird" or kind=="WarBird" then bird(bone,kind=="WarBird")
	elseif kind=="RinneHound" or kind=="SplitHound" then hound(bone,kind=="SplitHound")
	elseif kind=="RinneChameleon" then chameleon(bone)
	elseif kind=="RinneStatue" then statue(bone)
	else require(script.Parent.NagatoAnimalArt).draw(kind,bone) end
end
return Art
