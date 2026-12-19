--!nocheck
-- tests/run-kamui-landing.ps1 embeds both production modules. Only the
-- Roblox engine, map queries and character records are doubled here.
local Visibility = require("../src/shared/Combat/EnemyVisibility")
local function require(path)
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
local map = {Ground=ground,FindFirstChild=child}
local workspace = {Map=map,FindFirstChild=child}
local roster = {}
local game = {GetService=function() return {GetPlayers=function() return roster end} end}
local height, blocked, obstruction, rays = 33, false, false, 0
function workspace:Raycast(p,d,params)
	if not params.FilterType then return if obstruction then {} else nil end
	assert(params.RespectCanCollide and params.CollisionGroup=="SurvivalHeroes")
	if params.FilterDescendantsInstances[1]==ground then
		assert(d.Y==0 and p.Z==0)
		local limit = if math.abs(p.X)>305 then 75 else 41
		return if math.abs(d.Z)>=limit then {Position=v(p.X,p.Y,math.sign(d.Z)*limit)} else nil
	end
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
local function character(team,x)
	local model = {TeamId=team, RoundId=1, Health=100, Position=v(x,36,0), GetAttribute=child}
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
assert(Landing.findFree(owner,target.Position,target).X==40)
ground.CanyonWall=true
arena.Size=v(820,2,174)
assert(resolve(0,38) and not resolve(0,60) and not resolve(0,-60) and not resolve(0,90))
assert(resolve(370,60) and not resolve(370,81))
assert(Landing.clamp(v(0,36,-80)).Z==-39 and Landing.clamp(v(370,36,80)).Z==73)
assert(Sight.canSpot(owner,target))
for _,key in {"KakashiConcealed","KakashiDimension","KakashiBuried","NagatoHidden","ItachiHidden",
	"ItachiSealed","BrushHidden","ZabuzaHidden","ObitoRealm","ObitoPhase"} do
	target[key]=if key=="ZabuzaHidden" then 471 else true
	assert(not Sight.canSpot(owner,target),key)
	target[key]=nil
end
obstruction=true
assert(not Sight.canSpot(owner,target))
obstruction=false
ally.Position=v(130,36,0)
assert(not Sight.canSpot(owner,target))
ally.Position=v(0,36,0)
assert(Sight.canSpot(owner,target))
target.RoundId=2
assert(not Sight.canSpot(owner,target))
print("PASS Kamui projection, clearance, strike offset, canyon walls, allied vision and concealment")
