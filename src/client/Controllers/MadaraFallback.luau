--!strict
-- A complete costume made from primitives. The caller supplies the same mounts
-- as the baked costume, including the movable gunbai grip.
type Make = (string, string, Vector3, Color3, CFrame, Enum.PartType?) -> Part

local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local ink, hair, sheen = rgb(22,23,36), rgb(34,37,55), rgb(48,54,78)
local lacquer, shade, edge = rgb(155,54,61), rgb(125,40,51), rgb(69,29,43)
local ivory, brass = rgb(236,221,202), rgb(220,166,113)
local skin = rgb(241,198,167)
local ball, cylinder = Enum.PartType.Ball, Enum.PartType.Cylinder
local forward = rot(0,math.pi/2,0)

local function silhouette(part: Part)
	part:SetAttribute("ShadowSilhouette",true)
end

local function mane(make: Make)
	silhouette(make("Head","WarCrown",v(1.59,.88,1.48),hair,cf(.046,.49,.032),ball))
	silhouette(make("Head","WarNape",v(.815,1.476,1.204),ink,cf(.112,.044,.052)*rot(-.16,0,math.pi/2),cylinder))
	-- Aim the corner wedge's off-centre apex at the specified tip.
	local function lock(body: string, root: Vector3, tip: Vector3, w: number, d: number, color: Color3, keep: boolean)
		local delta = tip-root
		local h = math.sqrt(delta:Dot(delta)-(w*w+d*d)/4)
		local axis = CFrame.fromMatrix(root,delta:Cross(Vector3.zAxis).Unit,delta.Unit)
		local diagonal = v(w/2,h,-d/2).Unit
		local tilt = CFrame.fromAxisAngle(diagonal:Cross(Vector3.yAxis).Unit,math.acos(diagonal.Y))
		local part = make(body,"WarLock",v(w,h,d),color,axis*tilt*cf(0,h/2,0),Enum.PartType.CornerWedge)
		if keep then silhouette(part) end
	end
	lock("Head",v(-.3,.55,.07),v(-.53,1.12,.24),.51,.52,ink,false)
	lock("Head",v(-.09,.53,.02),v(.15,1.24,.19),.58,.62,sheen,true)
	lock("Head",v(.21,.58,.02),v(.89,1.08,.21),.67,.61,hair,true)
	for _,side in {-1,1} do
		lock("Head",v(side*.35,.53,.06),v(side*1.13,.67,.12),.57,.59,hair,false)
		lock("Head",v(side*.50,.46,-.068),v(side*1.046,-.201,-.304),.626,.646,ink,false)
	end
	lock("Head",v(-.36,.52,-.31),v(-.71,-.516,-.479),.41,.36,hair,false)
	lock("Head",v(-.058,.57,-.452),v(.079,-.211,-.764),.505,.339,sheen,false)
	lock("Head",v(.294,.51,-.49),v(.52,-.801,-.776),.76,.466,hair,true)
	-- The long locks follow the torso. The neck can turn without driving the
	-- hair through the shoulder guards or sweeping the tips through the fan.
	for _,side in {-1,1} do
		lock("UpperTorso",v(.39*side,1.317,.563),v(.926*side,-.872,.85),.79,.541,hair,true)
	end
	lock("UpperTorso",v(.072,1.241,.648),v(.093,-1.278,1.233),1.19,.44,ink,true)
end

local function face(make: Make)
	for _,side in {-1,1} do
		local axis = cf(0,.033,0)*rot(0,-side*.43,0)*cf(0,0,-.60)
		make("Head","Sclera",v(.34,.14,.061),ivory,axis*rot(0,0,side*.14),ball)
		local function disc(name: string, diameter: number, depth: number)
			return make("Head",name,v(.013,diameter,diameter),ink,axis*cf(0,0,-depth)*forward,cylinder)
		end
		disc("Iris",.136,.032):SetAttribute("MadaraIris",true)
		disc("EyeRing",.091,.036)
		disc("InnerIris",.072,.04):SetAttribute("MadaraIris",true)
		disc("Pupil",.039,.044)
		for i = 1,3 do
			local mark = axis*rot(0,0,i*math.pi*2/3)*cf(.043,0,-.047)*rot(0,0,.55)
			make("Head","Tomoe",v(.023,.032,.015),ink,mark,ball):SetAttribute("MadaraTomoe",true)
		end
		make("Head","Eyelid",v(.354,.033,.038),ink,axis*cf(0,.052,-.038)*rot(0,0,side*.17))
		make("Head","Brow",v(.35,.045,.029),ink,axis*cf(0,.126,-.009)*rot(0,0,side*.33))
	end
	local cheek = rot(0,.53,0)*cf(0,-.104,-.603)
	local crack = rgb(115,70,62)
	make("Head","EdoCrack",v(.022,.174,.018),crack,cheek*rot(0,0,-.49))
	make("Head","EdoCrack",v(.022,.214,.018),crack,cheek*cf(-.021,-.18,.002)*rot(0,0,.21))
	make("Head","Mouth",v(.221,.024,.021),ink,cf(0,-.299,-.601))
end

local function armor(make: Make)
	make("UpperTorso","HighCollar",v(.222,1.52,1.347),hair,cf(0,.782,0)*rot(0,0,math.pi/2),cylinder)
	make("UpperTorso","ChestYoke",v(1.49,.373,.163),lacquer,cf(0,.386,-.538))
	silhouette(make("UpperTorso","Breastplate",v(1.849,.5,.186),shade,cf(0,-.077,-.554)))
	make("UpperTorso","LowerPlate",v(1.96,.417,.201),lacquer,cf(0,-.564,-.56))
	make("LowerTorso","CuirassBelt",v(2.047,.341,1.105),shade,cf(0,.01,-.031))
	for _,side in {"Left","Right"} do
		local s = if side=="Left" then -1 else 1
		make("UpperTorso","ChestTie",v(.061,.217,.047),brass,cf(s*.59,.184,-.65))
		local arm, leg = side.."UpperArm",side.."UpperLeg"
		silhouette(make(arm,"ShoulderCap",v(1.045,.45,1.128),lacquer,cf(s*.054,.465,0)))
		make(arm,"ShoulderGuard",v(.924,.46,1.119),shade,cf(s*.117,-.023,.009))
		make(arm,"ShoulderTie",v(.062,.21,.041),brass,cf(-s*.214,.234,-.565)*rot(0,0,s*.125))
		make(side.."LowerArm","Wrist",v(1.01,.132,1.014),skin,cf(0,-.198,0))
		make(leg,"HipPlate",v(1.028,.369,.149),shade,cf(s*.045,.255,-.54))
		make(leg,"HipLame",v(1.09,.348,.135),lacquer,cf(s*.085,-.126,-.575))
		make(leg,"SideGuard",v(.144,.75,1.066),shade,cf(s*.56,.077,0)*rot(0,0,s*.125))
		make(side.."LowerLeg","ShinWrap",v(1.014,.431,1.019),ivory,cf(0,-.298,0))
		make(side.."Foot","SandalToes",v(.736,.142,.14),skin,cf(0,-.003,-.473))
	end
end

local function fan(make: Make)
	make("Gunbai","GunbaiGrip",v(.16,.86,.163),ivory,CFrame.identity)
	make("Gunbai","GunbaiSpine",v(.126,3.37,.174),edge,cf(0,2.109,0))
	-- Stagger the thickness of the two overlapping circles to avoid coplanar faces.
	for i,y in {1.858,3.07} do
		local diameter = if i==1 then 1.84 else 1.56
		local offset = cf(0,y,0)*forward
		make("Gunbai","FanRim",v(.08+.01*i,diameter,diameter),ink,offset,cylinder)
		make("Gunbai","FanIvory",v(.12+.01*i,diameter-.21,diameter-.21),ivory,offset,cylinder)
	end
	-- Through marks read from both sides during guard and the return swing.
	for _,point in {v(-.436,1.925,0),v(.454,1.791,0),v(.356,3.047,0)} do
		local mark = cf(point)*rot(0,0,if point.X>0 then 2.62 else -.52)
		make("Gunbai","FanTomoe",v(.156,.174,.174),shade,mark*forward,cylinder)
		make("Gunbai","FanCurl",v(.154,.151,.09),shade,mark*cf(.025,.081,0)*rot(0,0,.596)*forward,Enum.PartType.Wedge)
	end
end

return function(make: Make)
	mane(make)
	face(make)
	armor(make)
	fan(make)
end
