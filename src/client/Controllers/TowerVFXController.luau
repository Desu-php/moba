--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config.TowerConfig)
local CameraRules = require(ReplicatedStorage.Shared.Combat.CombatCameraRules)
local Visibility = require(script.Parent.KamuiVisibility)
local Rounds = require(script.Parent.RoundController)
local Ink = require(script.Parent.AimGuide)

type Effect = {
	object: Part, target: BasePart?, origin: Vector3, destination: Vector3,
	endsAt: number, duration: number, size: number, ruin: boolean,
}
local Controller = {}
local started = false
local effects: {Effect} = {}
local spare: {Part} = {}
local occupied = Color3.fromRGB(90,227,145)
local function remove(index: number)
	local part = effects[index].object
	part.Parent = nil
	table.insert(spare,part)
	table.remove(effects,index)
end
local function sphere(): Part
	local recycled = table.remove(spare)
	if recycled then return recycled end
	local object = Instance.new("Part")
	object.Shape = Enum.PartType.Ball
	object.Anchored = true
	object.CanCollide, object.CanQuery, object.CanTouch, object.CastShadow = false,false,false,false
	object.Material = Enum.Material.Neon
	return object
end
local function animate(now: number)
	for i=#effects,1,-1 do
		local v = effects[i]
		if now >= v.endsAt then remove(i); continue end
		local body = v.target
		local actor = if body then body.Parent else nil
		if body and actor and actor:IsA("Model") and not actor:GetAttribute("ZabuzaHidden")
			and not Visibility.hidden(actor) then v.destination=body.Position end
		local t = math.clamp(1-(v.endsAt-now)/v.duration,0,1)
		v.object.Position = v.origin:Lerp(v.destination,t)
		v.object.Size = Vector3.one * (if v.ruin then 3+9*t else v.size*(1-.45*t))
		v.object.Transparency = if v.ruin then t else t*t*t
	end
end
function Controller.GetActiveCount(): number return #effects end
function Controller.Start()
	if started then return end
	started = true
	local rings = Ink.new("TowerRanges")
	Rounds.Watch(function()
		for i=#effects,1,-1 do remove(i) end
		rings.hide()
	end)
	task.spawn(function()
		local state = ReplicatedStorage:WaitForChild("SurvivalState",30)
		if not state then return end
		local event = state:WaitForChild("TowerEvent") :: RemoteEvent
		local folder = Instance.new("Folder")
		folder.Name = "LocalTowerVFX"
		folder.Parent = workspace
		event.OnClientEvent:Connect(function(kind: string, _model: Model, origin: Vector3, destination: Vector3,
			teamId: string, _lane: string, roundId: number, target: Model?, impactAt: number?, stacks: number?)
			if not Rounds.Accepts(roundId) or not CameraRules.crosses(CameraRules.view(workspace.CurrentCamera),origin,destination,12) then return end
			if not Visibility.visibleAt(origin) and not Visibility.visibleAt(destination) then return end
			if target and Visibility.hidden(target) then return end
			local now = workspace:GetServerTimeNow()
			if impactAt and impactAt <= now then return end
			while #effects >= Config.Visual.MaxEffects do remove(1) end
			local team = state:FindFirstChild(teamId)
			local color = if team then team:GetAttribute("Color") :: Color3 else Color3.new(1,1,1)
			local ruin = kind == "Destroyed"
			local duration = if ruin then Config.Visual.RuinFlashLifetime elseif impactAt then Config.Flight else Config.Visual.ProjectileDuration
			local body = if target then target:FindFirstChild("HumanoidRootPart") else nil
			local heat = (stacks or 0)/(#Config.HeroRamp.Multipliers-1)
			local object = sphere()
			object.Name = "Tower"..kind
			object.Position = origin
			object.Size = Vector3.one * (if ruin then 3 else .85 + heat*.65)
			object.Color = color:Lerp(Ink.blocked,heat*.85)
			object.Transparency = 0
			object.Parent = folder
			table.insert(effects,{object=object, target=if body and body:IsA("BasePart") then body else nil,
				origin=origin, destination=destination, endsAt=impactAt or now+duration, duration=duration, size=object.Size.X, ruin=ruin})
		end)
		local nextRing = 0
		RunService.PreRender:Connect(function()
			local now = workspace:GetServerTimeNow()
			animate(now)
			local map = workspace:FindFirstChild("Map")
			local towers = if map then map:FindFirstChild("Towers") else nil
			if not towers or state:GetAttribute("Phase") ~= "InProgress" then rings.hide(); return end
			local view = CameraRules.view(workspace.CurrentCamera)
			local actor = player.Character
			local root = if actor then actor:FindFirstChild("HumanoidRootPart") else nil
			local team = player:GetAttribute("TeamId")
			local draw = now >= nextRing
			if draw then nextRing=now+Config.UpdateInterval; rings.begin() end
			for _,model in towers:GetChildren() do
				if not model:IsA("Model") or not model:GetAttribute("ManagedTower") or model:GetAttribute("IsDestroyed") then continue end
				local base = model.PrimaryPart
				local range = if draw then (model:GetAttribute("AttackRange") or Config.Range) :: number else 0
				if draw and root and root:IsA("BasePart") and base and team and team ~= model:GetAttribute("TeamId")
					and not player:GetAttribute("Spectating") and (root.Position-base.Position).Magnitude <= range+15
					and CameraRules.intersects(view,base.Position,range) then
					local focus = model:GetAttribute("TowerFocus")
					local aimed = focus == player.UserId
					local shade = if aimed then Ink.blocked elseif focus ~= nil then occupied else Ink.gold
					local floor = base.Position-Vector3.yAxis*(base.Size.Y*.5-.32)
					rings.disc(floor,range,shade,if aimed then .93 else .98,not aimed)
				end
				local crystal = model:FindFirstChild("Crystal")
				if not crystal or not crystal:IsA("BasePart") or not CameraRules.intersects(view,crystal.Position,20) then continue end
				local light = crystal:FindFirstChildOfClass("PointLight")
				local charging = model:GetAttribute("TowerState") == "Charging"
				local chargeEnd = (model:GetAttribute("ChargeEndsAt") or 0) :: number
				local progress = if charging then math.clamp(1-(chargeEnd-now)/Config.Windup,0,1) else 0
				local scale = ((model:GetAttribute("CrystalSize") or 2.6) :: number)+progress*1.5
				if math.abs(crystal.Size.X-scale)>.001 then crystal.Size=Vector3.one*scale end
				if light and math.abs(light.Brightness-(.8+progress*5))>.001 then light.Brightness=.8+progress*5 end
			end
			if draw then rings.finish() end
		end)
	end)
end
return Controller
