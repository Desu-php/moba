--!strict
-- Angles are in the same R15 joint space as HeroPoses. Phases are relative to the server cast.
type Pose = {[string]: {number}}
local P = {}
P.duration = {
	KakashiEarthWall=.75, KakashiWaterWall=.95, KakashiClone=.55, KakashiWolf=.76,
	KakashiRaiden=3, KakashiKunai=.46, KakashiDive=.40, KakashiEmerge=.56,
	KakashiNinken=.83, KakashiPakkun=.70, KakashiSharingan=.56, KakashiMangekyo=.72,
	KakashiGenjutsu=.8, KakashiKamui=1.5, KakashiShelter=2, KakashiRescue=2,
} :: {[string]: number}
local function blend(base:Pose,joint:string,x:number,y:number,z:number,weight:number)
	local v=base[joint] or {0,0,0}
	base[joint]={v[1]+(x-v[1])*weight,v[2]+(y-v[2])*weight,v[3]+(z-v[3])*weight}
end
function P.sample(id:string,t:number,base:Pose,yaw:number,pitch:number):Pose
	local w=math.clamp(math.min(t/.12,(1-t)/.13),0,1)
	local function joint(key:string,x:number,y:number,z:number) blend(base,key,x,y,z,w) end
	local function arms(rx:number,rz:number,re:number,lx:number,lz:number,le:number)
		joint("RightShoulder",rx,.07,rz);joint("RightElbow",re,0,0)
		joint("LeftShoulder",lx,-.07,lz);joint("LeftElbow",le,0,0)
	end
	local function crouch(depth:number)
		joint("LeftHip",depth,0,-.09);joint("RightHip",depth*.82,0,.12)
		joint("LeftKnee",-depth*1.45,0,0);joint("RightKnee",-depth*1.25,0,0)
		base.Root={0,0,0,-depth*.65*w}
	end
	if id=="KakashiKamui" or id=="KakashiRescue" or id=="KakashiShelter" or id=="KakashiGenjutsu" then
		local selfCast=id=="KakashiShelter"
		joint("Waist",-.16,yaw*.4,0);joint("Neck",pitch+.1,yaw*.6,-.13)
		if selfCast then arms(.58,-.22,.9,1.08,.23,1.8)
		elseif id=="KakashiGenjutsu" then arms(.42,-.08,1.16,.14,.1,.53)
		else arms(.12,.23,.55,.62,.19,1.42) end
	elseif id=="KakashiSharingan" or id=="KakashiMangekyo" then
		local lift=math.sin(t*math.pi)
		joint("Waist",-.05,-.11*lift,0)
		arms(.13,.10,.32,1.06+.46*lift,.40-.25*lift,1.74)
		joint("LeftWrist",-.28,.08,-.24);joint("Neck",-.08+.18*t,-.24,-.12)
	elseif id=="KakashiKunai" then
		local release=math.clamp((t-.32)/.27,0,1)
		arms(1.9-.46*release,.53-.69*release,1.8-1.72*release,.4,-.18,.58)
		joint("Waist",-.16,.48-.91*release,0);joint("RightWrist",-.55+.91*release,0,0)
	elseif id=="KakashiWolf" or id=="KakashiRaiden" then
		local wolf=id=="KakashiWolf"
		arms(if wolf then 1.4 else .43,if wolf then -.15 else .93,.12,-.43,-.25,.35)
		joint("Waist",if wolf then -.19 else -.54,-.25,0);joint("Neck",.20,.17,0)
		if not wolf then
			if t<1/6 then crouch(.53);return base end
			local step=math.sin((t-1/6)*3*17)
			joint("LeftHip",step*.74,0,0);joint("RightHip",-step*.74,0,0)
			joint("LeftKnee",-math.max(step,0)*.8,0,0);joint("RightKnee",math.min(step,0)*.8,0,0)
		end
	elseif id=="KakashiDive" or id=="KakashiEmerge" then
		local depth=if id=="KakashiEmerge" then (1-t) else t
		crouch(.3+.94*depth);arms(.58,-.30,.86,.83,.38,.65)
		joint("Waist",-.2-.40*depth,0,0);joint("Neck",.28,0,0)
	else
		local beat=math.sin(t*math.pi*(if id=="KakashiWaterWall" then 8 else 4))
		local release=math.clamp((t-.43)/.3,0,1)
		local ground=id=="KakashiNinken" or id=="KakashiPakkun" or id=="KakashiEarthWall"
		local press=if ground then release else 0
		arms(.96-.12*press,-.47+.29*press,1.5-1.43*press,
			.99-.56*press,.48+.14*press,1.51-.71*press)
		joint("RightWrist",.22*beat,0,-.28*(1-press));joint("LeftWrist",-.22*beat,0,.28*(1-press))
		joint("Waist",-.10-.84*press,0,0);joint("Neck",.09+.25*press,0,0)
		if ground then crouch(press*(if id=="KakashiPakkun" then .75 else 1.12)) end
		if id=="KakashiWaterWall" then joint("Waist",-.14,-.36+.65*t,0);joint("Neck",.13,.18,0) end
		if id=="KakashiClone" then joint("RightWrist",-.1,-.45,.6);joint("LeftWrist",.2,.4,-.6) end
	end
	return base
end
return P
