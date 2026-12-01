--!strict
local Physics = game:GetService("PhysicsService")
local Map = require(game.ReplicatedStorage.Shared.Config.MapConfig)
local Room = require(script.Parent.ObitoKamuiRoom)
local Appearance = require(script.Parent.ObitoAppearance)
local Damage = require(script.Parent.DamageService)
local Fighters = require(script.Parent.FighterStateService)
local Collision = require(script.Parent.SummonCollision)
local Phase = {}
local ghostGroup = "ObitoIntangible"
local floorGroup = "ObitoWalkSurface"

local function prepareFloor(): boolean
	local arena = workspace:FindFirstChild("Map")
	local ground = if arena then arena:FindFirstChild("Ground") else nil
	local floor = if ground then ground:FindFirstChild("Arena") else nil
	if not floor or not floor:IsA("BasePart") then return false end
	if floor:FindFirstChild(floorGroup) then return true end
	Collision.Initialize()
	for _, name in {floorGroup,ghostGroup} do
		if not Physics:IsCollisionGroupRegistered(name) then Physics:RegisterCollisionGroup(name) end
	end
	for _, group in Physics:GetRegisteredCollisionGroups() do
		Physics:CollisionGroupSetCollidable(ghostGroup,group.name,group.name==floorGroup)
		Physics:CollisionGroupSetCollidable(floorGroup,group.name,group.name==ghostGroup)
	end
	-- An isolated floor keeps gravity and the original arena collision matrix intact.
	local support=Instance.new("Part")
	support.Name=floorGroup
	support.Anchored=true
	support.CanTouch=false
	support.CastShadow=false
	support.Transparency=1
	support.Size=floor.Size
	support.CFrame=floor.CFrame
	support.CollisionGroup=floorGroup
	support.Parent=floor
	return true
end

function Phase.begin(model: Model): {finish: (boolean)->(), step: ()->()}?
	local hp = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not hp or not root or not root:IsA("BasePart") or not prepareFloor() then return nil end
	local entry = model:GetPivot()
	local spawn, release = Room.acquire(model)
	local body = Instance.new("Model")
	body.Name = model.Name .. "_KamuiBody"
	body:SetAttribute("ObitoPhysicalBody",true)
	body:SetAttribute("ObitoRealm",Room.id(model))
	for _, key in {"HeroId","RoundId","TeamId","EntityKind","LifeId"} do body:SetAttribute(key,model:GetAttribute(key)) end
	local hitbox = Instance.new("Part")
	hitbox.Name = "HumanoidRootPart"
	hitbox.Size = Vector3.new(3.2,5,2.4)
	hitbox.CFrame = spawn
	hitbox.Anchored = true
	hitbox.Transparency = 1
	hitbox.Parent = body
	body.PrimaryPart = hitbox
	local health = Instance.new("Humanoid")
	health.RequiresNeck = false
	health.BreakJointsOnDeath = false
	health.DisplayName = hp.DisplayName
	health.MaxHealth = hp.MaxHealth
	health.Health = hp.Health
	health.Parent = body
	Appearance.Apply(body)
	body.Parent = workspace
	Damage.BindObitoBody(body,model)
	Fighters.GetOrCreate(body)
	body:AddTag("ObitoPhysicalBody")
	local saved: {[BasePart]: {group: string, touch: boolean}} = {}
	local function intangible(item: Instance)
		if not item:IsA("BasePart") or saved[item] then return end
		saved[item] = {group=item.CollisionGroup,touch=item.CanTouch}
		item.CollisionGroup = ghostGroup
		item.CanTouch = false
	end
	for _,item in model:GetDescendants() do intangible(item) end
	local added = model.DescendantAdded:Connect(intangible)
	local sync = hp.HealthChanged:Connect(function(value)
		health.MaxHealth = hp.MaxHealth
		health.Health = value
	end)
	model:SetAttribute("ObitoPhase",true)
	local done = false
	local function finish(relocate: boolean)
		if done then return end
		done = true
		added:Disconnect()
		sync:Disconnect()
		Damage.BindObitoBody(body,nil)
		Fighters.Remove(body)
		body:Destroy()
		release()
		if relocate and model.Parent and hp.Health>0 then
			local pivot = model:GetPivot()
			local free = Room.landing(model,pivot.Position,nil) or Room.landing(model,entry.Position,nil)
			model:PivotTo(if free then CFrame.new(free)*pivot.Rotation else entry)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		for part,state in saved do
			if part.Parent then part.CollisionGroup=state.group;part.CanTouch=state.touch end
		end
		model:SetAttribute("ObitoPhase",nil)
	end
	local function step()
		local p = root.Position
		local x = math.clamp(p.X,Map.Origin.X-Map.GroundSize.X/2+2,Map.Origin.X+Map.GroundSize.X/2-2)
		local z = math.clamp(p.Z,Map.Origin.Z-Map.GroundSize.Z/2+2,Map.Origin.Z+Map.GroundSize.Z/2-2)
		if x~=p.X or z~=p.Z or p.Y<Map.Origin.Y-1 then
			model:PivotTo(CFrame.new(x,math.max(p.Y,Map.Origin.Y+4),z)*root.CFrame.Rotation)
			root.AssemblyLinearVelocity=Vector3.zero
		end
	end
	return {finish=finish,step=step}
end
return Phase
