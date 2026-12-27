--!nocheck
-- Inject AbilityTargeting.luau at the marker from tests/run-mobile-selector.ps1.
-- Real camera settings, cast geometry, visibility, scoring and aim controller.
local config = require("../src/shared/Config/CameraConfig")
local shared = {
	Combat = {
		MeleeSelection = require("../src/shared/Combat/MeleeSelection"),
		CombatCameraRules = require("../src/shared/Combat/CombatCameraRules"),
		EnemyVisibility = require("../src/shared/Combat/EnemyVisibility"),
	},
	Game = {CloneIdentity=require("../src/shared/Game/CloneIdentity"),FountainZone={Protects=function(model) return model.AtFountain == true end}},
	Config = {KuramaAvatarConfig=require("../src/shared/Config/KuramaAvatarConfig")},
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
	if k=="Max" then return function(a,b) return V.new(math.max(a.X,b.X),math.max(a.Y,b.Y),math.max(a.Z,b.Z)) end end
	if k=="Min" then return function(a,b) return V.new(math.min(a.X,b.X),math.min(a.Y,b.Y),math.min(a.Z,b.Z)) end end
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
local OverlapParams = {new=function() return {} end}
local Camera = {IgnoreOccluders=noop}
local camera = {ViewportSize=V.new(844,390)}
local workspace = object("Workspace")
workspace.CurrentCamera = camera
local function event()
	return {Connect=function(self,fn) self.fire=fn end}
end
workspace.DescendantAdded,workspace.DescendantRemoving = event(),event()
function workspace:GetServerTimeNow() return 1000 end
local units = {}
function workspace:GetDescendants() return units end
local radiusQueries = 0
function workspace:GetPartBoundsInRadius(origin,range,params)
	radiusQueries += 1
	local roots = {}
	for _, root in assert(params.IncludeInstances) do
		if (root.Position-origin).Magnitude <= range then table.insert(roots,root) end
	end
	return roots
end
local function unit(team,kind,x,y,z)
	local model,hp,part = object("Model"),object("Humanoid"),object("BasePart")
	model.TeamId, model.EntityKind, model.Humanoid, model.HumanoidRootPart = team,kind,hp,part
	hp.Parent, hp.Health, part.Parent, part.Position = model,100,model,V.new(x,y,z)
	hp.MaxHealth, model.Parent = 100, workspace
	model.RoundId, model.LifeId = 1,1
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
local tower = unit("Red","Tower",8,0,1)
local boss = unit("Neutral","Minion",1,0,8)
boss.PackSlot, boss.MinionType = 1, "Jungle"
boss.Humanoid.Health = 0
local rs = object("ReplicatedStorage")
rs.Shared = shared
local services = {ReplicatedStorage=rs,UserInputService={PreferredInput="Touch"},
	Players={LocalPlayer=player,GetPlayers=function() return {player} end}}
local game = {GetService=function(_,key) return services[key] end}
local visible = shared.Combat.EnemyVisibility
local script = {Parent={CameraController=Camera,AbilityAimView={},KamuiAim={},KamuiVisibility={
	hidden=function(m) return m.InFog or visible.hidden(player.Character,m) end,
	presentation=function(m) return if m.InFog then 1 else visible.presentation(player.Character,player.TeamId,m) end,
}}}
local function require(mod) return mod end
local function typeof(obj) return if type(obj)=="table" and obj.class then "Instance" else type(obj) end
local task = {defer=function(fn,...) fn(...) end}
services.Players.GetPlayerByUserId=function(_,id) return if id==42 then {Character=far} else nil end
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
	for _,attr in {"InFog","ItachiHidden","NagatoHidden","ZabuzaHidden","BrushHidden","ObitoPhase","CombatDisabled"} do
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
	local origin = V.new(0,0,0)
	local function allow() return true end
	local function pick(mode, focus, point)
		return aim.PickMelee(origin,10,mode,focus,point,allow)
	end
	for _,flag in {"NativeNarutoClone","HeroClone","NativeMeditationClone"} do
		local copy = unit("Red","Summon",1,0,-1)
		copy.SummonOwner, copy[flag], copy.AutonomousSummon = 42,true,true
		aim.SetMeleeLock(near)
		workspace.DescendantAdded.fire(copy.Humanoid)
		assert(aim.MeleeLock()==near,"unrelated enemy retains lock")
		aim.SetMeleeLock(far)
		copy.InFog=true
		workspace.DescendantAdded.fire(copy.Humanoid)
		assert(aim.MeleeLock()==far,"unseen cast must not break lock")
		copy.InFog=nil
		workspace.DescendantAdded.fire(copy.Humanoid)
		assert(not aim.MeleeLock(),"visible copy breaks its owner's lock")
		player.MeleeHeroLockOnly=true
		aim.SetMeleeLock(copy)
		assert(aim.MeleeLock()==copy and table.find(aim.MeleeHeroes(origin,10),copy))
		assert(pick("Main",copy)==copy,"clone is eligible for hero priority")
		assert(picks("ItachiTsuki",copy),"Tsukuyomi follows the selected clone")
		player.MeleeHeroLockOnly=nil
		workspace.DescendantRemoving.fire(copy.Humanoid)
		assert(not aim.MeleeLock())
		table.remove(units)
	end
	assert(pick("Main",far)==far,"melee focus")
	assert(pick("Main")==near,"nearest hero wins tie in percent")
	creep.Humanoid.Health = 1
	assert(pick("Main",creep)==near,"creep focus cannot steal engage")
	assert(pick("Farm",far)==creep and pick("Siege",far)==tower,"buttons select different groups")
	tower.ProtectedByPreviousTower = true
	assert(not pick("Siege"),"protected tower never falls back to a different group")
	tower.ProtectedByPreviousTower = nil
	boss.Humanoid.Health = 95
	assert(pick("Farm")==creep and pick("Farm",boss)==boss,"nearest creep first, even before a wounded adult; focus wins")
	boss.Humanoid.Health, creep.Humanoid.Health = 0,100
	near.Humanoid.Health, far.Humanoid.Health, far.Humanoid.MaxHealth = 55,90,200
	assert(pick("Main")==near,"nearest hero by default")
	player.MeleePriority = "Percent"
	assert(pick("Main")==far,"low percentage first")
	player.MeleePriority = "Health"
	assert(pick("Main")==near,"lowest HP first")
	player.MeleePriority = "Closest"
	far.Humanoid.Health = 1
	assert(pick("Main")==near,"closest ignores HP")
	player.MeleePriority = nil
	far.Humanoid.MaxHealth, far.Humanoid.Health,near.Humanoid.Health = 100,100,100
	local previousQueries = radiusQueries
	assert(pick("Exact",creep)==creep and pick("Exact",tower)==tower,"exact includes nonheroes")
	assert(not pick("Exact") and not pick("Exact",ally),"exact never switches")
	assert(radiusQueries==previousQueries,"held lock has no radius scan")
	local projected = camera:WorldToScreenPoint(creep.HumanoidRootPart.Position)
	local pointer = V.new(projected.X,projected.Y)
	assert(pick("Manual",far,pointer)==creep and not pick("Manual",far,V.new(50,20)),"drag near or away")
	player.MeleeHeroLockOnly = true
	assert(pick("Manual",nil,pointer)~=creep,"hero filter")
	player.MeleeHeroLockOnly = false
	assert(#aim.MeleeHeroes(origin,10)==2,"portrait list excludes creeps, allies and structures")
	aim.SetMeleeLock(far)
	assert(aim.MeleeLock()==far and picks("BanshoTenin",far),"lock guides unit cast")
	assert(shot("ItachiFire").Unit:Dot(V.new(-2,0,-6).Unit)>.99999,"lock guides directional shot")
	assert(picks("KakashiRescue", ally),"lock never steers ally spell")
	assert(picks("BanshoTenin",creep,V.new(direction.X-422,direction.Y-195)),"manual aim overrides lock")
	wall = far
	assert(not pick("Exact",far) and pick("Main",far)==near and #aim.MeleeHeroes(origin,10)==1,"wall")
	assert(picks("BanshoTenin",near),"blocked lock cannot acquire through a wall")
	wall = nil
	assert(aim.PickMelee(origin,10,"Main",near,nil,function(m) return m~=near end)==far,"admit filter")
	for _, attr in {"InFog","ItachiHidden","NagatoHidden","ZabuzaHidden","BrushHidden","ObitoPhase","CombatDisabled","AtFountain","IsDestroyed"} do
		aim.SetMeleeLock(far)
		far[attr] = true
		assert(not aim.MeleeLock() and not pick("Exact",far) and #aim.MeleeHeroes(origin,10)==1,attr)
		far[attr] = nil
		assert(not aim.MeleeLock(),"revealing an enemy must not restore an old lock")
	end
	for _, owner in {far,player.Character} do
		for _, attr in {"LifeId","RoundId"} do
			aim.SetMeleeLock(far)
			owner[attr] += 1
			assert(not aim.MeleeLock(),"stale "..attr)
			owner[attr] -= 1
		end
	end
	aim.SetMeleeLock(far)
	far.Humanoid.Health = 0
	assert(not aim.MeleeLock() and not pick("Exact",far),"dead lock")
	far.Humanoid.Health = 100
	far.NejiGuardUntil = 1001
	assert(not pick("Exact",far),"active guard")
	far.NejiGuardUntil = 999
	assert(pick("Exact",far)==far,"guard expired")
	assert(not aim.PickMelee(origin,1,"Main",nil,nil),"distant actors outside radius")
	assert(aim.MeleeEligible(far) and not aim.MeleeEligible(ally),"eligibility excludes allies")
	for _,snake in {true,false} do
		local summon = unit("Red","Summon",25,0,0)
		if snake then summon.NativeAoda=true else summon.MeleeBodyReach=24 end
		local body = object("BasePart")
		body.Name = if snake then "CreatureBody" else "Dragon12"
		body.WoodDragonHurtbox = not snake
		body.Position, body.Size = V.new(4,0,0), V.new(2,2,2)
		body.CFrame = {
			PointToObjectSpace=function(_,point) return point-body.Position end,
			PointToWorldSpace=function(_,point) return point+body.Position end,
		}
		function summon:GetChildren() return {body} end
		workspace.DescendantAdded.fire(summon.Humanoid)
		if not snake then
			assert(not aim.MeleeEligible(summon),"summon without a combat role")
			summon.AutonomousSummon = true
		end
		local selected, point = aim.PickMelee(origin,6,"Main",nil,nil,function(model) return model == summon end)
		assert(selected==summon and point.X==3,"body in range despite distant navigation root")
		aim.SetMeleeLock(summon)
		summon.Humanoid.Parent=nil
		workspace.DescendantRemoving.fire(summon.Humanoid)
		assert(not aim.MeleeLock() and not pick("Exact",summon),"despawn releases tracked body and aim")
		table.remove(units)
	end
	services.UserInputService.PreferredInput = "KeyboardAndMouse"
	local hit = aim.Evaluate("ItachiFire",V.new(10,40))
	assert((hit-creep.HumanoidRootPart.Position).Magnitude<.001,"desktop uses world hit")
	services.UserInputService.PreferredInput = "Touch"
end
print("PASS Mobile aim: 6 techniques, 16 swipe angles, both sides, visibility, allies, units and melee")
