--!strict
local S=require(script.Parent.NagatoSculpt)
type Surface=S.Surface
type Bone=(string,string,Vector3)->Surface
local v,paint=Vector3.new,Color3.fromRGB
local black=paint(45,39,44)
local pale=paint(218,208,178)
local lavender=paint(191,165,208)
local clay=paint(148,86,74)
local amber=paint(202,126,63)
local tube,oval=S.tube,S.oval
local Art={}
local function pin(body:Surface,a:Vector3,b:Vector3,r:number)
	tube(body,{{a.X,a.Y,a.Z,r},{b.X,b.Y,b.Z,r}},black,9)
end
local function rinne(s:Surface,at:Vector3,d:number,size:number)
	S.eye(s,CFrame.new(at)*CFrame.Angles(0,-d*.78,0),size,black,lavender)
end
local function hoofed(bone:Bone,rhino:boolean)
	local hide=if rhino then paint(146,144,137) else paint(124,93,78)
	local dark=if rhino then paint(53,51,57) else paint(84,63,56)
	local body=bone("Body","Root",Vector3.zero)
	tube(body,{{0,.14,3.48,.35,.72},{0,.46,2.55,1.60,1.53},{0,.58,.49,1.83,1.52},{0,.83,-1.12,2.00,1.91},{0,.77,-2.08,1.21,1.45}},hide,14)
	local tail=bone("Tail","Body",v(0,.49,3.12))
	tube(tail,{{0,0,0,.21},{.18,-.77,.33,.14},{.39,-1.51,.42,.13},{.48,-1.79,.34,.24}},dark,8)
	if rhino then
		for band=0,2 do
			local z=-1.77+band*.94
			for j=0,7 do
				local function shell(k:number,rear:boolean):Vector3
					local a=(k/8-.5)*math.pi*1.12
					local radius=if rear then 2.03-band*.09 else 2.12-band*.09
					return v(math.sin(a)*radius,.81+math.cos(a)*(radius-.13),z+(if rear then .86 else 0)+.16*math.abs(math.sin(a)))
				end
				local a,b,c,e=shell(j,false),shell(j+1,false),shell(j+1,true),shell(j,true)
				S.tri(body,a,b,c,dark);S.tri(body,a,c,e,dark)
				if band>0 then S.tri(body,a,b,b-v(0,.07,.09),paint(93,90,90));S.tri(body,a,b-v(0,.07,.09),a-v(0,.07,.09),paint(93,90,90)) end
			end
		end
	end
	local head=bone("Head","Body",v(0,.71,-1.86))
	tube(head,{{0,.48,.44,1.23,1.02},{0,.56,-.65,1.39,1.20},{0,.06,-1.44,1.05,.91},{0,-.36,-2.2,.67,.68},{0,-.40,-2.6,.63,.47}},hide,14)
	oval(head,0,-.49,-2.61,1.24,.63,.31,dark)
	for _,d in {-1,1} do
		oval(head,d*.33,-.41,-2.76,.20,.14,.065,black)
		tube(head,{{d*.82,1.20,-.23,.30},{d*1.33,1.61,-.17,.29},{d*1.67,1.82,.09,.045}},hide,8)
		oval(head,d*.91,.65,-1.42,.90,.77,.38,dark,d*-.20,-d*.72)
		rinne(head,v(d*.96,.66,-1.56),d,.55)
		if rhino then
			local fin=bone("Dorsal"..d,"Body",v(d*.59,2.12,.32))
			tube(fin,{{0,0,0,.26},{d*.41,.75,.24,.25},{d*.91,1.66,.62,.045}},dark,8)
			S.tri(fin,v(0,0,0),v(d*.91,1.66,.62),v(d*.44,.28,1.02),hide)
		else
			tube(head,{{d*.92,1.08,-.66,.51},{d*1.88,.94,-.61,.52},{d*2.85,.99,-.78,.41},{d*3.25,1.32,-1.05,.33},{d*3.08,1.68,-1.37,.21},{d*2.51,1.97,-1.60,.095},{d*2.26,2.08,-1.62,.025}},black,11)
			for tuft=0,3 do
				local x=d*(.24+.20*tuft)
				tube(head,{{x,1.47,-.85,.25},{x+d*.09,1.39,-1.23,.24},{x+d*.12,1.10-tuft*.04,-1.53,.12},{x+d*.14,.93-tuft*.05,-1.59,.018}},dark,7)
				tube(head,{{x,-.51,-1.65,.26},{x*.90,-.94,-1.65,.23},{x*.82,-1.52+tuft*.09,-1.47,.15},{x*.90,-1.91+tuft*.12,-1.28,.019}},hide,7)
			end
			for j=0,3 do
				local x=d*(.27+j*.24)
				S.tri(head,v(x-.28,-.06,-1.91+j*.10),v(x+.30,-.04,-1.89+j*.10),v(x*.85,-1.37+j*.18,-1.46+j*.13),dark)
			end
		end
		for pair=1,2 do
			local leg=bone("Paw"..d.."_"..pair,"Body",v(d*1.19,.10,if pair==1 then -1.23 else 2.01))
			tube(leg,{{0,0,0,.65},{d*.13,-.85,.03,.53},{0,-1.64,if pair==2 then .32 else -.08,.38},{0,-2.45,-.18,.35}},hide,9)
			for toe=-1,1,2 do oval(leg,toe*.18,-2.46,-.29,.39,.29,.66,dark) end
			if pair==1 then pin(leg,v(d*.28,-1.52,.05),v(d*.68,-1.46,.05),.13) end
		end
	end
	if rhino then
		tube(head,{{0,-.03,-2.07,.38},{0,.49,-2.32,.33},{0,1.13,-2.48,.20},{0,2.07,-2.62,.025}},pale,10)
		pin(head,v(0,1.20,-1.09),v(0,2.00,-1.31),.27)
	else
		pin(head,v(-.69,1.45,-.66),v(-.77,2.02,-.84),.20)
		pin(head,v(.56,1.23,-.96),v(.62,1.69,-1.14),.17)
	end
end
local function panda(bone:Bone)
	local s=bone("Body","Root",Vector3.zero)
	local white=paint(224,221,208)
	tube(s,{{0,-2.68,.19,1.49,1.17},{0,-1.61,.22,2.18,1.56},{0,-.12,.15,2.25,1.60},{0,1.23,.08,1.87,1.26},{0,1.81,0,1.29,.96}},white,14)
	tube(s,{{0,-1.75,.21,2.19,1.60},{0,-1.41,.21,2.23,1.63}},black,16)
	local h=bone("Head","Body",v(0,1.58,-.13))
	oval(h,0,.42,-.16,3.00,2.67,2.26,white)
	oval(h,0,.04,-1.08,1.62,.96,.62,white);oval(h,0,.22,-1.37,.57,.31,.24,black)
	oval(h,0,-.16,-1.30,1.40,.37,.20,black)
	for j=-3,3 do
		local x=j*.159;local z=-1.405+.09*(x*x)
		S.tri(h,v(x-.081,-.05,z),v(x+.081,-.05,z),v(x,-.20,z-.015),pale)
		S.tri(h,v(x-.072,-.27,z),v(x+.072,-.27,z),v(x,-.15,z-.012),pale)
	end
	for _,d in {-1,1} do
		-- Dark seams across the stone cheeks follow the eye sockets.
		tube(h,{{d*.97,.55,-1.04,.038},{d*1.18,.26,-.84,.044},{d*1.10,.02,-.88,.026},{d*1.24,-.16,-.66,.01}},paint(103,100,104),5)
		local arm=bone("GuardArm"..d,"Body",v(d*1.68,.78,-.13))
		for row=0,2 do
			local y=1.1-row*.79
			local inner=v(d*.05,y,-1.49);local shoulder=v(d*(1.32+row*.08),y+.05,-1.06)
			local outer=v(d*(1.69-row*.08),y-.40,-1.03);local low=v(d*.85,y-.81,-1.53)
			local seam=v(d*.06,y-.54,-1.57);local ridge=v(d*.78,y-.32,-1.72)
			S.tri(s,inner,shoulder,ridge,white);S.tri(s,shoulder,outer,ridge,paint(194,195,187))
			S.tri(s,outer,low,ridge,paint(178,182,176));S.tri(s,low,seam,ridge,paint(201,203,193));S.tri(s,seam,inner,ridge,white)
		end
		for j=0,2 do
			local x=d*(2.01+j*.20)
			tube(arm,{{x-d*1.68,-1.92,-1.35,.085},{x-d*1.68,-2.12,-1.49,.075},{x-d*1.68,-2.25,-1.61,.018}},pale,6)
		end
		oval(h,d*1.12,1.55,-.04,.83,.88,.56,black,-d*.29)
		oval(h,d*.68,.67,-1.05,.95,.76,.34,black,d*.32,-d*.40)
		rinne(h,v(d*.72,.70,-1.22),d,.52)
		tube(arm,{{0,0,0,.72},{d*.57,-.70,-.34,.71},{d*.75,-1.63,-.90,.57},{d*.57,-1.99,-1.26,.45}},black,11)
		oval(s,d*1.21,-2.63,-.64,1.65,1.25,2.08,black)
		pin(s,v(d*1.47,1.07,.57),v(d*2.06,2.20,1.47),.25)
		for i=0,2 do
			local x=d*(.43+i*.51)
			tube(s,{{x,.71,-1.06,.045},{x+d*.18,.31,-1.36,.035},{x+d*.10,-.03,-1.42,.016}},paint(112,109,106),5)
		end
	end
end
local function crab(bone:Bone)
	local s=bone("Body","Root",Vector3.zero)
	oval(s,0,-.38,.16,4.17,1.76,4.83,pale)
	tube(s,{{0,-.02,2.81,.41,.33},{0,.22,1.77,1.95,.93},{0,.30,.05,2.19,1.14},{0,.18,-1.40,1.89,.84},{0,-.02,-2.14,1.18,.51}},clay,14)
	for _,d in {-1,1} do
		local claw=bone("Claw"..d,"Body",v(d*1.41,.02,-1.0))
		tube(claw,{{0,0,0,.41},{d*1.02,-.20,-.38,.44},{d*1.89,.34,-1.12,.51},{d*2.24,.74,-1.93,.76},{d*2.16,.97,-2.68,.56}},clay,10)
		local thumb=bone("Pincer"..d,"Claw"..d,v(d*2,.98,-2.30))
		tube(thumb,{{0,0,0,.49},{-d*.24,.23,-.59,.31},{-d*.80,.78,-1.13,.035}},clay,8)
		for k=1,3 do
			local frac=k/4
			S.tri(thumb,v(-d*.6*frac,.64*frac,-frac),v(-d*.6*frac,.64*frac+.13,-frac-.16),v(d*(.17-.65*frac),.50*frac,-frac-.14),pale)
		end
		tube(claw,{{d*2.45,.81,-2.28,.42},{d*2.51,1.06,-2.95,.29},{d*2.58,1.71,-3.57,.034}},clay,8)
		oval(s,d*1.08,.42,-1.71,.65,.56,.42,pale)
		rinne(s,v(d*1.11,.43,-1.91),d,.43)
		tube(s,{{d*.68,.79,-1.11,.10},{d*1.05,1.75,-1.44,.085},{d*1.83,2.77,-1.87,.035},{d*2.68,3.42,-2.09,.014}},clay,6)
		-- Two interleaved sets per side keep the four feet out of lockstep.
		for pair=0,1 do
			local legs=bone("CrabFeet"..d.."_"..pair,"Body",v(d*1.46,-.19,.36))
			for j=pair,3,2 do
				local z=-1.05+j*.70
				tube(legs,{{0,0,z,.24},{d*(.85+j*.06),.20,z+.26,.25},{d*(1.29+j*.11),-.49,z+.48,.19},{d*(1.72+j*.08),-1.60,z+.31,.035}},clay,8)
			end
		end
	end
	for j=-2,2 do
		local x=j*.49;local y=1.21-math.abs(j)*.11
		tube(s,{{x,y,-.33,.20},{x,y+.29,-.13,.14},{x,y+.54,.11,.017}},clay,7)
	end
	oval(s,0,-.22,-2.04,1.07,.55,.32,pale)
	oval(s,0,-.23,-2.21,.72,.30,.11,black)
	pin(s,v(-.86,.66,1.47),v(-1.36,1.64,2.09),.19)
	pin(s,v(1.22,-.21,-.52),v(2.39,-.51,-.94),.18)
end
local function centipede(bone:Bone)
	local body=bone("Body","Root",Vector3.zero)
	local shell=paint(65,66,77)
	local h=bone("Head","Body",v(0,.66,-3.48))
	oval(h,0,0,0,2.41,1.60,2.16,amber)
	tube(h,{{0,-.15,-.73,1.00,.43},{0,-.22,-1.02,.88,.36},{0,-.28,-1.26,.63,.24}},amber,10)
	oval(h,0,-.32,-1.26,1.19,.09,.13,black)
	pin(h,v(0,-.92,-.26),v(0,1.10,-.26),.27)
	for _,d in {-1,1} do
		rinne(h,v(d*.72,.20,-.79),d,.42)
		local fang=bone("Mandible"..d,"Head",v(d*.87,-.22,-.55))
		tube(fang,{{0,0,0,.24},{d*.42,-.27,-.24,.22},{d*.46,-.31,-.72,.13},{d*.01,-.16,-1.16,.025}},amber,8)
		tube(h,{{d*.51,.58,-.38,.11},{d*.82,1.12,-.61,.08},{d*1.36,1.36,-1.02,.025}},amber,7)
	end
	for j=0,9 do
		local node=if j==0 then body else bone("Segment"..j,if j==1 then "Body" else "Segment"..(j-1),v(0,0,if j==1 then -1.67 else 1.02))
		local k=1-j*.045
		local z=if j==0 then -2.69 else 0;local y=.46*math.exp(-j*.55)-.26
		tube(node,{{0,y,z-.57,1.08*k,.76*k},{0,y+.09,z-.21,1.39*k,.98*k},{0,y,z+.35,1.35*k,.90*k},{0,y-.06,z+.64,1.06*k,.69*k}},shell,12)
		tube(node,{{0,y+.79*k,z-.24,.19*k},{0,y+1.12*k,z+.13,.12*k},{0,y+1.21*k,z+.46,.02}},clay,7)
		local legs=bone("LegPair"..j,if j==0 then "Body" else "Segment"..j,v(0,y,z))
		for _,d in {-1,1} do
			tube(legs,{{d*.85*k,-.08,0,.17},{d*1.53*k,-.16,.19,.19},{d*1.82*k,-.54,.43,.15},{d*2.06*k,-1.49-y,.71,.026}},amber,7)
		end
	end
end
function Art.draw(kind:string,bone:Bone)
	if kind=="RinneRhino" or kind=="RinneOx" then hoofed(bone,kind=="RinneRhino")
	elseif kind=="RinnePanda" then panda(bone)
	elseif kind=="RinneCrab" then crab(bone)
	elseif kind=="RinneCentipede" then centipede(bone) end
end
return Art
