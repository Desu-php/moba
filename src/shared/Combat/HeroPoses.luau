--!strict
-- Original joint-angle choreography. Pure math; radians, R15 Motor6D names.
export type Pose = { [string]: { number } }
local Poses = {}
local function angles(x: number, y: number?, z: number?): { number } return { x, y or 0, z or 0 } end
-- R15 contact poses are keyed to accepted swings, independently of combo resets.
-- Build joint data once. Each sample is a fresh table for the gesture overlays.
type Clip = {name: string, wind: Pose, hit: Pose, follow: Pose, kick: boolean}
local rad = math.rad
local function rot(x: number, y: number?, z: number?): {number}
	return angles(rad(x), rad(y or 0), rad(z or 0))
end
local guard: Pose = {
	Root = rot(0), Waist = rot(-8), Neck = rot(6),
	RightShoulder = rot(32,4,11), RightElbow = rot(78), RightWrist = rot(0),
	LeftShoulder = rot(38,-5,-10), LeftElbow = rot(76), LeftWrist = rot(0),
	RightHip = rot(2,-7,5), LeftHip = rot(12,6,-5),
	RightKnee = rot(-12), LeftKnee = rot(-12), RightAnkle = rot(7), LeftAnkle = rot(4),
}
-- Arms: shoulder XYZ, elbow flexion, wrist pitch and roll, in degrees.
local function frame(lean: number, turn: number, tilt: number, right: {number}, left: {number}, legs: Pose?): Pose
	local p = table.clone(guard)
	p.Waist = rot(lean, turn, tilt)
	p.Neck = rot(-lean*.62, -turn*.68, -tilt*.6)
	p.RightShoulder = rot(right[1],right[2],right[3])
	p.RightElbow = rot(right[4])
	p.RightWrist = rot(right[5] or 0, 0, right[6])
	p.LeftShoulder = rot(left[1],left[2],left[3])
	p.LeftElbow = rot(left[4])
	p.LeftWrist = rot(left[5] or 0, 0, left[6])
	if legs then for joint, value in legs do p[joint] = value end end
	return p
end
local function clip(name: string, wind: Pose, hit: Pose, follow: Pose, kick: boolean?): Clip
	return {name=name, wind=wind, hit=hit, follow=follow, kick=kick == true}
end
local crouch: Pose = {
	Root = {0,0,0,-.19}, RightHip = rot(23,-6,8), LeftHip = rot(29,8,-7),
	RightKnee = rot(-45), LeftKnee = rot(-47), RightAnkle = rot(22), LeftAnkle = rot(17),
}
local drive: Pose = {RightHip = rot(-9,-10,5), LeftHip = rot(22,8,-6), LeftKnee = rot(-26), RightAnkle = rot(16)}
local chamber: Pose = {RightHip = rot(80,-9,11), RightKnee = rot(-104), RightAnkle = rot(8), LeftHip = rot(5,14,-3)}
-- Tip the blade away from the face during pickup and recovery. This frame
-- only participates in a swing. Idle and locomotion are shared.
local fanGuard = frame(-8,0,0,{32,4,11,78,-43,10},{38,-5,-10,76})
local sentry = frame(-4,0,0,{10,0,10,11,-13},{7,0,-10,11})
local styles: {[string]: {Clip}} = {
	GuardSlash = {
		clip("DrawCut",
			frame(-9,-32,8,{60,-28,45,53,-14,22},{35,0,-16,53},crouch),
			frame(-17,23,-6,{77,-6,1,11,-44,-12},{-18,-6,-32,35},drive),
			frame(-17,40,-8,{56,18,-17,6,-49,-21},{-31,-5,-32,39},drive)),
	},
	GuardBackhand = {
		clip("ReturnCut",
			frame(-13,28,-8,{53,38,-28,64,-15,-19},{21,10,-32,35},crouch),
			frame(-19,14,3,{89,5,10,10,-43,18},{3,-2,-31,28},drive),
			frame(-9,-29,6,{57,-36,48,19,-35,29},{14,2,-16,31},drive)),
	},
	GuardCrush = {
		clip("Overhead",
			frame(7,-18,9,{123,0,19,43,4},{67,-8,-17,23},crouch),
			frame(-25,14,-7,{83,-3,2,8,-54},{7,-10,-30,42},drive),
			frame(-31,21,-5,{55,0,-5,7,-44},{-14,-15,-32,36},crouch)),
	},
	GuardThrow = {
		clip("Cast",
			frame(0,-37,6,{16,-48,74,93,-23},{57,10,-12,9},crouch),
			frame(-16,21,-2,{88,-4,0,6,-56},{-10,-9,-25,61},drive),
			frame(-21,31,-4,{75,3,-16,11,-57},{-14,-9,-22,47},drive)),
	},
	OrangeNinja = {
		clip("DrivingCross",
			frame(-15,-30,6, {-24,-8,28,87}, {54,-8,-12,58}, crouch),
			frame(-20,28,-7, {103,3,3,9}, {-18,-12,-26,54}, drive),
			frame(-21,36,-9, {93,9,-5,16}, {-26,-9,-29,61}, drive)),
		clip("LeftHook",
			frame(-12,26,-8, {46,3,8,82}, {12,-22,-54,69}),
			frame(-14,-39,8, {24,9,15,83}, {78,-25,-35,54,-8,-14}),
			frame(-16,-48,11, {10,9,17,86}, {73,-36,-11,64,-5,-18})),
		clip("RisingFist",
			frame(-28,-21,-12, {-23,-5,17,52}, {44,-3,-19,88}, crouch),
			frame(3,20,7, {79,6,9,57,-6}, {9,-8,-26,76}, drive),
			frame(8,27,9, {112,5,12,41,-7}, {-8,-6,-33,68}, drive)),
		clip("HighSnap",
			frame(-12,9,6, {51,0,23,64}, {63,-9,-17,54}, chamber),
			frame(17,20,11, {-27,-9,36,25}, {58,-12,-22,63},
				{RightHip=rot(107,2,6),RightKnee=rot(-9),RightAnkle=rot(-24),LeftHip=rot(4,18,-4)}),
			frame(10,24,9, {-12,0,37,45}, {47,-12,-23,68}, chamber), true),
	},
	Guy = {
		clip("LeafWhirlwind",
			frame(-19,-48,9,{47,12,36,62},{44,-6,-29,74},chamber),
			frame(13,31,-26,{-34,0,51,32},{68,11,-47,59},{RightHip=rot(107,8,24),RightKnee=rot(-7),RightAnkle=rot(-23),LeftHip=rot(7,22,4)}),
			frame(-18,59,-18,{-23,12,28,35},{56,0,-44,72},chamber),true),
		clip("RisingFist",
			frame(-31,-27,-8,{-29,18,29,87},{71,2,-11,60},crouch),
			frame(7,23,6,{110,8,15,49},{32,2,-23,87},drive),
			frame(10,34,9,{132,5,24,32},{17,4,-26,93},drive)),
		clip("HeelDrop",
			frame(15,10,12,{47,0,36,51},{51,0,-23,60},{LeftHip=rot(141,0,-15),LeftKnee=rot(-22)}),
			frame(-25,-11,8,{14,15,51,21},{-23,10,-42,46},{LeftHip=rot(108,0,-9),LeftAnkle=rot(-20)}),
			frame(-37,-24,6,{27,8,47,43},{18,-9,-37,31},crouch),true),
	},
	Kakashi = {
		clip("ParryCounter",
			frame(-12,20,-7, {64,23,17,72}, {15,-5,-8,91}),
			frame(-13,-22,4, {48,9,11,88}, {98,-4,-6,7}),
			frame(-10,-24,5, {37,0,9,92}, {85,-10,-11,24})),
		clip("Elbow",
			frame(-13,-25,9, {35,-9,49,106}, {64,-12,-14,50}, crouch),
			frame(-16,34,-7, {102,33,8,122}, {42,-12,-10,79}, drive),
			frame(-15,44,-8, {99,39,-9,116}, {31,-6,-16,90}, drive)),
		clip("LowSweep",
			frame(-18,-22,5, {29,-3,22,81}, {56,-14,-17,62},
				{RightHip=rot(41,-24,38),RightKnee=rot(-65),LeftHip=rot(10,16,-7)}),
			frame(4,34,17, {-15,3,48,37}, {57,-12,-21,64},
				{RightHip=rot(68,13,14),RightKnee=rot(-14),RightAnkle=rot(-21),LeftHip=rot(7,34,-6)}),
			frame(2,45,14, {-9,0,39,53}, {49,-13,-16,66},
				{RightHip=rot(53,22,-9),RightKnee=rot(-43),LeftHip=rot(6,29,-6)}), true),
		clip("Backfist",
			frame(-10,33,4, {59,18,12,62}, {62,-28,14,104}),
			frame(-9,-23,-5, {39,10,13,89}, {101,11,-11,14,-9,21}),
			frame(-10,-36,-8, {37,8,13,84}, {88,20,-42,27,-4,19})),
	},
	Madara = {
		-- The gunbai points down the hand's local -Z. The wrist rolls the face
		-- through each cut, keeping the grip outside the chest on the return.
		clip("GunbaiSweep",
			frame(-9,-33,5, {48,-19,51,41,-11,35}, {64,-5,-12,54}, crouch),
			frame(-16,24,-6, {86,7,13,12,-74,59}, {-7,-14,-33,51}, drive),
			frame(-18,41,-9, {78,13,5,20,-61,72}, {-14,-18,-37,59}, drive)),
		clip("GunbaiBackhand",
			frame(-13,36,-6, {51,16,1,73,-44,-55}, {20,-7,-31,77}),
			frame(-12,4,5, {94,9,4,10,-80,-60}, {12,-2,-22,66}, drive),
			frame(-9,-33,9, {81,-19,42,26,-57,-71}, {32,-9,-18,75})),
		clip("GunbaiRise",
			frame(-29,-26,-9, {15,-12,23,43,-61,54}, {64,-8,-9,68}, crouch),
			frame(-7,16,3, {63,8,12,27,-65,12}, {26,-4,-23,63}, drive),
			frame(3,23,6, {105,14,24,35,-70,16}, {8,-7,-27,58}, drive)),
		clip("GunbaiDrop",
			frame(7,-21,8, {120,-2,28,28,-56,5}, {36,4,-7,83}),
			frame(-22,18,-8, {107,6,5,6,-85,6}, {-10,-10,-21,55}, drive),
			frame(-25,24,-9, {79,8,6,19,-88,-7}, {-19,-9,-27,65}, crouch)),
	},
	Nagato = {
		clip("PalmPress",
			frame(-3,-14,0, {30,6,8,84,22}, {11,-6,-16,28}),
			frame(-7,14,-3, {95,6,3,5,37}, {6,-9,-19,25}),
			frame(-8,17,-3, {92,8,2,12,31}, {8,-10,-20,27})),
		clip("LeftDraw",
			frame(-5,16,-4, {31,10,14,57}, {55,-21,-42,53,15}),
			frame(-11,-18,2, {14,7,26,46}, {105,-5,-7,11,19,-11}),
			frame(1,-4,3, {22,8,20,59}, {48,-8,-13,75,-12,-22})),
		clip("DownwardPalm",
			frame(3,-18,6, {136,-15,28,31,12}, {35,-5,-12,55}),
			frame(-15,18,-6, {91,8,1,16,28,9}, {8,-7,-25,34}, drive),
			frame(-19,24,-7, {57,12,0,21,25,8}, {9,-5,-26,35}, drive)),
		clip("DoublePress",
			frame(-9,0,0, {26,11,12,88,20}, {26,-11,-12,88,20}, crouch),
			frame(-12,0,0, {99,12,-10,7,32}, {99,-12,10,7,32}, drive),
			frame(-9,0,0, {93,4,10,13,29}, {93,-4,-10,13,29}, drive)),
	},
}

local function mixPose(a: Pose, b: Pose, t: number): Pose
	local result: Pose = {}
	local w = t*t*(3-2*t)
	for joint, v in a do
		local u = b[joint]
		local value = angles(v[1]+(u[1]-v[1])*w, v[2]+(u[2]-v[2])*w, v[3]+(u[3]-v[3])*w)
		if joint == "Root" then value[4] = (v[4] or 0)*(1-w) + (u[4] or 0)*w end
		result[joint] = value
	end
	return result
end

function Poses.melee(hero: string, serial: number, phase: number, contact: number): (Pose?, boolean, string?)
	local moves = styles[hero]
	if not moves then return nil, false, nil end
	local move = moves[(math.max(1,serial)-1) % #moves + 1]
	local p = math.clamp(phase,0,1)
	local hit = math.clamp(contact,.1,.8)
	local wind, finish = hit*.45, hit+(1-hit)*(if move.kick then .44 else .31)
	local entry = if hero == "Madara" then fanGuard elseif hero:sub(1,5) == "Guard" then sentry else guard
	local pose = if p < wind then mixPose(entry, move.wind, p/wind)
		elseif p < hit then mixPose(move.wind, move.hit, (p-wind)/(hit-wind))
		elseif p < finish then mixPose(move.hit, move.follow, (p-hit)/(finish-hit))
		else mixPose(move.follow, entry, (p-finish)/(1-finish))
	return pose, move.kick, move.name
end

function Poses.sample(key: string, time: number, phase: number): Pose
	local breathe = math.sin(time * 2.4)
	local pose: Pose = { Waist = angles(-0.05 + breathe * 0.025), Neck = angles(0.02),
		LeftShoulder = angles(0.12, 0, -0.12), RightShoulder = angles(0.12, 0, 0.12),
		LeftElbow = angles(0.14), RightElbow = angles(0.14) }
	if key == "Run" then
		local stride = math.sin(time * 13)
		pose.Waist = angles(-0.43, stride * 0.035); pose.Neck = angles(0.3)
		pose.LeftShoulder = angles(-1.05, 0, -0.13); pose.RightShoulder = angles(-1.05, 0, 0.13)
		pose.LeftElbow = angles(0.12); pose.RightElbow = angles(0.12)
		pose.LeftHip = angles(stride * 0.9); pose.RightHip = angles(-stride * 0.9)
		pose.LeftKnee = angles(-math.max(0, -stride) * 1.05); pose.RightKnee = angles(-math.max(0, stride) * 1.05)
	elseif key=="KcmRasenganPull" or key=="KcmRasenganWave" then
  local gather=math.sin(math.clamp(phase,0,1)*math.pi)
  pose.Waist=angles(-.16);pose.Neck=angles(.12)
  pose.RightShoulder=angles(1.4,0,-.7);pose.LeftShoulder=angles(1.4,0,.7)
  local elbow=if key=="KcmRasenganPull" then .2+gather*1.6 else 1.6*(1-phase)
  pose.RightElbow=angles(elbow);pose.LeftElbow=angles(elbow)
	elseif key == "Stun" then
		pose.Waist = angles(0.23, 0, math.sin(time * 32) * 0.035); pose.Neck = angles(-0.25)
		pose.LeftShoulder = angles(-0.3, 0, -0.35); pose.RightShoulder = angles(-0.3, 0, 0.35)
		pose.LeftKnee = angles(-0.22); pose.RightKnee = angles(-0.22)
	elseif key=="Meditation" then
        local breath=math.sin(time*2)*.025
        pose.Waist=angles(.05+breath); pose.Neck=angles(-.1-breath)
        pose.LeftHip=angles(1.2,0,-.6); pose.RightHip=angles(1.2,0,.6)
        pose.LeftKnee=angles(-1.7); pose.RightKnee=angles(-1.7)
        pose.LeftShoulder=angles(.4,0,.3); pose.RightShoulder=angles(.4,0,-.3)
        pose.LeftElbow=angles(.9); pose.RightElbow=angles(.9)
    elseif key=="SagePrepare" then
        pose.Waist=angles(.08); pose.Neck=angles(-.08)
        pose.LeftShoulder=angles(.9,-.15,.6); pose.RightShoulder=angles(.9,.15,-.6)
        pose.LeftElbow=angles(1.6); pose.RightElbow=angles(1.6)
        pose.LeftWrist=angles(0,0,.3); pose.RightWrist=angles(0,0,-.3)
    elseif key == "ShadowClones" then
		local seal = math.clamp(phase / 0.16, 0, 1) * (1 - math.clamp((phase - 0.62) / 0.38, 0, 1))
		local sign = math.sin(phase * math.pi * 6) * 0.2 * seal
		pose.LeftShoulder = angles(1.05 * seal, -0.15, 0.7 * seal); pose.RightShoulder = angles(1.05 * seal, 0.15, -0.7 * seal)
		pose.LeftElbow = angles((1.45 + sign) * seal); pose.RightElbow = angles((1.45 - sign) * seal)
		pose.LeftWrist = angles(0, sign, 0.55 * seal); pose.RightWrist = angles(0, -sign, -0.55 * seal)
		pose.Waist = angles(-0.18 * seal); pose.Neck = angles(0.12 * seal)
	elseif key == "RasenganPrepare" or key == "RasenganHelper" or key == "OdamaPrepare" or key == "RasenshurikenPrepare" then
		local circle = time * 13
		local gather = math.clamp(phase / .6, 0, 1)
		gather = gather * gather * (3 - 2 * gather)
		pose.Waist = angles(-.08, -.18); pose.Neck = angles(.1)
		pose.RightShoulder = angles(.65,-.2,-.18); pose.RightElbow = angles(1.25)
		pose.LeftShoulder = angles(1.05,-.2,.65); pose.LeftElbow = angles(1.5)
		pose.RightWrist = angles(-.12,0,-.1)
		pose.LeftWrist = angles(math.sin(circle)*.2,math.cos(circle)*.25,.2)
		if key == "OdamaPrepare" then
			-- The support hand moves outward as the sphere grows, rather than
			-- repeating the small-ball stirring gesture throughout the upgrade.
			pose.Waist = angles(-.12,-.24); pose.Neck = angles(.05)
			pose.RightShoulder = angles(.65+.45*gather,-.1,-.4)
			pose.RightElbow = angles(1.25-.8*gather)
			pose.LeftShoulder = angles(1.1,.45,.35)
			pose.LeftElbow = angles(1.5-.8*gather)
			pose.LeftWrist = angles(-.15,0,.45)
		elseif key == "RasenshurikenPrepare" then
			-- Lift the wind blade above the right shoulder: readable in the
			-- third-person silhouette without turning it into a thrown attack.
			pose.Waist = angles(-.05,-.18); pose.Neck = angles(-.12*gather)
			pose.RightShoulder = angles(.65+2.05*gather,-.12,-.32)
			pose.RightElbow = angles(1.25-1.05*gather)
			pose.RightWrist = angles(-.1,0,-.1)
			pose.LeftShoulder = angles(.9,-.15,.55)
			pose.LeftElbow = angles(1.3)
		end
	elseif key == "RasenshurikenThrow" then
          local wind=math.clamp(phase/.25,0,1)
          local release=math.clamp((phase-.25)/.23,0,1)
        pose.Waist=angles(-.1-.25*release,-.5*wind+.95*release)
        pose.Neck=angles(.1)
        pose.RightShoulder=angles(2.7+.35*wind-1.7*release,-.15,-.35)
        pose.RightElbow=angles(.25+.65*wind-.85*release)
        pose.LeftShoulder=angles(.7-.4*release,0,.7);pose.LeftElbow=angles(1.1)
        pose.RightHip=angles(.3*release);pose.LeftHip=angles(-.25*release)
    elseif key == "RasenganStrike" or key == "OdamaStrike" or key == "RasenshurikenStrike" then
		local extend = math.clamp(phase/.2,0,1)
		pose.Waist = angles(-.2,.35*extend); pose.Neck = angles(.08)
		pose.RightShoulder = angles(.6+1.1*extend,-.1,-.15); pose.RightElbow = angles(.9*(1-extend))
		pose.RightWrist = angles(-.1,0,-.1)
		pose.LeftShoulder = angles(.45,0,.35); pose.LeftElbow = angles(1.2)
		if key == "OdamaStrike" then
			pose.Waist = angles(-.32,.18*extend)
			pose.RightShoulder = angles(1.1+.5*extend,-.1,-.32); pose.RightElbow = angles(.45*(1-extend))
			pose.LeftShoulder = angles(1.15+.3*extend,.45,.3); pose.LeftElbow = angles(.65*(1-extend))
			pose.LeftWrist = angles(-.15,0,.45)
		elseif key == "RasenshurikenStrike" then
			pose.Waist = angles(-.24,.4*extend)
			pose.RightShoulder = angles(2.7-1.05*extend,-.12,-.32); pose.RightElbow = angles(.2*(1-extend))
			pose.LeftShoulder = angles(.6,0,.65); pose.LeftElbow = angles(1.25)
		end
		pose.RightHip = angles(.25); pose.LeftHip = angles(-.2)
	elseif key == "SideKick" or key == "PowerKick" then
		local impact = if key == "PowerKick" then .44 else .42
		local chamber = math.clamp(phase / (impact * .6), 0, 1)
		local drive = math.clamp((phase - impact*.6) / (impact*.4), 0, 1)
		local recover = math.clamp((1-phase) / (1-impact), 0, 1)
		pose.Waist = angles(-.12, (.35 + drive*.65)*recover, -.28*recover)
		pose.RightHip = angles((.9 + drive*.45)*chamber*recover, -.5*recover, -.65*drive*recover)
		pose.RightKnee = angles(-1.65*chamber*(1-drive)*recover)
		pose.LeftHip = angles(-.12, .32*drive*recover)
		pose.RightElbow = angles(1.3*recover)
		pose.LeftShoulder = angles(.9*recover, 0, -.4*recover)
	elseif string.match(key, "^Punch%d$") or key == "HeavyPunch" then
		local heavy = key == "HeavyPunch"
		local contact = if heavy then 0.327 else if key == "Punch3" then 0.4 else 0.357
		local thrust = if phase < contact * 0.4 then -0.25 * phase / (contact * 0.4)
			elseif phase <= contact then -0.25 + 1.25 * math.clamp((phase - contact * 0.4) / (contact * 0.6), 0, 1)
			else 1 - math.clamp((phase - contact) / (1 - contact), 0, 1)
		local left = key == "Punch2"
		local sign = if left then -1 else 1
		pose.Waist = angles(if heavy then -0.3 * thrust else -0.08, sign * (-0.35 + thrust * (if heavy then 1.2 else 0.7)))
		pose[left and "LeftShoulder" or "RightShoulder"] = angles((if key == "Punch3" then 2.1 else 1.6) * thrust, sign * 0.18, sign * 0.16)
		pose[left and "LeftElbow" or "RightElbow"] = angles(1.35 * (1 - thrust))
		pose[left and "RightShoulder" or "LeftShoulder"] = angles(0.65, 0, sign * 0.2)
		pose[left and "RightElbow" or "LeftElbow"] = angles(1.3)
		if heavy then pose.RightHip = angles(0.55 * thrust); pose.LeftHip = angles(-0.35 * thrust)
		elseif key == "Punch3" then pose.RightHip = angles(0.3 * thrust); pose.RightKnee = angles(-0.4 * thrust) end
	end
	return pose
end
function Poses.useStride(pose: Pose, time: number)
	local run = Poses.sample("Run",time,0)
	for _, joint in {"LeftHip","RightHip","LeftKnee","RightKnee","LeftAnkle","RightAnkle","Root"} do
		pose[joint] = run[joint]
	end
end

function Poses.holdRasengan(pose: Pose, time: number, variant: string?): Pose
	-- Upper-body overlay deliberately leaves hips/knees/ankles untouched so all
	-- three techniques can be carried while moving under existing server rules.
	pose.RightShoulder = angles(.55,-.25,-.22)
	pose.RightElbow = angles(1.15 + math.sin(time*3)*.025)
	pose.RightWrist = angles(-.15,0,-.1)
	if variant == "Odama" then
		pose.Waist = angles(-.12,-.24)
		pose.RightShoulder = angles(1.1,-.1,-.4); pose.RightElbow = angles(.45)
		pose.LeftShoulder = angles(1.1,.45,.35); pose.LeftElbow = angles(.7)
		pose.LeftWrist = angles(-.15,0,.45)
	elseif variant == "Rasenshuriken" then
		pose.Waist = angles(-.07,-.18); pose.Neck = angles(-.1)
		pose.RightShoulder = angles(2.7,-.12,-.32); pose.RightElbow = angles(.2)
		pose.LeftShoulder = angles(.9,-.15,.55); pose.LeftElbow = angles(1.3)
	end
	return pose
end
return Poses
