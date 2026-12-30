--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config.TowerConfig)
local CameraRules = require(ReplicatedStorage.Shared.Combat.CombatCameraRules)
local Visibility = require(script.Parent.KamuiVisibility)
local Rounds = require(script.Parent.RoundController)
local Ink = require(script.Parent.AimGuide)

local Core = require(script.Parent.Fx.Core)
local Bolt = require(script.Parent.Fx.TowerBolt)
type Effect = {owner: Folder, tower: Model, at: number, endsAt: number}
local Controller = {}
local started = false
local effects: {Effect} = {}
local spare: {Folder} = {}
local occupied = Color3.fromRGB(90,227,145)
local function remove(index: number)
	local owner = assert(table.remove(effects,index)).owner
	Core.cancel(owner)
	owner.Parent = nil
	table.insert(spare,owner)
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
		event.OnClientEvent:Connect(function(kind: string, model: Model, origin: Vector3, destination: Vector3,
			teamId: string, _lane: string, roundId: number, target: Model?, launchedAt: number?, speed: number?)
			if not Rounds.Accepts(roundId) then return end
			if kind=="Impact" or kind=="Miss" or kind=="Destroyed" then
				for i=#effects,1,-1 do
					local effect = effects[i]
					if effect.tower==model and (kind=="Destroyed" or effect.at==launchedAt) then remove(i) end
				end
				if kind=="Miss" then return end
			end
			if not CameraRules.crosses(CameraRules.view(workspace.CurrentCamera),origin,destination,12) then return end
			if not Visibility.visibleAt(origin) and not Visibility.visibleAt(destination) then return end
			if target and Visibility.hidden(target) then return end
			local body = if target then target:FindFirstChild("HumanoidRootPart") else nil
			local at = if kind=="Shot" and launchedAt then launchedAt else workspace:GetServerTimeNow()
			while #effects >= Config.Visual.MaxEffects do remove(1) end
			local owner = table.remove(spare) or Instance.new("Folder")
			owner.Name,owner.Parent = kind,folder
			local endsAt = Bolt.play(owner,kind,model,at,origin,destination,teamId,
				if body and body:IsA("BasePart") then body else nil,speed or 0)
			table.insert(effects,{owner=owner,tower=model,at=at,endsAt=endsAt})
		end)
		local nextRing = 0
		RunService.PreRender:Connect(function()
			local now = workspace:GetServerTimeNow()
			for i=#effects,1,-1 do
				if not effects[i].owner.Parent or now >= effects[i].endsAt then remove(i) end
			end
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
					if aimed then
						local at = Vector3.new(root.Position.X,floor.Y+.05,root.Position.Z)
						rings.disc(at,2.4,shade,.85)
						local delta = at-floor
						if delta.Magnitude>4 then rings.tip(at-delta.Unit*2.6,delta.Unit,1.65,shade) end
					end
				end
				local crystal = model:FindFirstChild("Crystal")
				if not crystal or not crystal:IsA("BasePart") or not CameraRules.intersects(view,crystal.Position,20) then continue end
				local light = crystal:FindFirstChildOfClass("PointLight")
				local charging = model:GetAttribute("TowerState") == "Charging"
				local chargeEnd = (model:GetAttribute("ChargeEndsAt") or 0) :: number
				local progress = if charging then math.clamp(1-(chargeEnd-now)/Config.Windup,0,1) else 0
				local scale = ((model:GetAttribute("CrystalSize") or 2.6) :: number)*Bolt.charge(progress)
				if math.abs(crystal.Size.X-scale)>.001 then crystal.Size=Vector3.one*scale end
				if light and math.abs(light.Brightness-(.8+progress*5))>.001 then light.Brightness=.8+progress*5 end
			end
			if draw then rings.finish() end
		end)
	end)
end
return Controller
