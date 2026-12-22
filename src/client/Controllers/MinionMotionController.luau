--!strict
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Poses = require(Shared.Combat.MinionPoses)
local Hero = require(Shared.Combat.HeroPoses)
local Lane = require(Shared.Game.LaneRules)
local Config = require(Shared.Config.MinionConfig)
local CameraRules = require(Shared.Combat.CombatCameraRules)
local Reaction = require(Shared.Combat.HitReaction)
local Appearance = require(script.Parent.MinionAppearance)
local Projectile = require(script.Parent.MinionProjectile)
local Views = require(script.Parent.NpcViews)
local Visibility = require(script.Parent.KamuiVisibility)
local GuyMotion = require(script.Parent.GuyMotion)
local Stream = require(script.Parent.NpcMotion)

type Rig = {
	root: BasePart, hp: Humanoid, key: string, ranged: boolean, organic: boolean,
	visual: Model?, hand: BasePart?, simple: boolean, thrown: boolean,
	step: number, speed: number, yaw: number, lastAt: number, nextAt: number, deathAt: number?,
	frames: {[string]: CFrame},
}
local Motion = {}
local rigs: {[Model]: Rig} = {}
local connection: RBXScriptConnection? = nil
local observed: Instance? = nil
local added: RBXScriptConnection? = nil
local nextScan = 0
local flat = Vector3.new(1,0,1)

local function release(model: Model, rig: Rig)
	if not rig.visual then return end
	Projectile.reset(rig.visual)
	Views.returnLane(model)
	rig.visual, rig.hand, rig.thrown = nil, nil, false
	rig.lastAt, rig.speed, rig.yaw = 0, 0, 0
	table.clear(rig.frames)
end

local function scan()
	local npcs = workspace:FindFirstChild("NPCs")
	local folder = if npcs then npcs:FindFirstChild("SurvivalMinions") else nil
	if observed ~= folder then
		if added then added:Disconnect(); added = nil end
		observed = folder
		if folder then added = folder.ChildAdded:Connect(function() nextScan = 0 end) end
	end
	if not folder then return end
	for _,m in folder:GetChildren() do
		if not m:IsA("Model") or rigs[m] then continue end
		local kind, visual = m:GetAttribute("MinionType"), m:GetAttribute("MinionVisual")
		if (kind~="Ranged" and kind~="Melee") or typeof(visual)~="string" then continue end
		local root = m:FindFirstChild("HumanoidRootPart")
		local hp = m:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not hp then continue end
		rigs[m] = {root=root, hp=hp, key=visual..kind, ranged=kind=="Ranged", organic=visual=="WhiteZetsu",
			visual=nil, hand=nil, simple=true, thrown=false, step=math.random()*math.pi*2/13,
			speed=0, yaw=0, lastAt=0, nextAt=0, deathAt=nil, frames={}}
	end
end

local function animate(model: Model, rig: Rig, visual: Model, now: number, distance: number)
	local root = rig.root
	local dt = math.clamp(now-rig.lastAt,0,.1)
	local first = rig.lastAt==0
	rig.lastAt = now
	local speed = (root.AssemblyLinearVelocity*flat).Magnitude
	rig.speed += (speed-rig.speed)*(if first then 1 else 1-math.exp(-24*dt))
	local kind = if rig.ranged then "Ranged" else "Melee"
	local at = model:GetAttribute("MinionAttackAt")
	local contact = if typeof(at)=="number" then at else nil
	local delay = (model:GetAttribute("MinionAttackDelay") or Config.Types[kind].AttackCooldown) :: number
	local dead = rig.hp.Health<=0 or model:GetAttribute("AIState")=="Dead"
	local state, phase, strike, flight = Poses.state(dead,model:GetAttribute("CombatState")=="Stunned",
		model:GetAttribute("CombatDisabled")==true,rig.speed,now,contact,Lane.windup(kind,delay),delay,
		if rig.ranged then Config.ProjectileDuration else 0)
	rig.nextAt = now + Poses.interval(distance,true,state=="Attack")
	local aim: Vector3? = nil
	local yaw, pitch = 0, 0
	local pose: Hero.Pose
	if state=="Attack" or (state=="Idle" and model:GetAttribute("AIState")=="Attacking" and not model:GetAttribute("CombatDisabled")) then
		-- Aim packets may be lost. A confirmed swing still animates on time.
		local offset,flags = Stream.sample(model)
		if flags==2 and offset.Magnitude>.01 then
			aim = root.Position + offset
			local delta = root.CFrame:VectorToObjectSpace(offset)
			local range = (delta*flat).Magnitude
			if range>.01 then yaw = math.atan2(-delta.X,-delta.Z) end
			pitch = math.clamp(math.atan2(delta.Y-.6, math.max(.1,range)), -.6,.6)
		end
	end
	if state=="Attack" then
		local backhand = model:GetAttribute("MinionBackhand")==true
		local style = if rig.ranged then "GuardThrow" elseif backhand then "GuardBackhand" else "GuardSlash"
		pose = assert((Hero.melee(style,1,phase,strike)))
		local weight = math.min(1, phase/strike, (1-phase)/(1-strike)*2)
		pose.Neck[1] += pitch*weight*.55
		pose.RightShoulder[1] += pitch*weight
	elseif state=="Dead" then
		local died = model:GetAttribute("MinionDiedAt")
		rig.deathAt = if typeof(died)=="number" then died else rig.deathAt or now
		pose = Poses.fall((now-(rig.deathAt :: number))/Poses.DeathDuration)
	else
		if state=="Run" then rig.step += dt*math.min(rig.speed,24)/12 end
		pose = Hero.sample(state, if state=="Run" then rig.step else now, 0)
		if aim then pose.Neck[1] += pitch*.55 end
	end
	local alpha = if first then 1 else Poses.blend(dt,phase,strike)
	local turn = yaw-rig.yaw
	rig.yaw += math.atan2(math.sin(turn),math.cos(turn))*(if first then 1 else 1-math.exp(-24*dt))
	-- The root follows the physical body exactly. Only orientation and local
	-- joint transforms ease across state changes, never the combat position.
	local anchor = visual.PrimaryPart :: BasePart
	anchor.CFrame = root.CFrame*CFrame.Angles(0,rig.yaw,0)
	local linked = GuyMotion.victim(model,now)
	for _,entry in Views.joints(visual) do
		local key = entry.key
		local a = pose[key]
		local target = if a then CFrame.Angles(a[1],a[2],a[3]) else CFrame.identity
		if key=="Root" and a and a[4] then target = CFrame.new(0,a[4],0)*target end
		local frame = if alpha>=1 then target else (rig.frames[key] or CFrame.identity):Lerp(target,alpha)
		rig.frames[key] = frame
		if key=="Root" and linked then frame = linked*frame end
		if key=="Root" or key=="Neck" or key=="LeftShoulder" or key=="RightShoulder" then
			frame *= Reaction.Offset(model,key,now)
		end
		entry.joint.Transform = frame
	end
	if rig.ranged then
		local thrown = state=="Attack" and phase>=strike and phase<.88
		if thrown ~= rig.thrown then
			Appearance.weapon(visual,thrown)
			rig.thrown = thrown
		end
		if thrown and aim and contact and now<contact and rig.hand then
			Projectile.fly(visual,rig.hand.Position,aim,contact,now,flight,rig.organic)
		else
			Projectile.reset(visual)
		end
	end
end

function Motion.Stop()
	if connection then connection:Disconnect(); connection = nil end
	if added then added:Disconnect(); added = nil end
	observed = nil
	for model,rig in rigs do release(model,rig) end
	table.clear(rigs)
	nextScan = 0
end

function Motion.Start()
	if connection then return end
	local previous: CameraRules.View? = nil
	connection = RunService.PreSimulation:Connect(function()
		debug.profilebegin("NPC.MinionPose")
		local now = workspace:GetServerTimeNow()
		if now>=nextScan then nextScan = now+.5; scan() end
		local camera = workspace.CurrentCamera
		local view = CameraRules.view(camera)
		local last = previous
		local moved = view and (not last or (view.frame.Position-last.frame.Position).Magnitude>10
			or view.x~=last.x or view.y~=last.y or view.frame.LookVector:Dot(last.frame.LookVector)<.995)
		if moved then previous = view end
		local origin = if camera then camera.Focus.Position else nil
		local budget = 3
		for model,rig in rigs do
			if model.Parent~=observed or not observed or rig.root.Parent~=model or rig.hp.Parent~=model then
				release(model,rig); rigs[model]=nil; continue
			end
			if now<rig.nextAt and not moved then continue end
			local position = rig.root.Position
			if not view or not CameraRules.intersects(view,position,if rig.visual then 18 else 10) then
				release(model,rig)
				rig.nextAt = now + Poses.interval(0,false,false)
				continue
			end
			if Visibility.presentation(model)>=1 then
				release(model,rig)
				rig.nextAt = now+.1
				continue
			end
			local visual = rig.visual
			if not visual then
				if budget==0 then continue end
				budget -= 1
				visual = Appearance.apply(model,rig.key,rig.root.CFrame,rig.organic,rig.ranged)
				if not visual then rig.nextAt=now+.1; continue end
				rig.visual = visual
				rig.hand = visual:FindFirstChild("RightHand") :: BasePart
				rig.simple = not (visual:FindFirstChild("MinionCosmetics") :: Folder):GetAttribute("Detailed")
			elseif rig.simple and budget>0 and Appearance.upgrade(visual,rig.organic,rig.ranged) then
				budget -= 1
				rig.simple = false
				if rig.thrown then Appearance.weapon(visual,true) end
			end
			animate(model,rig,visual :: Model,now,if origin then (origin-position).Magnitude else math.huge)
		end
		debug.profileend()
	end)
end
return Motion
