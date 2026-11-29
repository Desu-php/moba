--!strict
local P=require("../src/shared/Combat/SusanooPoses")
local count=0
local function check(ok:boolean,name:string) assert(ok,name);count+=1 end
local function difference(a:P.Pose,b:P.Pose):number
 local largest=0
 for joint,angles in a do for i=1,3 do largest=math.max(largest,math.abs(angles[i]-b[joint][i])) end end
 return largest
end
for _,contact in {.15,.35,.6,.8} do
 for serial=1,2 do
  local start=P.ordinaryAttack(0,contact,serial)
  check(difference(start,P.ordinaryAttack(1,contact,serial))==0,"recovery returns to guard")
  local previous=start
  for step=1,200 do
   local pose=P.ordinaryAttack(step/200,contact,serial)
   check(difference(previous,pose)<.21,"continuous windup/contact/recovery without pose jumps")
   for _,angles in pose do for _,value in angles do assert(value==value and math.abs(value)<4,"finite bounded articulation") end end
   previous=pose
  end
 end
end
local right=P.ordinaryAttack(.35,.35,1);local left=P.ordinaryAttack(.35,.35,2)
check(right.RightShoulder[1]>right.LeftShoulder[1] and left.LeftShoulder[1]>left.RightShoulder[1],"both arms take turns reaching into impact")
check(right.Waist[2]*left.Waist[2]<0,"torso follows each punch")
check(difference(P.ordinaryIdle(0,0,0,false,0,0,0),P.ordinaryIdle(1,0,0,false,0,0,0))>.02,"idle breathing")
local run=P.ordinaryIdle(0,1,1,false,0,1,0)
check(run.RightShoulder[1]~=run.LeftShoulder[1],"counter swing while moving")
check(P.ordinaryIdle(0,0,1,false,1,0,0).Waist[3]*P.ordinaryIdle(0,0,1,false,-1,0,0).Waist[3]<0,"strafe leans match direction")
check(P.ordinaryIdle(0,0,0,false,0,0,1).Neck[2]*P.ordinaryIdle(0,0,0,false,0,0,-1).Neck[2]<0,"head counterbalances turns")
check(difference(P.recoil(run,0),run)==0 and difference(P.recoil(run,1),run)>.1,"hit response settles back")
check(difference(P.attack(0,.5,1),P.attack(1,.5,1))==0,"complete form attack retained")
print("ALL PASS: "..count.." ordinary Susanoo motion checks")
