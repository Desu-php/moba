--!strict
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Gui = game:GetService("GuiService")
local Sound = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.CameraConfig)
local Village = require(Shared.Config.VillageLobby)
local Rules = require(Shared.Combat.CombatCameraRules)
local Landing = require(Shared.Combat.ObitoKamuiLanding)
local Pointer = require(script.Parent.AbilityPointerInput)
local Overlay = require(script.Parent.CombatOverlay)
local Ura = require(script.Parent.GuyMotion).ura

local Controller = {TravelTap = Instance.new("BindableEvent"), WorldTap = Instance.new("BindableEvent")}
local player = Players.LocalPlayer
local started, focused, active, enabled = false, true, false, true
local followed: Model? = nil
local previousHumanoid: Humanoid? = nil
local previousAutoRotate = true
local previousCamera: Camera? = nil
local previousType = Enum.CameraType.Custom
local previousFov = 70
local previousListener: {any}? = nil
local pivot: Vector3? = nil
local villageFocus: Vector3? = nil
local villageDistance = 0
local desktopZoom, distance = Config.Distance, Config.Distance
local scout = Vector3.zero
local faded: {[BasePart]: number} = {}
local nextScan = 0
local frame = 0
local checkedFrame = -1
local pointerPosition = Vector2.zero
local overWorld = false
local feedback: Frame? = nil
type Travel = {entry: Vector3, center: Vector3, zoom: number, x: number, z: number, recenter: boolean}
local travel: Travel? = nil
local kamuiEntry: Vector3? = nil
local touchDirection: Vector3? = nil
local castDirection: Vector3? = nil
local castUntil = 0
local castActor: Model? = nil
local browse: Vector3? = nil
local mapHeld = false
type Drag = {owner: InputObject, pressed: number, start: Vector2, last: Vector2, moved: boolean, touch: boolean, view: Travel?}
local drag: Drag? = nil

local function releasePan()
	drag, browse, mapHeld = nil, nil, false
end

function Controller.SetTouchDirection(direction: Vector3?)
	touchDirection = direction
end

function Controller.CanWalkVillage(): boolean
	local status = player:GetAttribute("QueueStatus")
	return focused and player:GetAttribute("InVillage") == true and (status == nil or status == "Busy") and not Gui.MenuIsOpen
		and not Input:GetFocusedTextBox() and not player:GetAttribute("DeveloperConsoleOpen")
end

local function canControl(): boolean
	return started and enabled and active and not player:GetAttribute("InVillage") and Rules.canControl(focused, Gui.MenuIsOpen, Input:GetFocusedTextBox() ~= nil,
		Overlay.blocked(player))
end

function Controller.CanMove(): boolean
	return travel == nil and canControl()
end

function Controller.CanAim(): boolean
	local camera = workspace.CurrentCamera
	if not camera or not canControl() then return false end
	-- Touch actions own their finger. A mouse position over a HUD button
	-- must never suppress the other thumb's aim or the travel reticle.
	if Input.PreferredInput == Enum.PreferredInput.Touch then return true end
	local mouse = Input:GetMouseLocation()
	if checkedFrame ~= frame or mouse ~= pointerPosition then
		checkedFrame, pointerPosition = frame, mouse
		overWorld = Pointer.overWorld(mouse, camera.ViewportSize)
	end
	return overWorld
end

function Controller.GetAimRay(point: Vector2?): Ray?
	local camera = workspace.CurrentCamera
	if not camera then return nil end
	if point then return camera:ScreenPointToRay(point.X, point.Y) end
	if Input.PreferredInput == Enum.PreferredInput.Touch then
		local center = camera.ViewportSize * .5
		return camera:ViewportPointToRay(center.X, center.Y)
	end
	local mouse = Input:GetMouseLocation()
	return camera:ViewportPointToRay(mouse.X, mouse.Y)
end

function Controller.GetAimDirection(): Vector3?
	if travel then return nil end
	local model = player.Character
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then return nil end
	if Input.PreferredInput == Enum.PreferredInput.Touch then
		if touchDirection then return touchDirection end
		local hp = if model then model:FindFirstChildOfClass("Humanoid") else nil
		local move = if hp then hp.MoveDirection * Vector3.new(1,0,1) else Vector3.zero
		if move.Magnitude > .01 then return move.Unit end
		-- The attack protocol requires horizontal unit vectors even while
		-- the character is pitching on a slope or being knocked back.
		local flat = root.CFrame.LookVector * Vector3.new(1,0,1)
		return if flat.Magnitude > .001 then flat.Unit else nil
	end
	local ray = Controller.GetAimRay()
	if ray and Controller.CanAim() then
		local t = Rules.planeDistance(ray.Origin.Y, ray.Direction.Y, root.Position.Y)
		if t then
			local flat = (ray.Origin + ray.Direction*t - root.Position) * Vector3.new(1,0,1)
			if flat.Magnitude > Config.AimDeadzone then return flat.Unit end
		end
	end
	local look = root.CFrame.LookVector * Vector3.new(1,0,1)
	return if look.Magnitude > .001 then look.Unit else nil
end

function Controller.MoveDirection(x: number, z: number): Vector3
	local yaw = math.rad(Config.Yaw) + (if player:GetAttribute("TeamId") == "Red" then math.pi else 0)
	local dx, dz = Rules.worldMove(x, z, yaw)
	return Vector3.new(dx, 0, dz)
end

function Controller.Zoom(steps: number)
	if travel then
		travel.zoom = math.clamp(travel.zoom - steps * Config.ZoomStep, Config.TravelMin, Config.TravelMax)
		return
	end
	desktopZoom = math.clamp(desktopZoom - steps * Config.ZoomStep, Config.MinimumDistance, Config.MaximumDistance)
end

function Controller.IsTraveling(): boolean
	return travel ~= nil
end

function Controller.BeginTravel(entry: Vector3)
	if travel then return end
	releasePan()
	local start = Landing.clamp(entry)
	travel = {entry = start, center = start, zoom = Config.TravelDistance, x = 0, z = 0, recenter = false}
	nextScan = 0
end

function Controller.EndTravel()
	local view = travel
	if not view then return end
	travel = nil
	releasePan()
	pivot, scout, nextScan = nil, Vector3.zero, 0
end

local function canPan(): boolean
	local actor = player.Character
	if not canControl() or not actor then return false end
	if travel then return actor:GetAttribute("ObitoDimension") == true end
	local state = game.ReplicatedStorage:FindFirstChild("SurvivalState")
	return state ~= nil and state:GetAttribute("Phase") == "InProgress"
		and not actor:GetAttribute("ObitoRealm") and not player:GetAttribute("SelectingCloneTarget")
		and not player:GetAttribute("SelectingItem") and not player:GetAttribute("TouchSkillHeld")
		and not player:GetAttribute("MeleeButton")
end

-- The minimap navigates only. Releasing it never confirms an ability.
function Controller.MapPoint(point: Vector3?)
	if not point then
		if mapHeld then releasePan() end
		return
	end
	if drag or not canPan() then return end
	local view = travel
	local at = if view then view.entry else pivot
	if not at then return end
	mapHeld = true
	local center = Landing.clamp(Vector3.new(point.X, at.Y, point.Z))
	if view then view.center = center else browse = center end
	nextScan = 0
end

local function position(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end

-- The targeting listener and camera receive the same InputObject in either
-- order. A cast consumes this finger even if it clears its target at once.
local consumed: {[InputObject]: boolean} = setmetatable({}, {__mode="k"})
function Controller.ConsumeTouch(input: InputObject)
	consumed[input]=true
	if drag and drag.owner==input then releasePan() end
end

local function beginDrag(input: InputObject, processed: boolean)
	local touch = input.UserInputType == Enum.UserInputType.Touch
	if not touch and (not travel or input.UserInputType ~= Enum.UserInputType.MouseButton1) then return end
	if consumed[input] or drag or mapHeld or not canPan() or not Pointer.worldClick(processed, input.Position) then return end
	local point = position(input)
	drag = {owner=input, pressed=os.clock(), start=point, last=point, moved=false, touch=touch, view=travel} :: Drag
end

local function moveDrag(g: Drag, point: Vector2)
	local camera = workspace.CurrentCamera
	local view = travel
	if not camera or not canPan() or g.view ~= view then releasePan(); return end
	local offset = point - g.start
	g.moved = Rules.dragging(g.moved, offset.X, offset.Y,
		if g.touch then Config.Touch.DragThreshold else Config.DragThreshold)
	if not g.moved then return end
	local change = point - g.last
	g.last = point
	local at = if view then view.center else browse or pivot
	if not at or change.Magnitude == 0 then return end
	local pitch = if view then Config.TravelDepression else Config.Touch.Depression
	local dx, dz = Rules.panDelta(change.X, change.Y, camera.ViewportSize.Y, distance,
		Config.FieldOfView, pitch, if g.touch then Config.Touch.DragGain else 1)
	local center = Landing.clamp(at + Controller.MoveDirection(1,0)*dx + Controller.MoveDirection(0,1)*dz)
	if view then view.center = center else browse = center end
end

local function endDrag(input: InputObject)
	local g = drag
	if not g or (g.owner ~= input and (g.touch or input.UserInputType ~= Enum.UserInputType.MouseButton1)) then return end
	local point = if g.touch then position(input) else Input:GetMouseLocation() - Gui:GetGuiInset()
	if input.UserInputState == Enum.UserInputState.End then moveDrag(g, point) end
	local confirm = drag == g and not g.moved and not consumed[input]
		and input.UserInputState == Enum.UserInputState.End and not Pointer.overHUD(point)
	releasePan()
	if not confirm then return end
	if g.view then
		Controller.TravelTap:Fire(if g.touch then point else nil)
	elseif g.touch and os.clock()-g.pressed<=.35 then
		Controller.WorldTap:Fire(point)
	end
end

-- Reuse the same movement actions and team orientation as normal movement.
function Controller.SetTravelInput(x: number, z: number, recenter: boolean)
	local view = travel
	if view then view.x, view.z, view.recenter = x, z, recenter end
end

local function panTravel(view: Travel, camera: Camera, dt: number)
	if not canControl() then return end
	if view.recenter then
		if view.center ~= view.entry then
			view.center = view.entry
			nextScan = 0
		end
		return
	end
	if mapHeld or drag then return end
	local x, z = view.x, view.z
	if x == 0 and z == 0 then
		if Input.PreferredInput == Enum.PreferredInput.Touch then return end
		local mouse, size = Input:GetMouseLocation(), camera.ViewportSize
		x, z = Rules.edgePan(mouse.X, mouse.Y, size.X, size.Y, Config.TravelEdge)
		if (x == 0 and z == 0) or Pointer.overHUD(mouse - Gui:GetGuiInset()) then return end
	end
	local step = Rules.travelStep(Config.TravelSpeed, distance, Config.Distance, dt)
	view.center = Landing.clamp(view.center + Controller.MoveDirection(x, z) * step)
end

-- Only the local view of scenery changes. Cast validation and collision stay intact.
function Controller.IgnoreOccluders(excluded: {Instance})
	for part in faded do
		if part.CanQuery and not part:FindFirstAncestor("Towers") and not part:FindFirstAncestor("Bases") then table.insert(excluded, part) end
	end
end

local function restoreParts(visible: {[BasePart]: boolean}?)
	for part, original in faded do
		if visible and visible[part] then continue end
		if part.Parent then part.LocalTransparencyModifier = original end
		faded[part] = nil
	end
end

-- Most fortress roofs, cliffs and tower meshes have CanQuery=false.
-- Cache their bounds by structure once per map rather than changing collision
-- flags or querying the whole scene every time the hero moves.
type Decoration = {part: BasePart, radius: number}
type Structure = {center: Vector3, radius: number, pieces: {Decoration}}
local structures: {Structure} = {}
local rockTops: {[Vector3]: BasePart} = {}
local indexedMap: Instance? = nil
local function indexStructures(map: Instance)
	table.clear(structures)
	table.clear(rockTops)
	-- The grass caps share their rocks' X/Z positions but cannot be raycast.
	local scenery = map:FindFirstChild("ShinobiScenery")
	if scenery then
		for _, part in scenery:GetChildren() do
			if part:IsA("BasePart") and (part.Name == "Ledge" or part.Name:match("^Cap%-?%d")) then
				rockTops[Vector3.new(part.Position.X,0,part.Position.Z)] = part
			end
		end
	end
	for _, name in {"Decorations", "Bases", "Towers"} do
		local folder = map:FindFirstChild(name)
		if not folder then continue end
		for _, building in folder:GetChildren() do
			if not building:IsA("Model") then continue end
			local bounds, size = building:GetBoundingBox()
			local pieces: {Decoration} = {}
			for _, part in building:GetDescendants() do
				if part:IsA("BasePart") and part.Transparency < .95 and part.Name ~= "HumanoidRootPart" then
					table.insert(pieces, {part = part, radius = part.Size.Magnitude * .5})
				end
			end
			table.insert(structures, {center = bounds.Position, radius = size.Magnitude * .5, pieces = pieces})
		end
	end
	indexedMap = map
end

local function cover(visible: {[BasePart]: boolean}, part: BasePart, fade: number)
	visible[part] = true
	if not faded[part] then faded[part] = part.LocalTransparencyModifier end
	part.LocalTransparencyModifier = math.max(fade, faded[part])
end

local function fadeStructures(visible: {[BasePart]: boolean}, position: Vector3, eye: Vector3)
	local segment = eye - position
	if segment.Magnitude < 1 then return end
	local view = CFrame.lookAlong(position, segment)
	local length = segment.Magnitude
	local function near(point: Vector3, radius: number): boolean
		local offset = view:PointToObjectSpace(point)
		return offset.Z < radius and offset.Z > -length-radius
			and offset.X^2 + offset.Y^2 < (radius + 6)^2
	end
	for _, structure in structures do
		if not near(structure.center, structure.radius) then continue end
		for _, piece in structure.pieces do
			local part = piece.part
			if not part.Parent or not near(part.Position, piece.radius) then continue end
			local half = part.Size * .5
			local cf = part.CFrame
			if part.Position.Y + cf:VectorToObjectSpace(Vector3.yAxis):Abs():Dot(half) < position.Y + 1 then continue end
			local relative = view:ToObjectSpace(cf)
			local p = relative.Position
			local extent = relative.RightVector:Abs()*half.X + relative.UpVector:Abs()*half.Y + relative.LookVector:Abs()*half.Z
			if math.abs(p.X) < extent.X+5 and math.abs(p.Y) < extent.Y+5 and p.Z < extent.Z-1 and p.Z > -length-extent.Z then
				cover(visible, part, if piece.radius > 8 then .98 else .93)
			end
		end
	end
end

local function updateOcclusion(camera: Camera, model: Model, position: Vector3)
	local now = os.clock()
	if now < nextScan then return end
	nextScan = now + .08
	local visible: {[BasePart]: boolean} = {}
	local realm = model:GetAttribute("ObitoRealm")
	if realm and not travel then
		-- The room is outside Map. An overhead camera sits above the ceiling
		-- and looks through both near walls. Cut them away for this viewer only.
		local room = workspace:FindFirstChild("Kamui_" .. tostring(realm))
		local floor = if room then room:FindFirstChild("Floor") else nil
		if room and floor and floor:IsA("BasePart") then
			local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
			for _, part in room:GetChildren() do
				if part:IsA("BasePart") and (part.Name == "Ceiling"
					or (part.Name == "Wall" and (part.Position - floor.Position):Dot(look) < 0)) then
					cover(visible, part, 1)
				end
			end
			for _, part in camera:GetPartsObscuringTarget({position}, {model}) do
				if part:IsA("BasePart") and part.Parent == room and part.Name == "Pillar" then cover(visible, part, .85) end
			end
		end
		restoreParts(visible)
		return
	end
	local map = workspace:FindFirstChild("Map")
	if not map then restoreParts(nil); table.clear(structures); table.clear(rockTops); indexedMap = nil; return end
	if indexedMap ~= map and map:GetAttribute("BattlefieldReady") and map:GetAttribute("BattlefieldMode")~="Arena" then indexStructures(map) end
	local side = camera.CFrame.RightVector * 2
	local points = {position, position + Vector3.yAxis*2, position - side, position + side, position - Vector3.yAxis*2}
	for _, part in camera:GetPartsObscuringTarget(points, {model}) do
		if not part:IsA("BasePart") or not part:IsDescendantOf(map) or part.Transparency >= .9 then continue end
		-- Trees and bushes already have a local fade in ForestView.
		if part:GetAttribute("Bush") or part:FindFirstAncestor("ShinobiScenery") and part.Parent and part.Parent:FindFirstChild("Trunk") then continue end
		if part.Position.Y + part.Size.Magnitude/2 < position.Y then continue end
		cover(visible,part,.85)
		if part.Name == "Spur" or part.Name:match("^Outcrop") then
			local top = rockTops[Vector3.new(part.Position.X,0,part.Position.Z)]
			if top and top.Parent then cover(visible,top,.94) end
		end
	end
	fadeStructures(visible,position,camera.CFrame.Position)
	restoreParts(visible)
end

local function restoreCamera()
	local camera = previousCamera
	if camera and camera.Parent then
		camera.CameraType, camera.FieldOfView = previousType, previousFov
	end
	previousCamera = nil
end

local function restore()
	castActor, castDirection, castUntil = nil, nil, 0
	Controller.EndTravel()
	releasePan()
	kamuiEntry = nil
	restoreParts(nil)
	restoreCamera()
	if previousHumanoid and previousHumanoid.Parent then previousHumanoid.AutoRotate = previousAutoRotate end
	previousHumanoid = nil
	if previousListener then Sound:SetListener(table.unpack(previousListener)); previousListener = nil end
	followed, pivot, active = nil, nil, false
	scout = Vector3.zero
	if feedback then feedback.Visible = false end
end

function Controller.SetEnabled(value: boolean)
	enabled = value
	if not value then restore() end
end

local function lookAhead(camera: Camera, horizontal: CFrame): Vector3
	if not (Input:IsKeyDown(Enum.KeyCode.LeftAlt) or Input:IsKeyDown(Enum.KeyCode.RightAlt)) or not Controller.CanAim() then return Vector3.zero end
	local size = camera.ViewportSize
	if size.X <= 0 or size.Y <= 0 then return Vector3.zero end
	local mouse = Input:GetMouseLocation()
	local x = (mouse.X/size.X - .5) / .43
	local z = (mouse.Y/size.Y - Config.HeroScreenY) / .34
	return horizontal:VectorToWorldSpace(Vector3.new(x, 0, z)) * (Config.ScoutRange / math.max(1, math.sqrt(x*x + z*z)))
end

-- Only a confirmed, directed technique gets this brief turn. Merely
-- pointing, browsing the book or cancelling a reticle never calls it.
function Controller.FaceCast(model: Model, direction: Vector3)
	if player.Character ~= model or direction.Magnitude < .001 then return end
	castActor, castDirection, castUntil = model, direction, os.clock() + .15
end

-- Apply facing together with the final world-space movement, including an
-- automatic approach. With no input, leave the last rotation untouched.
function Controller.ResolveMotion(model: Model, humanoid: Humanoid, motion: Vector3, swing: Vector3?): Vector3
	local cast = if model == castActor and os.clock() < castUntil then castDirection else nil
	local direction = cast or swing or motion
	if not swing and not cast and humanoid.WalkSpeed <= 0 then return Vector3.zero end
	if direction.Magnitude > .001 then
		local root = model:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or root.Anchored or humanoid.Sit or humanoid.PlatformStand
			or model:GetAttribute("CombatDisabled") or model:GetAttribute("CombatState") == "Stunned" then return Vector3.zero end
		local facing = direction.Unit
		if root.CFrame.LookVector:Dot(facing) < .999999 then
			root.CFrame = CFrame.lookAlong(root.Position, facing)
		end
		-- Don't keep running sideways or backwards through a cast turn.
		if cast and motion.Magnitude > .001 and facing:Dot(motion.Unit) < .999 then return Vector3.zero end
	end
	return if swing then Vector3.zero else motion
end

local function render(dt: number)
	if not enabled then return end
	frame += 1
	local model = player.Character
	local humanoid = if model then model:FindFirstChildOfClass("Humanoid") else nil
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	local camera = workspace.CurrentCamera
	if camera and player:GetAttribute("InVillage") then
		if followed then restore() end
		local at = Village.Origin
		local p = if root and root:IsA("BasePart") then root.Position - at else Village.Spawn
		if math.abs(p.X) > Village.MaxX + 5 or math.abs(p.Z) > Village.MaxZ + 5 then p = Village.Spawn end
		-- Frame both teams from the street, then follow the visitor along a
		-- side aisle. Keep the southern end visible on the walk back.
		local aspect = camera.ViewportSize.X / math.max(1,camera.ViewportSize.Y)
		local overview = math.clamp((22-math.abs(p.X))/15,0,1)
		local x = math.clamp(p.X*(1-.52*overview),Village.MinX+12,Village.MaxX-12)
		local z = math.clamp(p.Z-6-7*overview,Village.MinZ+9,Village.MaxZ-19)
		local target = at + Vector3.new(x,3,z)
		local depth = math.max(49+17*overview,math.min(88,(55+34*overview)/math.max(.5,aspect)))
		local alpha = 1 - math.exp(-10*dt)
		local focus = if villageFocus then villageFocus:Lerp(target,alpha) else target
		villageDistance = if villageFocus then villageDistance+(depth-villageDistance)*alpha else depth
		villageFocus = focus
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 46
		camera.Focus = CFrame.new(focus)
		camera.CFrame = CFrame.new(focus) * CFrame.Angles(-math.rad(43),0,0) * CFrame.new(0,0,villageDistance)
		return
	end
	villageFocus = nil
	-- The room floor is destroyed on death. Keep the last arena view even
	-- when the dead rig falls below FallenPartsDestroyHeight before respawn.
	if kamuiEntry and model and followed == model and not active and not root and camera then
		camera.Focus = CFrame.new(kamuiEntry)
		return
	end
	if not model or not humanoid or not root or not root:IsA("BasePart") or not camera then
		if followed then restore() end
		return
	end
	if followed ~= model or previousHumanoid ~= humanoid then
		restore()
		followed, previousHumanoid, previousAutoRotate = model, humanoid, humanoid.AutoRotate
		previousListener = {Sound:GetListener()}
		Sound:SetListener(Enum.ListenerType.ObjectPosition, root)
	end
	if previousCamera ~= camera then
		restoreCamera()
		previousCamera, previousType, previousFov = camera, camera.CameraType, camera.FieldOfView
	end
	active = humanoid.Health > 0
	if drag and drag.owner.UserInputState==Enum.UserInputState.Cancel then releasePan() end
	if (drag or mapHeld) and not canPan() then releasePan() end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = Config.FieldOfView
	humanoid.AutoRotate = false
	if focused and not Gui.MenuIsOpen then
		Input.MouseBehavior = Enum.MouseBehavior.Default
		Input.MouseIconEnabled = true
	end

	local horizontal = CFrame.lookAlong(Vector3.zero, Controller.MoveDirection(0,-1))
	local touch = Input.PreferredInput == Enum.PreferredInput.Touch
	local preset = if touch then Config.Touch else Config
	local zoom = if touch then Config.Touch.Distance else desktopZoom
	local rotation = horizontal * CFrame.Angles(-math.rad(preset.Depression), 0, 0)
	local entry = model:GetAttribute("ObitoKamuiEntry")
	if typeof(entry) == "Vector3" then
		kamuiEntry = entry
	elseif active then
		kamuiEntry = nil
	end
	if not active and kamuiEntry then
		Controller.EndTravel()
		distance = zoom
		camera.CFrame = CFrame.new(kamuiEntry - rotation.LookVector*distance) * rotation
		camera.Focus = CFrame.new(kamuiEntry)
		updateOcclusion(camera,model,kamuiEntry)
		if feedback then feedback.Visible = false end
		return
	end
	local view = travel
	if view and active and model:GetAttribute("ObitoDimension") then
		panTravel(view, camera, dt)
		local overview = if touch then Config.Touch.TravelDistance else view.zoom
		distance += (overview - distance) * Rules.alpha(Config.ZoomSpeed,dt)
		rotation = horizontal * CFrame.Angles(-math.rad(Config.TravelDepression), 0, 0)
		camera.CFrame = CFrame.new(view.center - rotation.LookVector*distance) * rotation
		camera.Focus = CFrame.new(view.center)
		updateOcclusion(camera, model, view.center)
		if feedback then feedback.Visible = false end
		return
	elseif view then
		Controller.EndTravel()
	end
	local fox = model:GetAttribute("HeroVisualForm") == "Kurama"
	local large = ((model:GetAttribute("SusanooForm") or 0) :: number) >= 3 or model:GetAttribute("ItachiForm") == 2
	local scale = if fox then Config.KuramaScale elseif large then Config.LargeFormScale else 1
	local anchor = root.Position + Vector3.yAxis * (if fox then 8 elseif large then 3 else 0)
	local center, weight = Ura.camera(model, workspace:GetServerTimeNow())
	if center then anchor = anchor:Lerp(center, weight) end
	local last = pivot
	if not last or (last-anchor).Magnitude > Config.TeleportDistance then
		releasePan()
		pivot, scout, distance, nextScan = anchor, Vector3.zero, zoom*scale, 0
	else
		pivot = last:Lerp(anchor, Rules.alpha(Config.Smoothing,dt))
		distance += (zoom*scale - distance) * Rules.alpha(Config.ZoomSpeed,dt)
		local target = browse
		local offset = if target then target - (pivot :: Vector3) elseif touch or model:GetAttribute("ObitoRealm") then Vector3.zero else lookAhead(camera, horizontal)
		scout = if mapHeld then offset else scout:Lerp(offset, Rules.alpha(if target then Config.Smoothing else Config.ScoutSpeed,dt))
		if scout.Magnitude < .01 then scout = Vector3.zero end
	end
	local lift = Rules.lift(distance, Config.FieldOfView, preset.HeroScreenY)
	local aim = pivot :: Vector3
	if scout ~= Vector3.zero then
		aim = if mapHeld and browse then browse else Landing.clamp(aim + scout)
		scout = aim - (pivot :: Vector3)
	end
	local focus = aim - rotation.UpVector*lift + horizontal:VectorToWorldSpace(humanoid.CameraOffset)
	camera.CFrame = CFrame.new(focus - rotation.LookVector*distance) * rotation
	-- Labels and occluders follow the inspected area. Audio and team sight stay with the hero.
	local subject = if scout == Vector3.zero then root.Position else aim
	camera.Focus = CFrame.new(subject)
	updateOcclusion(camera, model, subject)
	if feedback then
		local valid = player:GetAttribute("AimTargetValid")
		local untilAt = player:GetAttribute("CombatHitUntil")
		local hit = typeof(untilAt)=="number" and untilAt>workspace:GetServerTimeNow()
		feedback.Visible = Input.PreferredInput ~= Enum.PreferredInput.Touch and (hit or valid ~= nil) and Controller.CanAim()
		if feedback.Visible then
			feedback.Position = UDim2.fromOffset(pointerPosition.X + 14, pointerPosition.Y + 15)
			feedback.BackgroundColor3 = if hit then Color3.fromRGB(255,211,101) elseif valid then Color3.fromRGB(90,239,196) else Color3.fromRGB(255,104,98)
		end
	end
end

function Controller.Start()
	if started then return end
	started = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "CombatPointer"; gui.ResetOnSpawn = false; gui.ScreenInsets = Enum.ScreenInsets.None; gui.DisplayOrder = 5
	local dot = Instance.new("Frame")
	dot.Name = "Feedback"; dot.Size = UDim2.fromOffset(7,7); dot.Rotation = 45; dot.Visible = false
	dot.AnchorPoint = Vector2.new(.5,.5); dot.BorderSizePixel = 0; dot.Parent = gui
	local outline = Instance.new("UIStroke"); outline.Thickness = 1.5; outline.Color = Color3.fromRGB(17,25,32); outline.Parent = dot
	gui.Parent = player:WaitForChild("PlayerGui"); feedback = dot
	Input.InputBegan:Connect(beginDrag)
	Input.InputChanged:Connect(function(input:InputObject)
		local g = drag
		if g and (input == g.owner or (not g.touch and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			moveDrag(g, position(input))
		end
	end)
	Input.InputEnded:Connect(endDrag)
	Gui.MenuOpened:Connect(releasePan)
	Overlay.watch(player, releasePan)
	Input:GetPropertyChangedSignal("PreferredInput"):Connect(releasePan)
	Input.WindowFocusReleased:Connect(function() focused = false; releasePan() end)
	Input.WindowFocused:Connect(function() focused = true end)
	player.CharacterRemoving:Connect(restore)
	require(script.Parent.RoundController).Watch(function()
		releasePan()
		restoreParts(nil)
		table.clear(rockTops)
		table.clear(structures)
		indexedMap=nil
	end)
	RunService:BindToRenderStep("CombatTacticalCamera", Enum.RenderPriority.Camera.Value + 1, render)
end

return Controller
