--!strict
local Identity = require(game:GetService("ReplicatedStorage").Shared.Game.CloneIdentity)
local Itachi=require(game:GetService("ReplicatedStorage").Shared.Abilities.ItachiDefinitions)
local Neji=require(game:GetService("ReplicatedStorage").Shared.Abilities.NejiDefinitions)
local Zabuza=require(game:GetService("ReplicatedStorage").Shared.Abilities.ZabuzaDefinitions)
local Visibility=require(script.Parent.KamuiVisibility)
-- Preview only: server services still decide legality, resources and hits.
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Camera = require(script.Parent.CameraController)
local Travel = require(script.Parent.KamuiAim)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Rules = require(Shared.Combat.BasicAttackRules)
local Reach = require(Shared.Combat.AbilityReach)
local EnemyVisibility = require(Shared.Combat.EnemyVisibility)
local BodyPick = require(script.Parent.AbilityBodyPick)
local Selection = require(Shared.Combat.MeleeSelection)
local Fountain = require(Shared.Game.FountainZone)
local Avatar = require(Shared.Config.KuramaAvatarConfig)
local CameraRules = require(Shared.Combat.CombatCameraRules)
local Units = require(Shared.Abilities.WorldUnits)
local Definitions = require(Shared.Abilities.NarutoDefinitions)
local Spells = require(Shared.Abilities.GamakichiSpells)
local Kcm = require(Shared.Abilities.NarutoKcmGameplay)
local Ranged = require(Shared.Abilities.NarutoRangedState)
local Guy=require(Shared.Abilities.GuyDefinitions)
local Madara=require(Shared.Abilities.MadaraDefinitions)
local Obito=require(Shared.Abilities.ObitoDefinitions)
local Kakashi=require(Shared.Abilities.KakashiDefinitions)
local Nagato=require(Shared.Abilities.NagatoDefinitions)
local Sasuke=require(Shared.Abilities.SasukeDefinitions)
local SasukePresentation=require(Shared.Abilities.SasukePresentation)
local Extras=require(Shared.Abilities.NarutoExtraCatalog)
local Targeting = {}
local Shapes = require(Shared.Abilities.AimShapes)
local View = require(script.Parent.AbilityAimView)
local rangedRadius = 636
local actors: {[Model]: Humanoid} = {}
local owners: {[Humanoid]: Model} = {}
local revision = 1
local function actorAdded(item: Instance)
	local model = item.Parent
	if item:IsA("Humanoid") and model and model:IsA("Model") and model:GetAttribute("EntityKind") ~= "Cosmetic" then
		actors[model], owners[item] = item, model
		revision += 1
	elseif item.Name == "HumanoidRootPart" and model and model:IsA("Model") and actors[model] then
		revision += 1 -- a streamed combat root can arrive after the humanoid
	end
end
for _, item in workspace:GetDescendants() do actorAdded(item) end
-- A visible new copy breaks tracking of this family only. Never signal an
-- unseen cast through fog, or alter a swing the server already accepted.
local copyListeners: {(Model, number) -> ()} = {}
function Targeting.OnEnemyCopy(fn: (Model, number) -> ())
	table.insert(copyListeners,fn)
end
local function copyAppeared(model: Model, id: number)
	local me = Players.LocalPlayer.Character
	local player = Players:GetPlayerByUserId(id)
	local owner = player and player.Character
	if not me or not owner or not actors[model] or actors[model].Health <= 0
		or owner:GetAttribute("TeamId") ~= model:GetAttribute("TeamId")
		or owner:GetAttribute("RoundId") ~= me:GetAttribute("RoundId")
		or not Targeting.MeleeEligible(model) then return end
	for _,fn in copyListeners do fn(owner,id) end
end
workspace.DescendantAdded:Connect(function(item)
	actorAdded(item)
	local model = if item:IsA("Humanoid") then owners[item] else nil
	local id = if model then Identity.cloneOwnerId(model) else nil
	if model and id then task.defer(copyAppeared,model,id) end
end)
workspace.DescendantRemoving:Connect(function(item)
	if item:IsA("Humanoid") then
		local model = owners[item]
		if model and actors[model] == item then actors[model] = nil end
		owners[item] = nil
		revision += 1
	elseif item.Name == "HumanoidRootPart" then
		revision += 1
	end
end)

local special: {[string]: string} = {
	KuramaBomb="Point", RasenshurikenThrow="Enemy", RasenRangan="Enemy", SageRasenganStrike="Enemy",
	ChoOdama="Point", CloneCommand="Unit", GamakichiOil="Enemy", GamakichiChop="Point",
	KcmDash="Either", RikudoHY="Point", RikudoHZ="Point",
}

-- Support areas still submit a ground point. Only the initial mobile aim
-- follows a friendly hero, so dragging can place the area anywhere in range.
local friendlyArea: {[string]: boolean} = {
	ChakraCloak=true, KakashiWaterWall=true, Extinguish=true, ItachiExtinguish=true,
}

local function targetKind(id: string): string
	local spell = Itachi.Spells[id] or Neji.Spells[id] or Zabuza.Spells[id] or Guy.Spells[id]
		or Madara.Spells[id] or Obito.Spells[id] or Kakashi.Spells[id] or Nagato.Spells[id]
		or Extras[id] or Sasuke.Spells[id]
	return if spell then spell.target else special[id] or "Self"
end
function Targeting.IsTargeted(id: string): boolean
	return targetKind(id)~="Self"
end
local function heroOnly(id: string): boolean
	return Itachi.Spells[id]~=nil and Itachi.Spells[id].target=="Enemy"
end
local function exclusions(forPointer: boolean?, bodies: {Model}?): {Instance}
	local player = Players.LocalPlayer
	local excluded: {Instance} = {}
	if forPointer then
		Camera.IgnoreOccluders(excluded)
		-- The camera can sit outside the arena while aiming back at a fountain.
		local map = workspace:FindFirstChild("Map")
		local ground = if map then map:FindFirstChild("Ground") else nil
		local guards = if ground then ground:FindFirstChild("BaseBoundaries") else nil
		if guards then table.insert(excluded, guards) end
	end
	if player.Character then table.insert(excluded, player.Character) end
	for _,other in Players:GetPlayers() do
		local m=other.Character
		if not m or m == player.Character then continue end
		if Visibility.hidden(m) and m:GetAttribute("TeamId")~=player:GetAttribute("TeamId") then
			table.insert(excluded,m)
		elseif bodies and Reach.radius(m)>0 then
			table.insert(bodies,m)
		end
	end
	local bots = workspace:FindFirstChild("TrainingBots")
	if bots then
		for _, bot in bots:GetChildren() do
			if bot:IsA("Model") and Visibility.hidden(bot) then table.insert(excluded,bot) end
		end
	end
	local summons = workspace:FindFirstChild("HeroSummons")
	if summons then for _, model in summons:GetChildren() do
		if not model:IsA("Model") then continue end
		if model:GetAttribute("TeamId") == player:GetAttribute("TeamId") or Visibility.hidden(model) then
			table.insert(excluded, model)
		elseif bodies and Reach.radius(model)>0 then
			table.insert(bodies,model)
		end
	end end
	return excluded
end
function Targeting.Pick(point: Vector2?): RaycastResult?
	local ray = Camera.GetAimRay(point)
	if not ray then return nil end
	local params = RaycastParams.new(); params.FilterDescendantsInstances = exclusions(true)
	return workspace:Raycast(ray.Origin, ray.Direction*500, params)
end
local function pickUnit(ray: Ray, params: RaycastParams, bodies: {Model}): BodyPick.Hit?
	return BodyPick.resolve(ray, workspace:Raycast(ray.Origin, ray.Direction*500, params), bodies)
end
local function unitAt(point: Vector2?): BodyPick.Hit?
	local ray = Camera.GetAimRay(point)
	if not ray then return nil end
	local params, bodies = RaycastParams.new(), {} :: {Model}
	params.FilterDescendantsInstances = exclusions(true, bodies)
	return pickUnit(ray, params, bodies)
end
local function modelAt(hit: BodyPick.Hit?): Model?
	local item = if hit then hit.Instance :: Instance else nil
	while item and item ~= workspace do
		if item:IsA("Model") and item:FindFirstChildOfClass("Humanoid") then return item end
		item = item.Parent
	end
	return nil
end
function Targeting.PickModel(point: Vector2?): Model? return modelAt(unitAt(point)) end
local terrain = RaycastParams.new()
terrain.RespectCanCollide = true
local combatRoots = OverlapParams.new()
local bodyPadding = Avatar.BodyRadius
local indexed = 0
local function bodyExtent(model: Model): number
	if model:GetAttribute("NativeAoda") then return 30 * ((model:GetAttribute("AodaScale") or 1) :: number) end
	return (model:GetAttribute("MeleeBodyReach") or model:GetAttribute("CombatBodyRadius") or 0) :: number
end
local function terrainParams(): RaycastParams
	if indexed==revision then return terrain end
	-- Share one membership refresh with terrain LOS. Only live root positions
	-- enter the engine's radius query. Decorations never distort priority.
	local ignored: {Instance}, roots: {Instance} = {}, {}
	bodyPadding = Avatar.BodyRadius
	for actor in actors do
		table.insert(ignored, actor)
		local root = actor:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then continue end
		table.insert(roots, root)
		bodyPadding = math.max(bodyPadding, bodyExtent(actor))
	end
	combatRoots.IncludeInstances = roots
	terrain.FilterDescendantsInstances = ignored
	indexed = revision
	return terrain
end
function Targeting.Geometry(id: string): (BasePart?, number, number)
	local player = Players.LocalPlayer
	local model = player.Character
	if id == "GamakichiOil" or id == "GamakichiChop" or id=="AodaBind" then
		model = nil
		local summons = workspace:FindFirstChild("HeroSummons")
		if summons then for _, child in summons:GetChildren() do
			if child:IsA("Model") and (if id=="AodaBind" then child:GetAttribute("NativeAoda") else child:GetAttribute("NativeGamakichi")) == true and child:GetAttribute("SummonOwner") == player.UserId then model = child; break end
		end end
	end
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	local range = if id=="KuramaBomb" then 2500 elseif id == "GamakichiOil" then Spells.Oil.Range elseif id == "GamakichiChop" then Spells.Chopping.Range
		elseif id=="RasenshurikenThrow" then 2000 elseif id=="SageRasenganStrike" then 400 elseif id=="RasenRangan" or id=="ChoOdama" then 600 elseif id == "KcmDash" then Kcm.Dash.RangeWarcraft elseif id == "RikudoHY" or id == "RikudoHZ" then Ranged.RangeWarcraft else Definitions.Clones.RangeWarcraft
	local radius = if id=="KuramaBomb" then 1000 elseif id == "GamakichiChop" then Spells.Chopping.Radius elseif id == "GamakichiOil" then Spells.Oil.Radius
		elseif id == "RikudoHY" or id == "RikudoHZ" then rangedRadius else 0
	if Sasuke.Spells[id] then range=Sasuke.Spells[id].range;radius=SasukePresentation.radius(id,Sasuke.Spells[id].radius) end
 if Itachi.Spells[id] then range=Itachi.Spells[id].range;radius=Itachi.Spells[id].radius end
 if Neji.Spells[id] then range=Neji.Spells[id].range;radius=Neji.Spells[id].radius end
 if Zabuza.Spells[id] then range=Zabuza.Spells[id].range;radius=Zabuza.Spells[id].radius end
 if Guy.Spells[id] then
  local state=game:GetService("Players").LocalPlayer:FindFirstChild("HeroState")
  range=Guy.range(id,if state then (state:GetAttribute("Rank_GuySenpu") or 1) :: number else 1)
  radius=Guy.Spells[id].radius
 end
 if Madara.Spells[id] then range=Madara.Spells[id].range;radius=Madara.Spells[id].radius end
 if Obito.Spells[id] then range=Obito.Spells[id].range;radius=Obito.Spells[id].radius end
 if Kakashi.Spells[id] then range=Kakashi.Spells[id].range;radius=Kakashi.Spells[id].radius end
 if id=="KakashiNinken" then
		local state=Players.LocalPlayer:FindFirstChild("HeroState")
		range=Kakashi.packRange(if state then (state:GetAttribute("Rank_KakashiPack") or 0) :: number else 0)
	end
 if Nagato.Spells[id] then range=Nagato.Spells[id].range;radius=Nagato.Spells[id].radius end
 if Extras[id] then range=Extras[id].range;radius=Extras[id].radius end
	if id=="SasukeGenjutsu" and model and model:GetAttribute("SasukeMode")==3 then range=500 end
	return if root and root:IsA("BasePart") then root else nil, Units.toStuds(range), Units.toStuds(radius)
end
local function guarded(model: Model): boolean
	return EnemyVisibility.guarded(model,workspace:GetServerTimeNow()) or Fountain.Protects(model)
end
local function aimDistance(id: string, model: Model?, delta: Vector3, range: number): number
	if id ~= "Neji64" then return Reach.distance(model, delta) end
	local radius = Reach.radius(model)
	if not Rules.withinReach(delta.X, delta.Y, delta.Z, range, radius, 0) then return math.huge end
	return math.clamp((delta * Vector3.new(1,0,1)).Magnitude - radius, 0, range)
end

-- Probe actual visible surfaces just outside the pointer. A wall blocks each ray
-- independently and a ground-targeted cast never enters this path.
local function assistedHit(id: string, point: Vector2?): BodyPick.Hit?
	local ray = Camera.GetAimRay(point)
	if not ray then return nil end
	local params = RaycastParams.new()
	local bodies: {Model} = {}
	params.FilterDescendantsInstances = exclusions(true, bodies)
	local direct = pickUnit(ray, params, bodies)
	local origin, range = Targeting.Geometry(id)
	if not origin then return direct end
	local basis = CFrame.lookAt(ray.Origin, ray.Origin + ray.Direction)
	local team = Players.LocalPlayer:GetAttribute("TeamId")
	local function validRoot(hit: BodyPick.Hit?): BasePart?
		local model = modelAt(hit)
		if not model then return nil end
		local hp = model:FindFirstChildOfClass("Humanoid")
		local root = model:FindFirstChild("HumanoidRootPart")
		local kind = Identity.targetKind(model)
		if not hp or hp.Health <= 0 or not root or not root:IsA("BasePart") then return nil end
		if kind ~= "Hero" and (heroOnly(id) or (kind ~= "Minion" and kind ~= "Summon")) then return nil end
		if model:GetAttribute("TeamId")~=team and (guarded(model) or Visibility.hidden(model)) then return nil end
		if id ~= "BanshoTenin" and team ~= nil and team == model:GetAttribute("TeamId") then return nil end
		if model:GetAttribute("NagatoHidden") or model:FindFirstChildOfClass("ForceField") or model:GetAttribute("CombatDisabled") or model:GetAttribute("IsDestroyed") then return nil end
		if aimDistance(id, model, root.Position - (origin :: BasePart).Position, range) > range then return nil end
		return root
	end
	if validRoot(direct) then return direct end
	for _, degrees in {0.5, 1} do
		local spread = math.tan(math.rad(degrees))
		local best: RaycastResult? = nil
		local bestError = math.huge
		for index = 0, 7 do
			local angle = index * math.pi / 4
			local offset = basis.RightVector * math.cos(angle) + basis.UpVector * math.sin(angle)
			local hit = workspace:Raycast(ray.Origin, (ray.Direction + offset * spread).Unit * 500, params)
			local root = validRoot(hit)
			if not root then continue end
			local errorAngle = 1 - ray.Direction:Dot((root.Position - ray.Origin).Unit)
			if errorAngle < bestError then bestError, best = errorAngle, hit end
		end
		if best then return best end
	end
	return direct
end

local function assistsEnemy(id: string): boolean
	return targetKind(id)=="Enemy" or (Extras[id]~=nil and Extras[id].target=="Unit")
end

local function shapeId(id: string, caster: Model?): string
	if caster then
		if id=="ObitoFire" and caster:GetAttribute("ObitoMangekyo")
			and ((caster:GetAttribute("Ready_ObitoTravel") or 0) :: number)<=workspace:GetServerTimeNow() then return "ObitoRanbu" end
		if id=="YasakaVolley" and ((caster:GetAttribute("MadaraForm") or 0) :: number)>=2 then return "YasakaWide" end
		if id=="GreatFireFront" then
			local state=Players.LocalPlayer:FindFirstChild("HeroState")
			local rank=if state then (state:GetAttribute("Rank_MadaraFire") or 1) :: number else 1
			return Madara.fireVariant(id,rank,(caster:GetAttribute("Mana") or 0) :: number)
		end
	end
	return id
end
function Targeting.Caption(id: string): string
	if heroOnly(id) then return "Вражеский герой" end
	local _,_,radius=Targeting.Geometry(id)
	return Shapes.caption(shapeId(id,Players.LocalPlayer.Character),targetKind(id),radius)
end

-- A heading can point beyond cast range, but the submitted point must not.
local function directionalPoint(origin: Vector3, range: number, position: Vector3): Vector3?
	local delta = (position-origin)*Vector3.new(1,0,1)
	if delta.Magnitude < .05 or range <= .01 then return nil end
	return origin+delta.Unit*math.min(delta.Magnitude,range-.01)
end

local function evaluateHit(id: string, hit: BodyPick.Hit): (any, string?, Vector3?)
	local model = modelAt(hit)
	local kind = targetKind(id)
	local area = kind=="Point"
	local target: any = if area then hit.Position elseif kind=="Either" or id=="Amenotejikara" then model or hit.Position else model
	if not target then
		local reason = if kind=="Ally" then "Выберите союзника" elseif heroOnly(id) then "Выберите вражеского героя"
			elseif kind=="Unit" or id=="BanshoTenin" then "Выберите бойца" else "Выберите противника"
		return nil,reason,hit.Position
	end
	local origin, range = Targeting.Geometry(id); if not origin then return nil, "Источник способности недоступен", hit.Position end
	local position = hit.Position
	if area and Shapes.directional(id) then
		local projected = directionalPoint(origin.Position, range, position)
		if not projected then return nil,"Укажите направление",nil end
		position, target = projected, projected
	elseif id=="KakashiKamui" then
		if not model and hit.Normal.Y>.65 then position+=Vector3.yAxis*2.25 end
		target=position
	elseif area then
		-- Aiming at a torso anchors the area to the floor under it, not to its side normal.
		local ground = workspace:Raycast(position+Vector3.new(0,12,0),Vector3.new(0,-36,0),terrainParams())
		if not ground then
			return nil, if Input.PreferredInput == Enum.PreferredInput.Touch then "Коснитесь земли" else "Наведите курсор на землю", position
		end
		if id=="ObitoWood" and ground.Normal.Y<.5 then return nil,"Выберите поверхность земли",position end
		position = ground.Position; target = position
	end
	if typeof(target) == "Instance" then
		local targetModel = target :: Model
		local hp = targetModel:FindFirstChildOfClass("Humanoid")
		local root = targetModel:FindFirstChild("HumanoidRootPart")
		local ownTeam = Players.LocalPlayer:GetAttribute("TeamId")
		local caster = Players.LocalPlayer.Character
		if not hp or hp.Health <= 0 or not root or not root:IsA("BasePart") or targetModel:FindFirstChildOfClass("ForceField")
			or (targetModel:GetAttribute("TeamId")~=ownTeam and (guarded(targetModel) or Visibility.hidden(targetModel)))
			or (id=="ObitoBarrier" and targetModel:GetAttribute("TeamId")~=ownTeam) or targetModel:GetAttribute("ObitoPhase") or (caster and caster:GetAttribute("ObitoRealm")~=targetModel:GetAttribute("ObitoRealm")) or targetModel:GetAttribute("NagatoHidden") == true or targetModel:GetAttribute("CombatDisabled") == true or targetModel:GetAttribute("IsDestroyed") == true
			or ((id=="ChameleonAlly" or id=="KakashiRescue") and (targetModel:GetAttribute("EntityKind")~="Hero" or targetModel:GetAttribute("TeamId")~=ownTeam)) or (id~="ObitoVortex" and id~="ObitoBarrier" and id~="ChameleonAlly" and id~="KakashiRescue" and id~="BanshoTenin" and id~="AodaBind" and ownTeam ~= nil and targetModel:GetAttribute("TeamId") == ownTeam) then return nil, "Недоступная цель", hit.Position end
		local role = Identity.targetKind(targetModel)
		if heroOnly(id) and role~="Hero" then return nil,"Выберите вражеского героя",hit.Position end
		if id ~= "CloneCommand" and role ~= "Hero" and role ~= "Minion" and role ~= "Summon" then return nil, "Выберите бойца", hit.Position end
		position = root.Position
	end
	if Obito.Spells[id] then range=Units.toStuds(Obito.castRange(id,typeof(target)=="Instance")) end
	local unit = if typeof(target)=="Instance" then target :: Model else nil
	if aimDistance(id, unit, position-origin.Position, range) > range then return nil, "Слишком далеко", position end
 local character=Players.LocalPlayer.Character
 if id=="Amenotejikara" and typeof(target)=="Vector3" and character and ((character:GetAttribute("AmenotejikaraSelectingUntil") or 0) :: number)<=workspace:GetServerTimeNow() then
  local delta=position-origin.Position;if delta.Magnitude>Units.toStuds(900) then position=origin.Position+delta.Unit*Units.toStuds(900);target=position end
 end
	-- Only these techniques use server terrain visibility checks. Clone orders,
	-- Sleep and ranged ultimates must not acquire a new client-only LOS restriction.
	local checkBody = id == "Neji64" or heroOnly(id) or id == "KcmDash"
		or (id == "SageRasenganStrike" and Reach.radius(unit) > 0)
	if checkBody or id == "GamakichiOil" or id == "GamakichiChop" then
		local destination = if checkBody then position else position+Vector3.new(0,.1,0)
		if workspace:Raycast(origin.Position, destination-origin.Position, terrainParams()) then return nil, "Путь перекрыт", position end
	end
	if id == "KcmDash" then
		if math.abs(position.Y-origin.Position.Y)>12 then return nil, "Слишком большой перепад высоты", position end
		local destination = position
		if typeof(target) == "Instance" then
			local flat = (origin.Position-destination)*Vector3.new(1,0,1)
			if flat.Magnitude>.01 then destination += flat.Unit*Reach.standoff(unit,flat.Magnitude,3) end
		end
		local params = RaycastParams.new(); params.RespectCanCollide = true
		local ignored: {Instance} = {}; if Players.LocalPlayer.Character then table.insert(ignored,Players.LocalPlayer.Character :: Model) end
		if typeof(target) == "Instance" then table.insert(ignored,target) end
		params.FilterDescendantsInstances = ignored
		local ground = workspace:Raycast(destination+Vector3.new(0,6,0),Vector3.new(0,-18,0),params)
		if not ground or ground.Normal.Y<.5 then return nil, "Выберите устойчивую поверхность", position end
		local humanoid = if origin.Parent then origin.Parent:FindFirstChildOfClass("Humanoid") else nil
		destination = Vector3.new(destination.X,ground.Position.Y+(if humanoid then humanoid.HipHeight else 2)+origin.Size.Y/2,destination.Z)
		local movement = destination-origin.Position
		if movement.Magnitude>.01 and workspace:Blockcast(origin.CFrame,origin.Size*.8,movement,params) then return nil, "Путь перекрыт", destination end
		position = destination
	end
	return target, nil, position
end

function Targeting.Evaluate(id: string, point: Vector2?): (any, string?, Vector3?)
	if id=="ObitoTravel" then return Travel.evaluate(point,true) end
	if point and Input.PreferredInput == Enum.PreferredInput.Touch and targetKind(id)=="Point" and Shapes.directional(id) then
		-- Resolve both preview and release against the caster's horizontal plane.
		-- A head, wall or slope under the virtual stick cannot deflect the shot.
		local root, range = Targeting.Geometry(id)
		if not root then return nil, "Источник способности недоступен", nil end
		local ray = Camera.GetAimRay(point)
		if ray then
			local t = CameraRules.planeDistance(ray.Origin.Y, ray.Direction.Y, root.Position.Y)
			local projected = if t then directionalPoint(root.Position, range, ray.Origin + ray.Direction*t) else nil
			if projected then return projected, nil, projected end
		end
		return nil, "Укажите направление", nil
	end
	local hit = if targetKind(id) == "Point" then Targeting.Pick(point)
		elseif assistsEnemy(id) then assistedHit(id, point) else unitAt(point)
	if not hit then
		return nil, if Input.PreferredInput == Enum.PreferredInput.Touch then "Коснитесь цели или земли" else "Наведите курсор на цель или землю", nil
	end
	return evaluateHit(id, hit)
end

-- Rank only the actors already tracked for combat. Filter by distance before
-- projecting, and test sight only if a candidate can improve the current pick.
local function nearest(id: string, origin: Vector3, range: number, ally: boolean, heading: Vector3?,
	accept: (Model, Vector3, Vector2) -> boolean, focus: Model?): (Model?, Vector3?, Vector2?)
	local camera = workspace.CurrentCamera
	if not camera then return nil, nil, nil end
	local player = Players.LocalPlayer
	local caster, team = player.Character, player:GetAttribute("TeamId")
	local best: Model? = nil
	local position: Vector3? = nil
	local point: Vector2? = nil
	local score = math.huge
	local ground = targetKind(id)=="Point"
	for model in actors do
		if model == caster or (team ~= nil and model:GetAttribute("TeamId") == team) ~= ally then continue end
		local root = model:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then continue end
		local offset = root.Position - origin
		local distance = aimDistance(id, if ground then nil else model, offset, range)
		if distance > range then continue end
		-- A hero outranks even a point-blank creep on auto aim. A manual unit
		-- pick still follows the stick, and ally spells keep their own ordering.
		if not ally and not heading then
			if model == focus then distance = -math.huge
			elseif Identity.targetKind(model) == "Hero" then distance -= range + 1 end
		end
		if distance >= score then continue end
		if heading then
			local flat = offset * Vector3.new(1, 0, 1)
			if flat.Magnitude < .01 then continue end
			local alignment = heading:Dot(flat.Unit)
			if alignment < math.cos(math.rad(30)) then continue end
			-- Dragging at a unit favours a precise line over a closer bystander.
			distance += (1 - alignment) * range * 6
			if distance >= score then continue end
		end
		local hp = model:FindFirstChildOfClass("Humanoid")
		if not hp or hp.Health <= 0 or model:FindFirstChildOfClass("ForceField") or model:GetAttribute("CombatDisabled")
			or model:GetAttribute("IsDestroyed") or model:GetAttribute("ObitoPhase")
			or (caster and model:GetAttribute("ObitoRealm") ~= caster:GetAttribute("ObitoRealm"))
			or (not ally and (guarded(model) or Visibility.hidden(model))) then continue end
		-- ScreenPointToRay takes coordinates relative to the same inset as touch.
		local projected, onScreen = camera:WorldToScreenPoint(root.Position)
		if not onScreen or workspace:Raycast(origin, offset, terrainParams()) then continue end
		local screen = Vector2.new(projected.X, projected.Y)
		if accept(model, root.Position, screen) then
			best, position, point, score = model, root.Position, screen, distance
		end
	end
	return best, position, point
end

function Targeting.MeleeEligible(target: Model): boolean
	local caster = Players.LocalPlayer.Character
	local hp = actors[target]
	if not caster or not hp or hp.Health <= 0 or target == caster or not target.Parent then return false end
	local team = Players.LocalPlayer:GetAttribute("TeamId")
	if team ~= nil and target:GetAttribute("TeamId") == team then return false end
	local round = caster:GetAttribute("RoundId")
	if round ~= nil and target:GetAttribute("RoundId") ~= round then return false end
	if guarded(target) then return false end
	if target:GetAttribute("EntityKind") == "Summon" and not (
		target:GetAttribute("AutonomousSummon") or target:GetAttribute("MadaraGunbaiBarrier")
		or target:GetAttribute("NativeNarutoClone") or target:GetAttribute("NativeMeditationClone")
		or target:GetAttribute("NativeGamakichi") or target:GetAttribute("NativeAoda")
		or target:GetAttribute("NativeNagatoSummon") or target:GetAttribute("KakashiSummon")
	) then return false end
	return not target:GetAttribute("CombatDisabled") and not target:GetAttribute("IsDestroyed")
		and not Visibility.hidden(target)
		and not target:GetAttribute("ObitoPhase") and caster:GetAttribute("ObitoRealm") == target:GetAttribute("ObitoRealm")
		and not target:FindFirstChildOfClass("ForceField")
		and not target:GetAttribute("ProtectedByTowers") and not target:GetAttribute("ProtectedByPreviousTower")
end

-- A lock belongs to two specific lives. Never reacquire a returning hero
-- just because the respawn system reused the model.
type Lock = {caster: Model, target: Model, casterLife: any, targetLife: any, round: any}
local lock: Lock? = nil
Targeting.OnEnemyCopy(function(owner,id)
	if lock and Identity.belongsTo(lock.target,owner,id) then lock = nil end
end)
function Targeting.SetMeleeLock(target: Model?)
	local caster = Players.LocalPlayer.Character
	lock = nil
	if not caster or not target or not Targeting.MeleeEligible(target) then return end
	lock = {caster = caster, target = target, casterLife = caster:GetAttribute("LifeId"),
		targetLife = target:GetAttribute("LifeId"), round = caster:GetAttribute("RoundId")}
end

function Targeting.MeleeLock(): Model?
	local saved = lock
	if not saved then return nil end
	local caster, target = saved.caster, saved.target
	local hp = actors[caster]
	if Players.LocalPlayer.Character ~= caster or not hp or hp.Health <= 0
		or saved.casterLife ~= caster:GetAttribute("LifeId") or saved.targetLife ~= target:GetAttribute("LifeId")
		or saved.round ~= caster:GetAttribute("RoundId") or not Targeting.MeleeEligible(target)
		or (Players.LocalPlayer:GetAttribute("MeleeHeroLockOnly") and Identity.targetKind(target) ~= "Hero") then
		lock = nil
		return nil
	end
	return target
end

local function meleeRoots(origin: Vector3, range: number): {BasePart}
	terrainParams()
	return workspace:GetPartBoundsInRadius(origin, range + bodyPadding, combatRoots)
end

function Targeting.MeleeHeroes(origin: Vector3, range: number): {Model}
	local camera, caster = workspace.CurrentCamera, Players.LocalPlayer.Character
	local heroes: {Model} = {}
	if not camera or not caster then return heroes end
	for _, root in meleeRoots(origin, range) do
		local model = root.Parent
		if not model or not model:IsA("Model") or Identity.targetKind(model) ~= "Hero" then continue end
		local delta = root.Position - origin
		if delta.Magnitude > range + ((model:GetAttribute("CombatBodyRadius") or 0) :: number)
			or not Targeting.MeleeEligible(model) then continue end
		local _, onScreen = camera:WorldToScreenPoint(root.Position)
		if onScreen and not workspace:Raycast(origin, delta, terrainParams()) then table.insert(heroes, model) end
	end
	return heroes
end

-- Long summons turn independently of their navigation root. Aim at a
-- visible body segment. MeleeQuery still decides the actual strike contact.
local function bodyPoint(model: Model, origin: Vector3, range: number, camera: Camera): Vector3?
	local nearestPoint: Vector3? = nil
	local limit = range
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") or (part.Name ~= "CreatureBody" and not part:GetAttribute("WoodDragonHurtbox")) then continue end
		local half = part.Size * .5
		local probe = part.CFrame:PointToObjectSpace(origin)
		local point = part.CFrame:PointToWorldSpace(probe:Max(-half):Min(half))
		local delta = point - origin
		if delta.Magnitude < .01 then point = part.Position; delta = point - origin end
		if delta.Magnitude > limit then continue end
		local _, onScreen = camera:WorldToScreenPoint(point)
		if onScreen and not workspace:Raycast(origin, delta, terrainParams()) then
			nearestPoint, limit = point, delta.Magnitude
		end
	end
	return nearestPoint
end

function Targeting.PickMelee(origin: Vector3, range: number, mode: string, focus: Model?, reticle: Vector2?,
	admit: ((Model, Vector3) -> boolean)?): (Model?, Vector3?)
	local camera = workspace.CurrentCamera
	local player = Players.LocalPlayer
	local caster = player.Character
	if not camera or not caster or range <= 0 or (mode == "Manual" and not reticle) then return nil, nil end
	local priority = (player:GetAttribute("MeleePriority") or Selection.DefaultPriority) :: string
	local heroesOnly = player:GetAttribute("MeleeHeroLockOnly") == true
	local best: Model?, point: Vector3? = nil, nil
	local bestGroup, bestMetric, bestDistance = math.huge, math.huge, math.huge
	local function consider(model: Model, root: BasePart)
		local hp = actors[model]
		if not hp or model == caster or hp.Health <= 0 then return end
		local kind = Identity.targetKind(model)
		local group = Selection.group(mode, kind, model == focus, heroesOnly)
		if not group or group > bestGroup then return end
		local long = model:GetAttribute("MeleeBodyReach") or model:GetAttribute("NativeAoda")
		local location = if long then bodyPoint(model, origin, range, camera) else root.Position
		if not location then return end
		local delta = location - origin
		local distance = math.max(0, delta.Magnitude - ((model:GetAttribute("CombatBodyRadius") or 0) :: number))
		if distance > range then return end
		local manual = mode == "Manual"
		local metric: number
		if manual and reticle then
			local screen, onScreen = camera:WorldToScreenPoint(location)
			if not onScreen then return end
			metric = (reticle - Vector2.new(screen.X, screen.Y)).Magnitude
			if metric > Selection.ReticleRadius then return end
		else
			metric = Selection.metric(priority, kind == "Hero", hp.Health, hp.MaxHealth, distance)
		end
		if not Selection.better(group, metric, distance, bestGroup, bestMetric, bestDistance)
			or not Targeting.MeleeEligible(model) then return end
		if not long then
			if not manual then
				local _, onScreen = camera:WorldToScreenPoint(location)
				if not onScreen then return end
			end
			if workspace:Raycast(origin, delta, terrainParams()) then return end
		end
		if admit and not admit(model, location) then return end
		bestGroup, bestMetric, bestDistance = group, metric, distance
		best, point = model, location
	end
	if mode == "Exact" then
		if focus then
			local root = focus:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then consider(focus, root) end
		end
	else
		for _, root in meleeRoots(origin, range) do
			local model = root.Parent
			if model and model:IsA("Model") then consider(model, root) end
		end
	end
	return best, point
end

-- A touch on a button is never itself a world coordinate. Both preview and
-- release receive a screen point relative to the same camera and GUI inset.
function Targeting.TouchGrab(delta: Vector2?): (Model?, Vector3?, Vector2?)
	local root, range = Targeting.Geometry("Neji64")
	if not root then return nil, nil, nil end
	local heading = if delta and delta.Magnitude >= 8 then Camera.MoveDirection(delta.X, delta.Y) else nil
	local focus = if heading then nil else Targeting.MeleeLock()
	-- A foreground minion must not replace a selected hero on the second camera ray.
	return nearest("Neji64", root.Position, range, false, heading, function(model)
		local kind = model:GetAttribute("EntityKind")
		return (kind=="Hero" or kind=="Minion" or kind=="Summon")
			and not model:GetAttribute("SoulHeld") and Targeting.MeleeEligible(model)
	end, focus)
end

function Targeting.TouchPoint(id: string, delta: Vector2?): Vector2?
	local kind = targetKind(id)
	if kind == "Self" or id == "ObitoTravel" then return nil end
	local camera = workspace.CurrentCamera
	local root, range = Targeting.Geometry(id)
	if not camera or not root or range <= 0 then return nil end
	local directional = kind == "Point" and Shapes.directional(id)
	if directional and delta and delta.Magnitude >= 8 then
		-- Offset from the caster in screen space. Rotating just by camera yaw
		-- would flatten diagonal swipes on the tilted battlefield.
		local center = camera:WorldToScreenPoint(root.Position)
		return Vector2.new(center.X,center.Y) + delta.Unit * math.min(68, camera.ViewportSize.Y*.2)
	end
	local heading = if delta and delta.Magnitude >= 8 then Camera.MoveDirection(delta.X, delta.Y) else nil
	if not heading or (kind ~= "Point" and kind ~= "Either") then
		local params = if directional then nil else RaycastParams.new()
		local bodies: {Model} = {}
		if params then params.FilterDescendantsInstances = exclusions(true, if kind=="Point" then nil else bodies) end
		local origin = root.Position
		local support = friendlyArea[id] == true
		local friendly = kind == "Ally" or support
		local locked = if not friendly and not heading then Targeting.MeleeLock() else nil
		local _, position, point = nearest(id, origin, range, friendly, heading, function(model, location, screen)
			local role = if friendly then model:GetAttribute("EntityKind") else Identity.targetKind(model)
			if role ~= "Hero" and (support or heroOnly(id) or (role ~= "Minion" and role ~= "Summon")) then return false end
			if support then
				if Visibility.presentation(model) >= 1 then return false end
				if id=="ChakraCloak" and ((model:GetAttribute("SusanooForm") or 0) :: number)>=2 then return false end
			end
			if directional then
				-- Aim at the centre, not at the surface of a limb or intervening creep.
				local eye = camera.CFrame.Position
				return ((location-origin)*Vector3.new(1,0,1)).Magnitude >= .05
					and not workspace:Raycast(eye, location-eye, terrainParams())
			end
			local ray = Camera.GetAimRay(screen)
			if not ray then return false end
			if not params then return false end
			local hit = pickUnit(ray, params, bodies)
			if not hit or modelAt(hit) ~= model then return false end
			local _, reason = evaluateHit(id, hit)
			return reason == nil
		end, locked)
		if directional and position then
			heading = (position-origin) * Vector3.new(1,0,1)
		elseif point then return point end
	end
	-- Without a target a directional shot still has a useful facing. Never
	-- invent a destination for a dash, teleport or an area cast on a short tap.
	if not directional and (not heading or (kind ~= "Point" and kind ~= "Either")) then return nil end
	local direction = heading or root.CFrame.LookVector * Vector3.new(1,0,1)
	if direction.Magnitude < .01 then return nil end
	if id == "ObitoChains" then range = Units.toStuds(Obito.castRange(id,false)) end
	local reach = if directional then math.min(range, 16) else range * math.min(.97, (if delta then delta.Magnitude else 0) / 68)
	local center = root.Position + direction.Unit * reach
	local surface = if directional then nil else workspace:Raycast(center + Vector3.yAxis * 12, -Vector3.yAxis * 36, terrainParams())
	local projected = camera:WorldToScreenPoint(if surface then surface.Position else center)
	return if projected.Z > 0 then Vector2.new(projected.X, projected.Y) else nil
end

local lastId: string? = nil
local nextPreview = 0
local lastReason: string? = nil
function Targeting.Clear()
	Travel.clear()
	View.clear()
	lastId,lastReason=nil,nil
	Players.LocalPlayer:SetAttribute("AimTargetValid", nil)
end

function Targeting.ClearThrow()
	if lastId == "RasenshurikenThrow" then Targeting.Clear() end
end

local function floorPoint(position: Vector3): Vector3
	local hit=workspace:Raycast(position+Vector3.yAxis*2,-Vector3.yAxis*32,terrainParams())
	return (if hit then hit.Position else position)+Vector3.yAxis*.14
end

-- Clicks always evaluate the live pointer. Only the cosmetic preview is capped.
function Targeting.Preview(id: string, point: Vector2?, selected: Model?): string?
	local now=os.clock()
	if id==lastId and now<nextPreview then return lastReason end
	if id=="ObitoTravel" and lastId~=id then View.clear() end
	lastId,nextPreview=id,now+1/30
	if id=="ObitoTravel" then
		lastReason=Travel.preview(point)
		return lastReason
	end
	local root,range,radius=Targeting.Geometry(id)
	local target:any,reason:string?,position:Vector3?
	if not root then reason="Источник способности недоступен"
	elseif id=="Neji64" and selected then
		target, position = selected, selected:GetPivot().Position
	elseif not point and Input.PreferredInput == Enum.PreferredInput.Touch then reason="Коснитесь цели на поле"
	elseif Camera.CanAim() then target,reason,position=Targeting.Evaluate(id,point)
	else reason="Наведите курсор на поле" end
	local player=Players.LocalPlayer
	player:SetAttribute("AimTargetValid",reason==nil)
	if root then
		local unit = if typeof(target)=="Instance" then target :: Model else nil
		local shape=shapeId(id,player.Character)
		if id=="ObitoChains" then range=Units.toStuds(Obito.castRange(id,unit~=nil)) end
		local base=floorPoint(root.Position)
		local marker = if not position then nil elseif id=="KakashiKamui" then position else floorPoint(position)
		View.render(shape,base,marker,range,radius,unit,reason==nil,terrainParams(),root)
	else View.clear() end
	lastReason=reason
	return reason
end
return Targeting
