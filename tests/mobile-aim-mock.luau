--!nocheck
-- Inject AbilityTargeting.luau at the marker from tests/run-mobile-selector.ps1.
-- Real camera settings, cast geometry, visibility, scoring and aim controller.
local config = require("../src/shared/Config/CameraConfig")
local shared = {
	Combat = {
		BasicAttackRules = require("../src/shared/Combat/BasicAttackRules"),
		CombatCameraRules = require("../src/shared/Combat/CombatCameraRules"),
		EnemyVisibility = require("../src/shared/Combat/EnemyVisibility"),
	},
	Abilities = setmetatable({
		WorldUnits = require("../src/shared/Abilities/WorldUnits"),
		AimShapes = require("../src/shared/Abilities/AimShapes"),
		ItachiDefinitions = require("../src/shared/Abilities/ItachiDefinitions"),
		MadaraDefinitions = require("../src/shared/Abilities/MadaraDefinitions"),
		ObitoDefinitions = require("../src/shared/Abilities/ObitoDefinitions"),
		SasukeDefinitions = require("../src/shared/Abilities/SasukeDefinitions"),
		SasukePresentation = require("../src/shared/Abilities/SasukePresentation"),
		NagatoDefinitions = require("../src/shared/Abilities/NagatoDefinitions"),
		NarutoDefinitions = require("../src/shared/Abilities/NarutoDefinitions"),
		NarutoExtraCatalog = require("../src/shared/Abilities/NarutoExtraCatalog"),
		KakashiDefinitions = require("../src/shared/Abilities/KakashiDefinitions"),
	}, {__index = function() return {Spells={}} end}),
}
local function noop() end
local function object(class)
	local obj = {class=class}
	function obj:IsA(key) return self.class==key end
	function obj:GetAttribute(key) return self[key] end
	obj.WaitForChild, obj.FindFirstChild, obj.FindFirstChildOfClass = obj.GetAttribute, obj.GetAttribute, obj.GetAttribute
	return obj
end
local V = {}
function V.new(x,y,z)
	z = z or 0
	return setmetatable({X=x,Y=y,Z=z,Magnitude=math.sqrt(x*x+y*y+z*z)},V)
end
function V.__index(v,k)
	if k=="Unit" then return v*(1/v.Magnitude) end
	if k=="Dot" then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
end
function V.__add(a,b) return V.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
function V.__sub(a,b) return V.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
function V.__unm(a) return V.new(-a.X,-a.Y,-a.Z) end
function V.__mul(a,b)
	if type(b)=="number" then return V.new(a.X*b,a.Y*b,a.Z*b) end
	return V.new(a.X*b.X,a.Y*b.Y,a.Z*b.Z)
end
local Vector2, Vector3 = V, V
Vector3.yAxis = V.new(0,1,0)
local Enum = {PreferredInput={Touch="Touch"}}
local RaycastParams = {new=function() return {} end}
local Camera = {IgnoreOccluders=noop}
local camera = {ViewportSize=V.new(844,390)}
local workspace = object("Workspace")
workspace.CurrentCamera = camera
workspace.DescendantAdded,workspace.DescendantRemoving = {Connect=noop},{Connect=noop}
local units = {}
function workspace:GetDescendants() return units end
local function unit(team,kind,x,y,z)
	local model,hp,part = object("Model"),object("Humanoid"),object("BasePart")
	model.TeamId, model.EntityKind, model.Humanoid, model.HumanoidRootPart = team,kind,hp,part
	hp.Parent, hp.Health, part.Parent, part.Position = model,100,model,V.new(x,y,z)
	table.insert(units,hp)
	return model
end
local player = object("Player")
player.Character, player.TeamId = unit("Blue","Hero",0,0,0),"Blue"
player.Character.HumanoidRootPart.CFrame = {LookVector=V.new(0,0,-1)}
local creep = unit("Red","Minion",2,0,0)
local near = unit("Red","Hero",-4,1,1)
local far = unit("Red","Hero",-2,0,-6)
local ally = unit("Blue","Hero",0,0,7)
local alliedCreep = unit("Blue","Minion",0,0,-1)
local rs = object("ReplicatedStorage")
rs.Shared = shared
local services = {ReplicatedStorage=rs,UserInputService={PreferredInput="Touch"},
	Players={LocalPlayer=player,GetPlayers=function() return {player} end}}
local game = {GetService=function(_,key) return services[key] end}
local script = {Parent={CameraController=Camera,AbilityAimView={},KamuiAim={}}}
local function require(mod) return mod end
local function typeof(obj) return if obj.class then "Instance" else type(obj) end
local function loadController()
-- TARGETING_UNDER_TEST
end
local aim = loadController()

local wall = nil
function workspace:Raycast(origin,delta,params)
	if params.RespectCanCollide then
		if wall and (origin+delta-wall.HumanoidRootPart.Position).Magnitude < .001 then return {} end
		if delta.Y==-36 and delta.X==0 and delta.Z==0 then return {Position=V.new(origin.X,0,origin.Z)} end
		return nil
	end
	-- Simulate a body under a unit-picking ray. All other camera rays hit a creep.
	for _,hp in units do
		local part = hp.Parent.HumanoidRootPart
		if (part.Position-origin).Unit:Dot(delta.Unit) > .9999999 then return {Instance=part,Position=part.Position} end
	end
	return {Instance=creep.HumanoidRootPart,Position=creep.HumanoidRootPart.Position}
end
local function setView(red)
	local yaw = math.rad(config.Yaw) + (if red then math.pi else 0)
	local pitch = math.rad(config.Touch.Depression)
	local right = V.new(math.cos(yaw),0,-math.sin(yaw))
	local back = V.new(math.sin(yaw),0,math.cos(yaw))
	local up = V.new(0,1,0)*math.cos(pitch) - back*math.sin(pitch)
	local look = back*(-math.cos(pitch)) - V.new(0,1,0)*math.sin(pitch)
	local eye = look*(-config.Touch.Distance)
	local focal = 195 / math.tan(math.rad(config.FieldOfView)*.5)
	camera.CFrame = {Position=eye}
	function camera:WorldToScreenPoint(p)
		local d = p-eye
		local z = d:Dot(look)
		local x,y = 422 + d:Dot(right)*focal/z, 195 - d:Dot(up)*focal/z
		return V.new(x,y,z), z>0 and x>=0 and x<=844 and y>=0 and y<=390
	end
	function Camera.GetAimRay(p)
		return {Origin=eye,Direction=(look*focal + right*(p.X-422) - up*(p.Y-195)).Unit}
	end
	function Camera.MoveDirection(x,y) return (right*x + back*y).Unit end
end
local function shot(id,delta)
	local p = assert(aim.TouchPoint(id,delta))
	local target,reason,preview = aim.Evaluate(id,p)
	assert(target and not reason and target==preview and target.Magnitude<=select(2,aim.Geometry(id)),id)
	return target
end
for _,red in {false,true} do
	setView(red)
	for _,id in {"ItachiFire","ItachiPhoenix","SasukeFireball","DragonFlames","GreatFireFront","ObitoFire"} do
		assert(shot(id).Unit:Dot(V.new(-4,0,1).Unit)>.99999,"nearest visible hero before closer creep")
		for i=0,15 do
			local angle = i*math.pi/8
			local drag = V.new(math.cos(angle),math.sin(angle))*35
			local projected = camera:WorldToScreenPoint(shot(id,drag))
			assert(V.new(projected.X-422,projected.Y-195).Unit:Dot(drag.Unit)>.99999,"swipe angle")
		end
	end
	wall = near
	assert(shot("ItachiFire").Unit:Dot(V.new(-2,0,-6).Unit)>.99999,"wall blocks closest hero")
	wall = nil
	far.Humanoid.Health = 0
	for _,attr in {"ItachiHidden","NagatoHidden","ZabuzaHidden","BrushHidden","ObitoPhase","CombatDisabled"} do
		near[attr] = true
		assert(shot("ItachiFire").Unit.X>.99999,"ignore "..attr.." and dead targets")
		near[attr] = nil
	end
	near.ObitoRealm, creep.Humanoid.Health = 1,0
	assert(shot("ItachiFire").Unit.Z<-.99999,"no valid enemy uses facing")
	near.ObitoRealm, creep.Humanoid.Health = nil,100
	far.Humanoid.Health = 100
	local function picks(id,model,delta)
		local p = camera:WorldToScreenPoint(model.HumanoidRootPart.Position)
		return (aim.TouchPoint(id,delta)-V.new(p.X,p.Y)).Magnitude<.001
	end
	assert(picks("KakashiRescue",ally),"ally remains selectable")
	assert(picks("ObitoBarrier",alliedCreep),"unit spells keep nearest eligible ally")
	for _,id in {"ChakraCloak","KakashiWaterWall","Extinguish","ItachiExtinguish"} do
		assert(picks(id,ally),id.." starts over an ally, ignoring closer enemies and allied creeps")
		local cast = aim.Evaluate(id,aim.TouchPoint(id))
		assert((cast-ally.HumanoidRootPart.Position).Magnitude<.001,id.." still casts on the ground")
	end
	ally.SusanooForm = 2
	assert(aim.TouchPoint("ChakraCloak")==nil,"cloak skips Susanoo and never targets an enemy")
	assert(aim.TouchPoint("ChakraCloak",V.new(35,0)),"manual support placement without an auto target")
	ally.SusanooForm = nil
	assert(picks("BanshoTenin",near),"unit auto aim")
	local direction = camera:WorldToScreenPoint(creep.HumanoidRootPart.Position)
	assert(picks("BanshoTenin",creep,V.new(direction.X-422,direction.Y-195)),"manual unit choice")
	assert(aim.MeleeEnemy(V.new(0,0,0),10,far,function() return true end)==far,"melee focus")
	services.UserInputService.PreferredInput = "KeyboardAndMouse"
	local hit = aim.Evaluate("ItachiFire",V.new(10,40))
	assert((hit-creep.HumanoidRootPart.Position).Magnitude<.001,"desktop uses world hit")
	services.UserInputService.PreferredInput = "Touch"
end
print("PASS Mobile aim: 6 techniques, 16 swipe angles, both sides, visibility, allies, units and melee")
