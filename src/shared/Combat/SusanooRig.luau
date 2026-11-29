--!strict
-- Joint pivots in character-root space for the complete form. Forearms inherit
-- shoulder rotation, shins inherit hips; mesh centres are never used as joints.
local Visual=require("../Config/SusanooVisualConfig")
local R={}
R.Order={"Waist","Neck","RightShoulder","RightElbow","RightWrist","LeftShoulder","LeftElbow","LeftWrist","RightHip","RightKnee","LeftHip","LeftKnee","RightWing","LeftWing"}
R.Joints={
 Waist={parent="",at=Vector3.new(0,7.4,1.4)},Neck={parent="Waist",at=Vector3.new(0,12.7,.6)},
 RightShoulder={parent="Waist",at=Vector3.new(2.45,12.9,1.3)},RightElbow={parent="RightShoulder",at=Vector3.new(3.4,9.6,1.7)},RightWrist={parent="RightElbow",at=Vector3.new(5.9,7.4,2)},
 LeftShoulder={parent="Waist",at=Vector3.new(-2.45,12.9,1.3)},LeftElbow={parent="LeftShoulder",at=Vector3.new(-3.5,9.8,1.7)},LeftWrist={parent="LeftElbow",at=Vector3.new(-6.6,7.5,2)},
 RightHip={parent="",at=Vector3.new(1.35,7,2.2)},RightKnee={parent="RightHip",at=Vector3.new(1.5,2.9,2.1)},
 LeftHip={parent="",at=Vector3.new(-1.35,7,2.2)},LeftKnee={parent="LeftHip",at=Vector3.new(-1.5,2.9,1.9)},
 RightWing={parent="Waist",at=Vector3.new(1.7,11,2.6)},LeftWing={parent="Waist",at=Vector3.new(-1.7,11,2.6)},
 } :: {[string]:{parent:string,at:Vector3}}
function R.point(point:Vector3,form:number):Vector3
 return if form==2 then Vector3.new(0,Visual.OrdinaryHeight,0)+(point-Vector3.new(0,Visual.CompleteHeight,0))*(Visual.OrdinaryScale/Visual.CompleteScale) else point
end
function R.frames(pose:{[string]:{number}},form:number):{[string]:CFrame}
 local result:{[string]:CFrame}={}
 for _,name in R.Order do
  local joint=R.Joints[name];local pivot=R.point(joint.at,form);local angles=pose[name] or {0,0,0}
  result[name]=(result[joint.parent] or CFrame.identity)*CFrame.new(pivot)*CFrame.Angles(angles[1],angles[2],angles[3])*CFrame.new(-pivot)
 end
 return result
end
return R
