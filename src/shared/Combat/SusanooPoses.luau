--!strict
-- Authored joint rotations (radians); no Roblox dependency, damage or locomotion.
export type Pose = {[string]: {number}}
local P={}
local function smooth(t:number):number t=math.clamp(t,0,1);return t*t*(3-2*t) end
local function blend(a:Pose,b:Pose,t:number):Pose
 local out:Pose={};t=smooth(t)
 for k,v in a do local w=b[k] or v;out[k]={v[1]+(w[1]-v[1])*t,v[2]+(w[2]-v[2])*t,v[3]+(w[3]-v[3])*t} end
 return out
end
local guard:Pose={Waist={0,0,0},Neck={0,0,0},RightShoulder={.12,0,-.1},RightElbow={.25,0,0},RightWrist={0,0,0},
 LeftShoulder={.08,0,.1},LeftElbow={.3,0,0},LeftWrist={0,0,0},RightHip={0,0,0},LeftHip={0,0,0},RightKnee={0,0,0},LeftKnee={0,0,0},
 RightWing={0,-.9,.1},LeftWing={0,.9,-.1}}
function P.idle(time:number,stride:number,movement:number,airborne:boolean):Pose
 local p=table.clone(guard);local breath=math.sin(time*1.8);movement=math.clamp(movement,0,1)
 p.Waist={-.06*movement+.012*breath,.025*math.sin(stride)*movement,.025*math.sin(stride)*movement}
 p.Neck={-.012*breath,math.sin(time*.65)*.045,0}
 for _,side in {"Right","Left"} do
  local sign=if side=="Right" then 1 else -1;local step=math.sin(stride)*sign*movement
  p[side.."Hip"]={step*.28,0,0};p[side.."Knee"]={-math.max(0,-step)*.42,0,0}
  p[side.."Shoulder"]={.12-step*.16,0,-sign*(.1+breath*.012)}
  p[side.."Wing"]={.035*breath,-sign*(.9-.15*movement),sign*(.1+.025*breath)}
  if airborne then p[side.."Hip"]={.16,0,sign*.05};p[side.."Knee"]={-.45,0,0};p[side.."Wing"]={-.1,-sign*.3,sign*.05} end
 end
 return p
end
-- The upper-body form guards Sasuke with open elbows, rather than hanging rigidly.
local ordinary:Pose=table.clone(guard)
ordinary.RightShoulder={.24,.08,-.12};ordinary.LeftShoulder={.24,-.08,.12}
ordinary.RightElbow={.5,.06,.05};ordinary.LeftElbow={.5,-.06,-.05}
function P.ordinaryIdle(time:number,stride:number,movement:number,airborne:boolean,side:number,forward:number,turn:number):Pose
 local p=table.clone(ordinary);local breath=math.sin(time*1.65)
 movement=math.clamp(movement,0,1);side=math.clamp(side,-1,1);forward=math.clamp(forward,-1,1);turn=math.clamp(turn,-1,1)
 local gait=math.sin(stride);local counter=math.sin(stride-.4)
 p.Waist={-.1*forward*movement+.026*breath,.09*gait*movement-.14*turn,-.065*side*movement-.05*turn}
 p.Neck={.035*forward*movement-.018*breath,-.055*gait*movement+.1*turn,.035*side*movement}
 for _,s in {"Right","Left"} do
  local sign=if s=="Right" then 1 else -1
  p[s.."Shoulder"]={.24-sign*.18*counter*movement+.025*breath,sign*.08+.08*turn,-sign*(.12+.02*breath)-side*.04*movement}
  p[s.."Elbow"]={.5+sign*.12*math.sin(stride-.8)*movement+.035*breath,sign*.06,sign*.05}
  p[s.."Wrist"]={.025*math.sin(time*1.65-.5),0,sign*.03*breath}
  if airborne then p[s.."Shoulder"]={.4,sign*.08,-sign*.22};p[s.."Elbow"]={.7,sign*.06,sign*.05} end
 end
 return p
end
function P.ordinaryAttack(phase:number,contact:number,serial:number):Pose
 if phase<=0 or phase>=1 then return table.clone(ordinary) end
 contact=math.clamp(contact,.12,.85)
 local right=serial%2~=0;local arm=if right then "Right" else "Left";local other=if right then "Left" else "Right";local sign=if right then 1 else -1
 local wind=table.clone(ordinary);local hit=table.clone(ordinary);local follow=table.clone(ordinary)
 wind.Waist={.06,-sign*.22,sign*.025};wind.Neck={-.03,sign*.12,0}
 wind[arm.."Shoulder"]={.35,sign*.45,-sign*.1};wind[arm.."Elbow"]={.65,0,sign*.1}
 wind[other.."Shoulder"]={.4,-sign*.1,sign*.18};wind[other.."Elbow"]={.72,0,0}
 hit.Waist={-.16,sign*.22,-sign*.04};hit.Neck={.08,-sign*.15,0}
 hit[arm.."Shoulder"]={.55,sign*1.7,sign*.08};hit[arm.."Elbow"]={.16,0,sign*.3};hit[arm.."Wrist"]={-.18,0,0}
 hit[other.."Shoulder"]={.2,-sign*.08,sign*.15};hit[other.."Elbow"]={.7,0,0}
 follow.Waist={-.1,sign*.3,-sign*.03};follow.Neck={.06,-sign*.18,0}
 follow[arm.."Shoulder"]={.45,sign*1.8,sign*.16};follow[arm.."Elbow"]={.26,0,sign*.22}
 local hold=contact*.3;local through=contact+(1-contact)*.22
 if phase<hold then return blend(ordinary,wind,phase/hold)
 elseif phase<=contact then return blend(wind,hit,(phase-hold)/(contact-hold))
 elseif phase<through then return blend(hit,follow,(phase-contact)/(through-contact))
 else return blend(follow,ordinary,(phase-through)/(1-through)) end
end
function P.recoil(pose:Pose,weight:number):Pose
 local p=table.clone(pose);weight=math.clamp(weight,0,1)
 local waist=p.Waist;local neck=p.Neck
 p.Waist={waist[1]+.12*weight,waist[2],waist[3]};p.Neck={neck[1]-.09*weight,neck[2],neck[3]}
 return p
end
function P.attack(phase:number,contact:number,serial:number):Pose
 if phase<0 or phase>=1 then return table.clone(guard) end
 contact=math.clamp(contact,.12,.85)
 local sign=if serial%2==0 then -1 else 1
 local wind=table.clone(guard);local hit=table.clone(guard);local follow=table.clone(guard)
 wind.Waist={.04,-.32*sign,0};wind.Neck={-.06,.2*sign,0}
 wind.RightShoulder={1.7,-.25*sign,.28*sign};wind.RightElbow={.95,0,0};wind.RightWrist={-.2,0,.12*sign}
 wind.LeftShoulder={.3,.12,-.15};wind.LeftElbow={.55,0,0}
 hit.Waist={-.16,.3*sign,-.04*sign};hit.Neck={.08,-.18*sign,0}
 hit.RightShoulder={1.25,.3*sign,-.35*sign};hit.RightElbow={.08,0,0};hit.RightWrist={-.85,0,0}
 hit.LeftShoulder={-.18,-.12,-.2};hit.LeftElbow={.4,0,0}
 follow.Waist={-.12,.42*sign,-.05*sign};follow.RightShoulder={.7,.4*sign,-.5*sign};follow.RightElbow={.18,0,0};follow.RightWrist={-.55,0,0}
 local hold=contact*.55;local through=contact+(1-contact)*.28
 if phase<hold then return blend(guard,wind,phase/hold)
 elseif phase<=contact then return blend(wind,hit,(phase-hold)/(contact-hold))
 elseif phase<through then return blend(hit,follow,(phase-contact)/(through-contact))
 else return blend(follow,guard,(phase-through)/(1-through)) end
end
function P.cast(kind:string,phase:number):Pose
 local pose=table.clone(guard);local target=table.clone(guard)
 if kind=="Chidori" then
  target.Waist={-.1,.18,0};target.LeftShoulder={.45,-.15,-.12};target.LeftElbow={.9,0,0}
 elseif kind=="Thrust" then
  target.Waist={-.2,-.3,0};target.LeftShoulder={1.55,.05,-.15};target.LeftElbow={.06,0,0}
 elseif kind=="Bow" then
  target.Waist={0,-.35,0};target.Neck={0,.25,0};target.LeftShoulder={1.48,-.12,-.25};target.LeftElbow={.08,0,0}
  target.RightShoulder={1.25,.3,.55};target.RightElbow={1.55,0,0}
 elseif kind=="Appear" then
  target.Waist={.15,0,0};target.Neck={.18,0,0}
  target.RightShoulder={.55,0,-.45};target.LeftShoulder={.55,0,.45};target.RightElbow={.65,0,0};target.LeftElbow={.65,0,0}
  target.RightWing={0,-1.25,.25};target.LeftWing={0,1.25,-.25}
 end
 if kind=="Appear" then return blend(target,pose,phase) end
 return blend(pose,target,phase)
end
P.blend=blend
return P
