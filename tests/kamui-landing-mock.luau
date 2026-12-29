--!nocheck
-- tests/run-kamui-landing.ps1 embeds both production modules. Only the
-- Roblox engine, map queries and character records are doubled here.
local Visibility = require("../src/shared/Combat/EnemyVisibility")
local Neji = require("../src/shared/Abilities/NejiDefinitions")
local Valley = require("../src/shared/Game/ValleyPlan")
local Reach = require("../src/shared/Combat/AbilityReach")
local function require(path)
	if path == "./AbilityReach" then return Reach end
	if path == "../Game/ValleyPlan" then return Valley end
	if path == "../Abilities/NejiDefinitions" then return Neji end
	assert(path == "./EnemyVisibility")
	return Visibility
end
local V = {}
local function v(x,y,z) return setmetatable({X=x,Y=y,Z=z},V) end
function V.__add(a,b) return v(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
function V.__sub(a,b) return v(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
function V.__mul(a,b) return v(a.X*b,a.Y*b,a.Z*b) end
function V.__div(a,b) return a*(1/b) end
function V.__unm(a) return a*(-1) end
function V.__index(a,k)
	assert(k=="Magnitude")
	return math.sqrt(a.X*a.X+a.Y*a.Y+a.Z*a.Z)
end
local function typeof(value) return if getmetatable(value)==V then "Vector3" else type(value) end
local Vector3 = {zero=v(0,0,0),yAxis=v(0,1,0),new=v}
local CFrame = {new=function(p) return p end}
local RaycastParams, OverlapParams = {new=function() return {} end}, {new=function() return {} end}
local Enum = {RaycastFilterType={Include="Include"}}
local function child(self,name) return self[name] end
local arena = {Position=v(0,32,0), Size=v(820,2,620), CanCollide=true, IsA=function(_,name) return name=="BasePart" end}
local ground = {Arena=arena,FindFirstChild=child}
local map = {Ground=ground,FindFirstChild=child,GetAttribute=child,BattlefieldMode="Classic"}
local workspace = {Map=map,FindFirstChild=child}
local roster = {}
local game = {GetService=function() return {GetPlayers=function() return roster end} end}
local clock, now, sightRays = os.clock, 0, 0
local os = {clock=function() return now end}
local height, blocked, obstruction, rays = 33, false, false, 0
function workspace:Raycast(p,d,params)
	if not params.FilterType then
		assert(params.RespectCanCollide and params.ExcludeInstances)
		sightRays += 1
		return if obstruction then {Instance={IsDescendantOf=function() return false end}} else nil
	end
	assert(params.RespectCanCollide and params.CollisionGroup=="SurvivalHeroes")
	assert(params.FilterDescendantsInstances[1]==map and d.Y<0)
	rays+=1
	return if height then {Position=v(p.X,height,p.Z), Normal=Vector3.yAxis} else nil
end
function workspace:GetPartBoundsInBox(p,size,params)
	assert(params.MaxParts==1 and params.RespectCanCollide and params.CollisionGroup=="SurvivalHeroes")
	if type(blocked)=="table" then
		return if table.find(params.FilterDescendantsInstances,blocked) then {} else {blocked}
	end
	return if blocked==true or (blocked=="origin" and p.X==0 and p.Z==0) then {1} else {}
end
local function character(team,x,kind,z)
	local model = {TeamId=team, RoundId=1, Health=100, EntityKind=kind or "Hero", Position=v(x,36,z or 0), GetAttribute=child}
	function model:IsDescendantOf(where) return not self.removed and where==workspace end
	function model:IsA(class) return class=="Model" end
	function model:FindFirstChild(name)
		if name=="HumanoidRootPart" then return {Position=self.Position,IsA=function(_,k) return k=="BasePart" end} end
	end
	function model:FindFirstChildOfClass() return self end
	function model:GetPivot() return self end
	return model
end
local function loadLanding()
-- LANDING_MODULE
end
local function loadSight()
-- SIGHT_MODULE
end
local Landing, Sight = loadLanding(), loadSight()
local owner, target, ally = character("Blue",0), character("Red",40), character("Blue",0)
owner.ObitoRealm=1
roster={{Character=owner},{Character=ally}}
local function resolve(x,z) return Landing.resolve(owner,v(x,999,z),nil) end
assert(resolve(120,230).Y==36.5)
assert(not resolve(411,0) and not resolve(0,311) and not resolve(0/0,0) and not resolve(0,math.huge))
assert(Landing.clamp(v(550,36,-400)).X==408 and Landing.clamp(v(550,36,-400)).Z==-308)
height=34.06
assert(math.abs(resolve(-385,22).Y-37.56)<.001)
for _, h in {false,32,43,50} do
	height=h
	rays=0
	assert(not resolve(0,0) and rays==33)
end
height=33
blocked=true
assert(not resolve(0,0))
blocked="origin"
local free=resolve(0,0)
assert(math.abs(v(free.X,0,free.Z).Magnitude-4)<.001)
blocked=target
local ignored={target}
assert(Landing.resolve(owner,target.Position,nil,ignored) and #ignored==1)
assert(not Landing.resolve(owner,target.Position,nil))
blocked=false
assert(not Landing.resolve(owner,target.Position,target))
owner.ObitoKamuiFacing=v(1,0,0)
assert(Landing.resolve(owner,target.Position,target).X==36)
target.CombatBodyRadius=6.5
assert(Landing.resolve(owner,target.Position,target).X==29.5)
target.CombatBodyRadius=nil
assert(Landing.findFree(owner,target.Position,target).X==40)
map.BattlefieldMode="SingleLane"
arena.Size=v(Valley.Width,2,Valley.Depth)
assert(resolve(0,55) and resolve(0,-55) and resolve(0,90) and not resolve(0,93))
local court,pass=Valley.Width/2-40,Valley.Towers.Red[1]
assert(resolve(court,75) and not resolve(court,83))
assert(not resolve(Valley.Width/2+1,0))
assert(resolve(pass,35) and not resolve(pass,39))
assert(Landing.clamp(v(0,36,-100)).Z==-90 and Landing.clamp(v(court,36,88)).Z==80)
for _,side in {-1,1} do
	for x=-Valley.Width/2,Valley.Width/2,2 do
		local z=Valley.halfWidth(x)*side
		assert(not resolve(x,z+side*.1),"off-map request redirected onto map")
		local p=Landing.clamp(v(x,36,side*900))
		assert(Valley.contains(p.X,p.Z,2))
		local safe=assert(resolve(x,z-side*.1))
		assert(Valley.contains(safe.X,safe.Z,2),"fallback crossed valley edge")
	end
end
for _,rock in Valley.Covers do
	local p=assert(resolve(rock[1],rock[2]))
	assert(not Valley.inCover(p.X,p.Z,1.7) and Valley.contains(p.X,p.Z,2))
end
-- A streamed or slightly offset Arena must use local, not world, X/Z.
arena.Position=v(30,32,-12)
assert(resolve(30,76) and not resolve(30,81))
assert(Landing.clamp(v(30,36,500)).Z==78)
arena.Position=v(0,32,0)
map.BattlefieldMode="Classic"
arena.Size=v(820,2,620)
assert(resolve(0,200) and Landing.clamp(v(0,36,500)).Z==308)
assert(Sight.canSpot(owner,target))
for _,key in {"KakashiConcealed","KakashiDimension","KakashiBuried","NagatoHidden","ItachiHidden",
	"ItachiSealed","BrushHidden","ZabuzaHidden","ObitoRealm","ObitoPhase"} do
	target[key]=if key=="ZabuzaHidden" then 471 else true
	assert(not Sight.canSpot(owner,target),key)
	target[key]=nil
end
obstruction=true
assert(Sight.canSpot(owner,target) and sightRays==1,"one LOS sample per target")
assert(not Sight.canSpot(owner,target,true),"a fresh cast sees the new wall immediately")
obstruction=false
ally.Position=v(130,36,0)
now+=.11
assert(not Sight.canSpot(owner,target))
ally.Position=v(0,36,0)
assert(Sight.canSpot(owner,target,true))
target.RoundId=2
assert(not Sight.canSpot(owner,target))
print("PASS Kamui projection, clearance, strike offset, valley edges, allied vision and concealment")

target.RoundId=1
local function folder(list) return {GetChildren=function() return list end,FindFirstChild=child} end
local wave, summons, towers, bases = {}, {}, {}, {}
workspace.NPCs=folder({})
workspace.NPCs.SurvivalMinions=folder(wave)
workspace.HeroSummons=folder(summons)
map.Towers,map.Bases=folder(towers),folder(bases)
local blue = character("Blue",-180,"Minion")
wave[1],wave[2]=blue,character("Red",0,"Minion")
summons[1]=character("Blue",300,"Summon")
towers[1]=character("Blue",100,"Tower")
bases[1]=character("Blue",-350,"Base")
ally.Health=0
now+=.11
local list=Sight.sources(owner)
assert(#list==4 and list==Sight.sources(owner),"neither the room nor dead allies grant sight")
for _, point in {-435,-265,-95,15,185,215,385} do assert(Sight.visibleAt(owner,v(point,36,0)),point) end
for _, point in {-436,-94,0,14,186,214,386} do assert(not Sight.visibleAt(owner,v(point,36,0)),point) end
assert(not Sight.visibleAt(owner,v(-100,36,-70)),"corners of the bucket are outside the circle")
assert(Sight.canSpot(owner,target))
towers[1].IsDestroyed=true
assert(not Sight.canSpot(owner,target,true))
target.RiverSight=true
assert(Sight.canSpot(owner,target))
target.ItachiHidden=true
assert(not Sight.canSpot(owner,target),"river vision cannot reveal true concealment")
target.ItachiHidden,target.RiverSight=nil,nil
owner.ObitoRealm=nil
assert(Sight.canSpot(owner,target),"leaving the room grants the hero's own sight")
target.ObitoPhase=true
assert(Sight.canSpot(owner,target),"a phased projection remains visible on the battlefield")
target.ObitoPhase=nil
target.Position=v(100,36,0)
target.BrushHidden=true
assert(not Sight.canSpot(owner,target))
owner.NejiEye,owner.NejiEyeRank=true,1
assert(Sight.canSpot(owner,target),"personal vision still works beyond normal sight")
target.ZabuzaHidden=471
assert(not Sight.canSpot(owner,target))
owner.NejiEye,target.ZabuzaHidden,target.BrushHidden=nil,nil,nil
target.Position=v(500,36,0)
for _, kind in {"Minion","Summon","Hero"} do
	target.EntityKind=kind
	assert(not Sight.canSpot(owner,target))
	target.Position=v(-140,36,0)
	assert(Sight.canSpot(owner,target),"teleport invalidates cached LOS")
	target.Position=v(500,36,0)
end
local tail={Name="CreatureBody",Position=v(76,36,0),IsA=function(_,name) return name=="BasePart" end}
target.EntityKind,target.NativeAoda,target.Position="Summon",true,v(95,36,0)
function target:GetChildren() return {tail} end
assert(Sight.canSpot(owner,target,true),"the tail can enter vision before the navigation root")
obstruction=true
assert(not Sight.canSpot(owner,target,true),"the same wall blocks every segment")
obstruction=false
owner.RoundId=2
assert(#Sight.sources(owner)==1,"previous round emitters discarded")
owner.RoundId=1
blue.removed=true
summons[1].KakashiDimension=true
bases[1].Health=0
assert(#Sight.sources(owner)==1,"despawned, dead and off-map units grant no sight")

-- 5v5 roster, 108 lane units, 30 clones, 60 neutral targets. Re-read
-- every target five times for duplicate callers in one sight update.
local targets={}
table.clear(wave)
table.clear(summons)
table.clear(roster)
for i=1,10 do
	local hero=character(if i<=5 then "Blue" else "Red",i*60-300)
	roster[i]={Character=hero}
	if i>5 then table.insert(targets,hero) end
end
owner=roster[1].Character
for i=1,108 do
	wave[i]=character(if i<=54 then "Blue" else "Red",i%18*38-330,"Minion",i%3*110-110)
	if i>54 then table.insert(targets,wave[i]) end
end
for i=1,30 do summons[i]=character("Blue",i-15,"Summon") end
for i=1,60 do table.insert(targets,character("Neutral",i%10*70-315,"Minion",i%6*90-225)) end
local start=clock()
sightRays=0
local seen=0
for step=1,100 do
	now+=.11
	assert(#Sight.sources(owner)==89)
	for _, model in targets do
		local visible=Sight.visibleAt(owner,model.Position)
		if visible then seen+=1 end
		for _=1,5 do assert(Sight.canSpot(owner,model)==visible) end
	end
end
assert(sightRays==seen and seen>0 and seen<100*#targets)
-- No new query or clock advance after leaving the match. Both teams'
-- cached snapshots must release their source lists during teardown.
local released=setmetatable({},{__mode="v"})
released.blue=Sight.sources(owner)
released.red=Sight.sources(roster[6].Character)
collectgarbage("collect")
assert(released.blue and released.red)
Sight.reset()
collectgarbage("collect")
assert(not released.blue and not released.red)
assert(#Sight.sources(owner)==89 and #Sight.sources(roster[6].Character)==59)
print(string.format("PASS sight: %d lookups, %d LOS rays, %.3f ms/update (mock)",#targets*500,sightRays,(clock()-start)*10))
