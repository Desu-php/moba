--!strict
-- Only solid gameplay surfaces live on the server. All cliffs, water and
-- paving are client scenery and cannot become a landing or a target.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Plan = require(Shared.Game.ValleyPlan)
local Landing = require(Shared.Combat.ObitoKamuiLanding)
local Grid = require(script.Parent.UnitGrid)
local Scenery = require(script.Parent.MapScenery)
local Ground = {}
local active: BasePart? = nil

-- Camera rays already exclude Ground.BaseBoundaries. The same walls stay
-- solid for physics, swept movement, AI navigation and line of sight.
local function fence(parent: Folder, a: Vector3, b: Vector3, outward: Vector3)
	local span = b-a
	local wall = Instance.new("Part")
	wall.Name = "ValleyBoundary"
	wall.Size = Vector3.new(6,112,span.Magnitude+.08)
	wall.CFrame = CFrame.lookAlong((a+b)*.5 + outward*3 + Vector3.yAxis*48,span)
	wall.Anchored = true
	wall.CanTouch = false
	wall.Transparency = 1
	wall.CastShadow = false
	wall.Parent = parent
end

-- Check unswept ground selections before they consume resources. Other
-- battlefields and the separate Kamui room keep their own surface rules.
function Ground.allows(actor: Model, point: Vector3, margin: number): boolean
	local floor = active
	if not floor or actor:GetAttribute("ObitoRealm") then return true end
	local p = point-floor.Position
	return Plan.contains(p.X,p.Z,margin) and not Plan.inCover(p.X,p.Z,margin)
end

-- Secondary guard for direct PivotTo, airborne impulses and anchored
-- spawns. Reuse the spatial index's position pass, with no new event loop.
local function recover(model: Model, root: BasePart)
	local floor = active
	-- The village can still have visitors while the match is running.
	if not floor or model:GetAttribute("CombatDisabled") or root.CollisionGroup == "VillageVisitors" then return end
	local origin = floor.Position
	local p = root.Position-origin
	if p.Y >= -1 and Plan.contains(p.X,p.Z)
		and (p.Y >= 1+Plan.CoverHeight or not Plan.inCover(p.X,p.Z,0)) then return end
	local kind = model:GetAttribute("EntityKind")
	if kind ~= "Hero" and kind ~= "Summon" and kind ~= "Minion" then return end
	if model:GetAttribute("ObitoRealm") or model:GetAttribute("KakashiDimension")
		or model:GetAttribute("ObitoPhase") or not (p.Magnitude < math.huge) then return end
	local margin = math.clamp(math.max(root.Size.X,root.Size.Z)*.5+.5,2,8)
	local x,z = Plan.clamp(p.X,p.Z,margin)
	local landing = Landing.findFree(model, origin+Vector3.new(x,0,z), nil)
	if not landing then return end
	local destination = Vector3.new(landing.X,math.max(landing.Y,root.Position.Y),landing.Z)
	model:PivotTo(model:GetPivot() + (destination-root.Position))
	root.AssemblyLinearVelocity = Vector3.zero
end

function Ground.Suspend()
	active = nil
	Grid.setBoundary(nil)
end

function Ground.Resume(ground: Folder)
	active = ground:FindFirstChild("Arena") :: BasePart
	Grid.setBoundary(recover)
end

function Ground.Build(ground: Folder)
	local floor = ground:FindFirstChild("Arena") :: Part
	floor.Size = Vector3.new(Plan.Width,2,Plan.Depth)
	floor.Color = Color3.fromRGB(139,124,94)
	floor.Material = Enum.Material.Ground
	local origin = floor.Position
	local guards = Instance.new("Folder")
	guards.Name = "BaseBoundaries"
	for _, side in {-1,1} do
		for i = 2, #Plan.Edge do
			local p,q = Plan.Edge[i-1],Plan.Edge[i]
			local a = origin+Vector3.new(p[1],0,side*p[2])
			local b = origin+Vector3.new(q[1],0,side*q[2])
			-- Offset along the normal so the inner face, including the
			-- sloping shoulders, coincides with the playable polygon.
			fence(guards,a,b,(b-a).Unit:Cross(Vector3.yAxis)*side)
		end
		local middle = origin + Vector3.xAxis*(side*Plan.Width/2)
		local depth = Vector3.zAxis*(Plan.Depth/2)
		fence(guards,middle-depth,middle+depth,Vector3.xAxis*side)
	end
	guards.Parent = ground
	for i, p in Plan.Covers do
		local stone = Instance.new("Part")
		stone.Name = "ValleyCover"..i
		stone.Shape = Enum.PartType.Cylinder
		stone.Size = Vector3.new(Plan.CoverHeight,p[3]*2,p[3]*2)
		stone.CFrame = CFrame.new(origin+Vector3.new(p[1],1+Plan.CoverHeight/2,p[2])) * CFrame.Angles(0,0,math.pi/2)
		stone.Material = Enum.Material.Slate
		stone.Color = Color3.fromRGB(103,105,97)
		stone.Anchored,stone.CanTouch = true,false
		stone.Parent = ground
	end
	Scenery.Valley(assert(ground.Parent))
	Ground.Resume(ground)
	floor.Destroying:Once(function()
		if active == floor then Ground.Suspend() end
	end)
end

return Ground
