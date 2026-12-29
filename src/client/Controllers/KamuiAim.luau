--!strict
local I18n = require(script.Parent.Parent.Localization)
local HeroViews = require(script.Parent.HeroViews)
local BodyPick = require(script.Parent.AbilityBodyPick)
local NpcViews = require(script.Parent.NpcViews)
-- Travel uses the shared ability selection lifecycle, but the caster and
-- destination are in different spaces. Never cast a ray from the room.
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Landing = require(Shared.Combat.ObitoKamuiLanding)
local Camera = require(script.Parent.CameraController)
local Visibility = require(script.Parent.KamuiVisibility)
local player = Players.LocalPlayer
local Aim = {}
local green, red = Color3.fromRGB(77, 244, 166), Color3.fromRGB(255, 90, 85)
local amber, gold = Color3.fromRGB(255, 147, 52), Color3.fromRGB(255, 221, 141)
-- Draw in the HUD so the room's distance and hillside occlusion never
-- cull either marker. The actual surface coordinates come from Landing.
local function disc(parent: ScreenGui, name: string, color: Color3)
	local circle = Instance.new("Frame")
	circle.Name = name
	circle.AnchorPoint = Vector2.new(.5,.5)
	circle.BackgroundTransparency = .83
	circle.BackgroundColor3 = color
	circle.BorderSizePixel = 0
	circle.Visible = false
	circle.Parent = parent
	Instance.new("UICorner",circle).CornerRadius = UDim.new(.5,0)
	local rim = Instance.new("UIStroke")
	rim.Color, rim.Thickness = color, 2
	rim.Parent = circle
	return circle, rim
end

local function project(circle: Frame, position: Vector3?, diameter: number)
	local cam = workspace.CurrentCamera
	if not position or not cam then circle.Visible = false; return end
	local point, visible = cam:WorldToViewportPoint(position)
	circle.Visible = visible
	if not visible then return end
	local edge = cam:WorldToViewportPoint(position + cam.CFrame.RightVector*diameter)
	local size = math.clamp(edge.X-point.X, 22, 90)
	circle.Position = UDim2.fromOffset(point.X,point.Y)
	circle.Size = UDim2.fromOffset(size,size)
end

local function markers(entry: Vector3)
	local group = Instance.new("ScreenGui")
	group.Name = "LocalKamuiAim"
	group.IgnoreGuiInset = true
	group.DisplayOrder = -1
	group.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local start = disc(group, "Entry", gold)
	local caption = Instance.new("TextLabel")
	caption.AnchorPoint = Vector2.new(.5,1)
	caption.Position = UDim2.new(.5,0,0,-5)
	caption.Size, caption.BackgroundTransparency = UDim2.fromOffset(50,19), .12
	caption.BackgroundColor3 = Color3.fromRGB(24,31,44)
	caption.TextColor3, caption.Font, caption.TextSize = gold, Enum.Font.GothamBold, 12
	I18n.set(caption, "Вход")
	caption.Parent = start
	Instance.new("UICorner",caption).CornerRadius = UDim.new(0,5)
	local cursor, rim = disc(group, "Landing", green)
	local swirl = Instance.new("Frame")
	swirl.Name, swirl.Size, swirl.BackgroundTransparency = "Strike", UDim2.fromScale(1,1), 1
	swirl.Parent = cursor
	for i=1,26 do
		local angle = i*.32
		local radius = 3 + 2.6*i
		local stroke = Instance.new("Frame")
		stroke.AnchorPoint = Vector2.new(.5,.5)
		stroke.Position = UDim2.fromScale(.5+math.cos(angle)*radius/176,.5+math.sin(angle)*radius/176)
		stroke.Size = UDim2.fromScale(.05,(5+.33*radius)/176)
		stroke.BackgroundColor3, stroke.BorderSizePixel = amber, 0
		stroke.Rotation = math.deg(angle) - 12
		stroke.Parent = swirl
	end
	local outline = Instance.new("Highlight")
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.OutlineColor, outline.FillColor, outline.FillTransparency = amber, amber, .85
	outline.Enabled = false
	outline.Parent = workspace
	group.Parent = player:FindFirstChildOfClass("PlayerGui")
	return {group=group, start=start, entry=entry-Vector3.yAxis*2.85, cursor=cursor, rim=rim, swirl=swirl, outline=outline}
end

local params = RaycastParams.new()
local view: typeof(markers(Vector3.zero))? = nil
local lastVictim: Model? = nil
function Aim.begin(): boolean
	local model = player.Character
	local entry = if model then model:GetAttribute("ObitoKamuiEntry") else nil
	if not model or not model:GetAttribute("ObitoDimension") or typeof(entry) ~= "Vector3" then return false end
	if not view then
		Camera.BeginTravel(entry)
		player:SetAttribute("KamuiAiming",true)
		view = markers(entry)
	end
	return true
end

function Aim.clear()
	if view then
		view.group:Destroy()
		view.outline:Destroy()
		params.IncludeInstances, params.ExcludeInstances = {}, {}
		view, lastVictim = nil, nil
		player:SetAttribute("KamuiAiming",nil)
		Camera.EndTravel()
	end
end

function Aim.evaluate(point: Vector2?, confirm: boolean): (any,string?,Vector3?)
	local own = player.Character
	local map = workspace:FindFirstChild("Map")
	local ray = Camera.GetAimRay(point)
	if not view or not own or not map or not ray or not Camera.IsTraveling() or not own:GetAttribute("ObitoDimension") then
		return nil, "Выход из Камуи недоступен", nil
	end
	-- An invisible rig must not intercept a terrain click or reveal its presence.
	local include: {Instance} = {map}
	local bodies: {Model} = {}
	local hidden: {Instance} = {}
	local excluded: {Instance} = {}
	Camera.IgnoreOccluders(excluded)
	local ground = map:FindFirstChild("Ground")
	local guards = if ground then ground:FindFirstChild("BaseBoundaries") else nil
	if guards then table.insert(excluded,guards) end
	for _,model in HeroViews.models() do
		if model and model ~= own then
			local visible = Visibility.presentation(model) < 1
			table.insert(if visible then include else hidden,model)
			if visible and model:GetAttribute("CombatBodyRadius") then table.insert(bodies,model) end
		end
	end
	params.IncludeInstances, params.ExcludeInstances = include, excluded
	local hit = BodyPick.resolve(ray,workspace:Raycast(ray.Origin,ray.Direction*500,params),bodies)
	if not hit then
		local arena = if ground then ground:FindFirstChild("Arena") else nil
		if arena and arena:IsA("BasePart") and ray.Direction.Y < -.001 then
			local t = (arena.Position.Y + arena.Size.Y/2 - ray.Origin.Y) / ray.Direction.Y
			return nil, "За пределами арены", ray.Origin + ray.Direction*t
		end
		return nil, "Укажите место на арене", nil
	end
	local actor: Model? = nil
	for index=2,#include do
		if hit.Instance:IsDescendantOf(include[index]) then actor = include[index] :: Model; break end
	end
	local victim = if actor and actor:GetAttribute("TeamId") ~= own:GetAttribute("TeamId") then actor else nil
	-- A tap chooses its own destination, independent of the camera-centre preview.
	if confirm and not point and lastVictim and victim ~= lastVictim then return nil, "Цель сместилась. Выберите выход ещё раз", hit.Position end
	if victim and not Visibility.selectable(victim,confirm) then return nil, "Враг недоступен для удара", hit.Position end
	local raw = if actor then actor:GetPivot().Position else hit.Position
	local center = Landing.resolve(own,raw,victim,hidden)
	if not center then return nil, "Здесь нельзя выйти из Камуи", hit.Position end
	return victim or raw, nil, center - Vector3.yAxis*3.35
end

function Aim.preview(point: Vector2?): string?
	local v = view
	if not v then return "Выход недоступен" end
	local target, reason, position
	if Camera.CanAim() then target, reason, position = Aim.evaluate(point,false) end
	local victim = if typeof(target) == "Instance" then target :: Model else nil
	lastVictim = victim
	v.outline.Adornee = if victim then NpcViews.get(victim) else nil
	v.outline.Enabled = victim ~= nil
	project(v.start, v.entry, 4.6)
	project(v.cursor, position, 6)
	if position then
		local color = if reason then red elseif victim then amber else green
		v.cursor.BackgroundColor3, v.rim.Color = color, color
		v.swirl.Visible = victim ~= nil
		if victim then v.swirl.Rotation = os.clock()*155 % 360 end
	end
	return reason
end

function Aim.hint(reason: string?): string
	if Input.PreferredInput == Enum.PreferredInput.Touch then
		return (reason or "Коснитесь земли или врага").."\nОбзор — свайп, стик или миникарта"
	end
	local action = reason or (if lastVictim then "ЛКМ — выход с ударом" else "ЛКМ — выход")
	return action.."  ·  ПКМ / E — отмена\nWASD, ЛКМ, миникарта — обзор  ·  Пробел — к входу"
end

return Aim
