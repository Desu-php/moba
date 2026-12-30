--!nonstrict
-- The imported spirit has rigid upper arms and forearms. Solve the same
-- pivots for both the downloaded armour and its cold-load silhouette.
local Shared=game.ReplicatedStorage.Shared
local Rig=require(Shared.Combat.SusanooRig)
local reach=require(Shared.Config.CombatConfig).Profiles.ItachiSusanoo.MaxTargetDistance
local Spirit={}
local v,cf,rot=Vector3.new,CFrame.new,CFrame.Angles
local function smooth(x:number):number
 x=math.clamp(x,0,1)
 return x*x*(3-2*x)
end
local function joint(name:string):Vector3 return Rig.point(Rig.Joints[name].at,2) end
local right,left=joint("RightWrist"),joint("LeftWrist")
local bladeLength=reach-4.65

function Spirit.build(folder,part,attach)
 local ember,scarlet,amber,light=Color3.fromHex("9F1B15"),Color3.fromHex("FF4116"),Color3.fromHex("FF982D"),Color3.fromHex("FFF0A6")
 local function piece(side:string,name:string,offset:CFrame,size:Vector3,color:Color3,alpha:number,wedge:boolean?)
  local p=part(folder,name,size,color,alpha,if wedge then nil else Enum.PartType.Ball)
  if wedge then Instance.new("SpecialMesh",p).MeshType=Enum.MeshType.Wedge end
  if color==ember then p.Material=Enum.Material.SmoothPlastic end
  attach(p,side.."Wrist",cf(if side=="Right" then right else left)*offset)
  return p
 end
 local function sword(...) return piece("Right",...) end
 -- Bottle, wrapped throat and a tapered, double-edged stream of chakra.
 sword("Gourd",cf(0,-1.08,0),v(1.54,1.76,1.54),ember,.09)
 sword("GourdLip",cf(0,-.58,0),v(1.24,.32,1.24),amber,.14)
 sword("Grip",cf(0,.05,0),v(.68,1.95,.68),ember,.08)
 for i=-1,1 do
  sword("Knuckle",cf(.03,.16+i*.29,-.16)*rot(.05,0,.06*i),v(1.19,.42,.85),ember,.12)
 end
 sword("Guard",cf(0,.74,0),v(1.76,.46,1.14),scarlet,.13)
 sword("Nozzle",cf(0,.93,0),v(1.24,.34,.92),light,.18)
 local length=bladeLength-.88
 local mid=cf(0,.88+length*.5,0)
 sword("Totsuka",mid,v(.42,length,.34),light,.12)
 sword("ChakraSheath",mid,v(1.06,length,.69),scarlet,.58)
 for _,s in {-1,1} do
  sword("Edge",mid*cf(.24*s,0,0)*rot(0,-s*math.pi/2,0),v(.24,length,.5),amber,.19,true)
  sword("FireTongue",cf(.46*s,2.9+.42*s,0)*rot(0,0,-.13*s),v(.46,4.45+s,.4),scarlet,.38)
 end
 -- All layers use a single wrist space, including the moving guard pose.
 local function mirror(...) return piece("Left",...) end
 mirror("Yata",cf(0,0,-.48),v(6.32,6.32,.94),scarlet,.49)
 mirror("MirrorRim",cf(0,0,-.67),v(5.81,5.81,.69),amber,.34)
 mirror("Lacquer",cf(0,0,-.83),v(5.32,5.32,.67),ember,.18)
 mirror("Mirror",cf(0,0,-1),v(4.61,4.61,.54),scarlet,.34)
 -- Darken the backplate seen from the player's camera.
 mirror("Backplate",cf(0,0,-.14),v(5.22,5.22,.68),ember,.16)
 mirror("Brace",cf(0,0,.08),v(2.9,2.9,.52),scarlet,.45)
 mirror("Boss",cf(0,0,-1.22),v(1.54,1.54,.49),amber,.09)
 mirror("Heart",cf(0,0,-1.38),v(.85,.85,.36),light,.15)
 for i=1,6 do
  local axis=rot(0,0,i*math.pi/3)
  mirror("Crest",axis*cf(0,2.82,-.49)*rot(0,0,-.85),v(.68,1.97,.4),scarlet,.32)
  if i%2==0 then
   mirror("Comma",axis*cf(0,1.53,-1.24),v(.75,.75,.18),light,0)
   mirror("Tail",axis*cf(.55,1.24,-1.24)*rot(0,0,.91),v(.31,1.48,.15),amber,0)
  end
 end
end

local function arm(side:string,sign:number): ({[string]:CFrame},Vector3,CFrame)->()
 local a,b,c=joint(side.."Shoulder"),joint(side.."Elbow"),joint(side.."Wrist")
 local upper,lower=(b-a).Magnitude,(c-b).Magnitude
 local pole=v(sign,-.72,.45)
 return function(frames:{[string]:CFrame},goal:Vector3,orientation:CFrame)
  local shoulder=frames.Waist*a
  local line=goal-shoulder
  local distance=math.clamp(line.Magnitude,.6,upper+lower-.016)
  local aim=line.Unit
  local along=(upper^2-lower^2+distance^2)/(2*distance)
  local bend=(pole-aim*pole:Dot(aim)).Unit
  local elbow=shoulder+aim*along+bend*math.sqrt(math.max(0,upper^2-along^2))
  local hand=shoulder+aim*distance
  frames[side.."Shoulder"]=cf(shoulder)*CFrame.fromRotationBetweenVectors(b-a,elbow-shoulder)*cf(-a)
  frames[side.."Elbow"]=cf(elbow)*CFrame.fromRotationBetweenVectors(c-b,hand-elbow)*cf(-b)
  frames[side.."Wrist"]=cf(hand)*orientation*cf(-c)
 end
end
local swordArm,shieldArm=arm("Right",1),arm("Left",-1)

function Spirit.animate(frames:{[string]:CFrame},now:number,phase:number,contact:number,serial:number,seal:boolean,guard:number,appear:number,throw:number):boolean
 local breath=math.sin(now*1.8)
 local ready=v(4.04,1.35+.13*breath,-2.34)
 local up=v(.24,.91,-.4)
 local hand,axis=ready,up
 local retract,twist,lean=0,0,0
 local sweeping=false
 if phase>0 and phase<1 then
  contact=math.clamp(contact,.12,.85)
  local swing=if seal or serial%2==1 then 1 else -1
  -- Pass through the target at the replicated hit time without stopping there.
  local wind=contact*.36
  local through=contact+(1-contact)*.31
  local start=if seal then v(3.85,2.4,-.7) elseif swing==1 then v(5.65,3.8,-.32) else v(1.15,3.5,-3.45)
  local finish=if seal then v(.64,1.2,-4.8) elseif swing==1 then v(-.54,1.09,-3.63) else v(4.78,2.4,-2.78)
  local windAxis=if seal then v(.08,.29,-1) elseif swing==1 then v(.95,.52,-.24) else v(-.89,.25,-.45)
  local endAxis=if seal then v(-.09,-.1,-1) elseif swing==1 then v(-.92,-.15,-.35) else v(.91,.36,-.3)
  local p=if phase<contact then (phase-contact)/(contact-wind) else (phase-contact)/(through-contact)
  local u=math.min(1,math.abs(p))
  local weight=smooth(math.min(phase/wind,(1-phase)/(1-through)))
  local arc=u*(2-u)
  hand=ready:Lerp(v(.75,1.06,-4.74):Lerp(if p<0 then start else finish,arc),weight)
  axis=up:Lerp(v(-.09,-.126,-1):Lerp(if p<0 then windAxis else endAxis,arc),weight)
  twist=(.26+swing*math.sign(p)*.53*arc)*weight
  lean=-.17*(1-arc)*weight
  retract=weight
  sweeping=p>-.83 and p<.94
 end
 local waist=joint("Waist")
 local turn=cf(waist)*rot(lean,twist-.22*guard,0)*cf(-waist)
 frames.Waist=turn*frames.Waist
 local neck=frames.Waist*joint("Neck")
 frames.Neck=cf(neck)*rot(-lean*.6,-twist*.8,0)*cf(-neck)*turn*frames.Neck
 local shield=v(-3.84-.66*retract,1.54+.09*breath,-2.47+1.85*retract)
 shield=shield:Lerp(v(0,.7,-3.04),guard)
 hand=hand:Lerp(v(2.56,3.44,-3.48),throw)
 axis=axis:Lerp(v(.86,.45,-.14),throw)
 local spawnOffset=v(0,-1.8,1.55)*(1-appear)^2
 swordArm(frames,hand+spawnOffset,CFrame.fromRotationBetweenVectors(Vector3.yAxis,axis))
 shieldArm(frames,shield+spawnOffset,rot(-.09*(1-guard),(.39+.43*retract)*(1-guard),.06*breath))
 return sweeping
end
return Spirit
