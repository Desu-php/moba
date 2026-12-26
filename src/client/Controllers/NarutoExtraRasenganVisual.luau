--!strict
-- Cosmetic wind blades and chakra extension; all damage remains server-owned.
local Units=require(game.ReplicatedStorage.Shared.Abilities.WorldUnits)
local Rules=require(game.ReplicatedStorage.Shared.Abilities.RasenshurikenThrowRules)
local Wind=require(script.Parent.Fx.Wind)
type Effect={group:Model,core:Part,blades:{Part},arcs:{{BasePart}},rings:{Part},source:Model?,target:Model?,kind:string,at:number,expires:number,position:Vector3,direction:Vector3,radius:number,returns:boolean}
local active:{[string]:Effect}={};local folder:Folder?=nil
local V={}
local function remove(id:string) local e=active[id];if e then e.group:Destroy();active[id]=nil end end
local function part(parent:Instance,name:string):Part
 local p=Instance.new("Part");p.Name=name;p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false;p.Material=Enum.Material.Neon;p.Color=Color3.fromRGB(70,187,246);p.Parent=parent;return p
end
local function make(id:string,kind:string,m:any,radius:number):Effect
 remove(id)
 if not folder or not folder.Parent then local created=Instance.new("Folder");created.Name="NarutoExtraRasenganEffects";created.Parent=workspace;folder=created end
 local group=Instance.new("Model");group.Name=kind;group.Parent=folder
 local core=part(group,"ChakraCore");core.Shape=Enum.PartType.Ball;core.Color=Color3.fromRGB(15,103,158);core.Transparency=.2
 local blades:{Part}={};for _=1,4 do local p=part(group,"WindBlade");p.Transparency=.35;table.insert(blades,p) end
 -- The four thrown blades are curved crescents; the plain parts serve Planetary satellites.
 local arcs:{{BasePart}}={};for _=1,4 do
  local arc:{BasePart}={};for _=1,4 do local p=part(group,"WindCrescent");p.Color=Color3.fromRGB(190,238,255);table.insert(arc,p) end
  table.insert(arcs,arc)
 end
 local rings:{Part}={};for _=1,16 do local p=part(group,"ChakraCurrent");p.Transparency=.5;table.insert(rings,p) end
 local e:Effect={group=group,core=core,blades=blades,arcs=arcs,rings=rings,source=m.source,target=m.target,kind=kind,at=m.at or m.releaseAt,expires=(m.at or m.releaseAt)+16,
  position=m.position or Vector3.zero,direction=m.direction or Vector3.new(0,0,-1),radius=radius,returns=m.returns==true}
 active[id]=e;return e
end
function V.Handle(m:any)
 if m.kind=="ExtraRasenganStart" then
  local e=make("extra:"..m.id,if m.ability=="MiniRasenshuriken" then "MiniPrepare" else "PlanetaryAim",m,if m.ability=="MiniRasenshuriken" then .4 else 1.3)
  e.expires=m.at+6
 elseif m.kind=="ExtraRasenganRelease" then
  local e=active["extra:"..m.id];if e then e.kind="MiniFlight";e.position=m.position;e.direction=m.direction;e.at=m.at end
 elseif m.kind=="ExtraRasenganBurst" then
  local e=active["extra:"..m.id];if e then e.kind="MiniBurst";e.position=m.position;e.at=m.at;e.expires=m.at+2.2 end
 elseif m.kind=="ExtraRasenganEnd" then remove("extra:"..m.id)
 elseif m.kind=="ExtraRasenganImpact" then
  local e=active["extra:"..m.id];if e then e.kind="Impact";e.position=m.position;e.at=m.at;e.expires=m.at+.3 end
 elseif m.kind=="ExtraRasenganEnlarge" then
  local e=make("charge:"..m.source.Name,"LargeCharge",m,if m.base==600 then 2.8 else 1.6);e.expires=m.expiresAt
 elseif m.kind=="RasenshurikenFlight" and m.upgradeBase then
  local e=make("flight:"..m.id,"LargeFlight",m,if m.upgradeBase==600 then 2.8 else 1.6);e.expires=m.releaseAt+(if m.returns then 2.2 else 1.2)
 elseif m.kind=="RasenshurikenFlightEnd" or m.kind=="RasenshurikenDetonate" then remove("flight:"..m.id) end
end
function V.Update(now:number)
 for id,e in active do
  if now>=e.expires or not e.source or not e.source.Parent then remove(id);continue end
  local t=math.max(0,now-e.at);local pos=e.position;local r=e.radius;local opacity=.35
  if e.kind=="LargeCharge" or e.kind=="MiniPrepare" then
   if e.kind=="LargeCharge" and e.source:GetAttribute("RasenshurikenEnlarged")~=true then remove(id);continue end
   local hand=e.source:FindFirstChild("RightHand");if not hand or not hand:IsA("BasePart") then remove(id);continue end
   pos=hand.CFrame:PointToWorldSpace(Vector3.new(0,-1,-.25));if e.kind=="MiniPrepare" then r*=math.clamp(t/.5,.1,1) end
  elseif e.kind=="MiniFlight" then pos+=e.direction*Units.toStuds(math.min(2010,t*750))
  elseif e.kind=="MiniBurst" then r=Units.toStuds(300)*math.min(1,t/.12);opacity=.84;e.core.Transparency=.94
  elseif e.kind=="LargeFlight" then
   local tick=if t<1 then math.min(33,t/.03) else 33+math.min(33,(t-1)/.03)
   pos+=e.direction*Units.toStuds(Rules.offset(tick,e.returns))+Vector3.new(0,1.5,0)
  elseif e.kind=="PlanetaryAim" then
   local root=if e.target then e.target:FindFirstChild("HumanoidRootPart") else nil
   if not root or not root:IsA("BasePart") then remove(id);continue end;pos=root.Position
  elseif e.kind=="Impact" then r=1.3+t*15;opacity=.35+t*2 end
  e.core.Size=Vector3.one*r*1.5;e.core.Position=pos
  for i,p in e.blades do
   local angle=t*17+i*math.pi/2;local direction=Vector3.new(math.cos(angle),0,math.sin(angle))
   local planetary=e.kind=="PlanetaryAim"
   for _,segment in e.arcs[i] do segment.Transparency=if planetary then 1 else math.clamp(opacity,0,1) end
   if not planetary then Wind.crescent(e.arcs[i],CFrame.new(pos)*CFrame.Angles(.12,0,0),r*(1.7+.5*(i%2)),angle,1.35,math.max(.08,r*.3)) end
   p.Transparency=1
   if planetary then p.Shape=Enum.PartType.Ball;p.Size=Vector3.one*.7;p.Position=pos+Vector3.new(math.cos(angle),math.sin(angle)*.4,math.sin(angle))*2;p.Transparency=if i==4 then 1 else .15 end
  end
  for i,p in e.rings do
   local a=t*4+i*math.pi/8;local b=a+math.pi/8
   local pa=pos+Vector3.new(math.cos(a),math.sin(a)*.35,math.sin(a))*r;local pb=pos+Vector3.new(math.cos(b),math.sin(b)*.35,math.sin(b))*r
   Wind.rod(p,pa,pb,.09);p.Transparency=math.clamp(opacity,0,1)
  end
 end
end
function V.Reset() for id in active do remove(id) end;if folder then folder:Destroy();folder=nil end end
return V
