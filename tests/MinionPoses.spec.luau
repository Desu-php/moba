--!strict
local Poses = require("../src/shared/Combat/MinionPoses")
local Hero = require("../src/shared/Combat/HeroPoses")
local Lane = require("../src/shared/Game/LaneRules")
local Config = require("../src/shared/Config/MinionConfig")
local count = 0
local function check(condition: boolean, message: string)
	assert(condition, message)
	count += 1
end
local function near(a: number,b: number): boolean return math.abs(a-b)<.00001 end
for _,kind in {"Melee","Ranged"} do
	local base = Config.Types[kind].AttackCooldown
	for _,delay in {base,.65,base*1.8} do
		local wind = Lane.windup(kind,delay)
		local travel = if kind=="Ranged" then Config.ProjectileDuration else 0
		local flight = math.min(wind*.5,travel)
		local function at(time: number)
			return Poses.state(false,false,false,8,time,10,wind,delay,travel)
		end
		check(at(10-wind-.001)=="Run","no invented windup")
		check(at(10-wind+.001)=="Attack","plant feet during windup")
		local state,phase,hit,span = at(10-flight)
		check(state=="Attack" and near(phase,hit) and near(span,flight),"release aligns to contact")
		check(near(Poses.blend(1/60,phase,hit),1),"no blend lag at release")
		local duration = math.min(delay,wind+Poses.AttackDuration)
		check(at(10-wind+duration-.001)=="Attack","recovery is part of attack")
		check(at(10-wind+duration+.001)=="Run","recovery must end")
		for _,style in (if kind=="Ranged" then {"GuardThrow"} else {"GuardSlash","GuardBackhand"}) do
			local prev = assert((Hero.melee(style,1,0,hit)))
			local peak = 0
			for i=1,120 do
				local pose = assert((Hero.melee(style,1,i/120,hit)))
				local joints = 0
				for name,values in pose do
					joints+=1
					for axis=1,3 do
						local angle = values[axis]
						check(math.abs(angle)<math.pi, "finite joint rotation")
						peak = math.max(peak,math.abs(angle-prev[name][axis]))
					end
				end
				check(joints==15,"every strike poses 15 joints")
				prev = pose
			end
			check(peak<.28,"no abrupt change through windup, contact and recovery")
		end
	end
end
check(Poses.state(true,true,true,8,10,10,.38,1.2,0)=="Dead","death wins")
check(Poses.state(false,true,false,8,10,10,.38,1.2,0)=="Stun","stun cancels")
check(Poses.state(false,false,true,8,10,10,.38,1.2,0)=="Idle","combat disabled")
check(Poses.state(false,false,false,0,10,nil,.38,1.2,0)=="Idle","cancelled hit")
check(Poses.fall(1).Root[3]>1.4 and Poses.fall(1).Root[4]<-1.8,"fall before corpse removal")
check(Poses.interval(50,true,false)==0 and Poses.interval(120,true,true)==0,"no frame skips in combat")
check(Poses.interval(120,true,false)==1/30 and Poses.interval(20,false,false)==.25,"detail budget")
local dt = 1/60
check(near(1-Poses.blend(dt*2,0,0),(1-Poses.blend(dt,0,0))^2),"frame-rate independent transitions")
print(string.format("[MinionPoses] PASS %d checks",count))
