--!strict
local Collection = game:GetService("CollectionService")
local Run = game:GetService("RunService")
local Skin = require(script.Parent.KakashiHoundSkin)
local Controller = {}
local TAU = 2*math.pi
type Rig = {root: BasePart, joints: {[string]: Motor6D}, phase: number, speed: number, stride: number}
local legs = {"FrontL","FrontR","HindL","HindR"}

function Controller.Start()
	local rigs: {[Model]: Rig} = {}
	local pending: {[Model]: boolean} = {}
	local function add(item: Instance)
		if item:IsA("Model") then pending[item] = true end
	end
	Collection:GetInstanceAddedSignal("KakashiHound"):Connect(add)
	Collection:GetInstanceRemovedSignal("KakashiHound"):Connect(function(item)
		if item:IsA("Model") then rigs[item] = nil; pending[item] = nil end
	end)
	for _,item in Collection:GetTagged("KakashiHound") do add(item) end
	Run.PreSimulation:Connect(function(dt)
		for model in pending do
			local root = model.PrimaryPart
			if not root or not model:IsDescendantOf(workspace) then continue end
			local joints: {[string]: Motor6D} = {}
			for _,j in model:GetDescendants() do
				if j:IsA("Motor6D") then joints[j.Name] = j end
			end
			-- Streaming may deliver the model before the last leg or the snout.
			local complete = joints.Spine and joints.Neck and joints.TailBase
			for _,leg in legs do complete = complete and joints[leg.."Upper"] and joints[leg.."Lower"] and joints[leg.."Foot"] end
			if not complete then continue end
			rigs[model] = {root=root,joints=joints,phase=(root.Position.X%1)*TAU,speed=0,stride=if model:GetAttribute("KakashiScout") then 2.4 else 3.8}
			pending[model] = nil
			task.spawn(Skin.fit,model)
		end
		local now = workspace:GetServerTimeNow()
		for model,r in rigs do
			local velocity = r.root.AssemblyLinearVelocity
			local speed = Vector2.new(velocity.X,velocity.Z).Magnitude
			r.speed += (speed-r.speed)*(1-math.exp(-dt*13))
			local weight = math.clamp(r.speed/4,0,1)
			r.phase = (r.phase + dt*TAU*math.min(4.2,r.speed/r.stride))%TAU
			local biteAt = model:GetAttribute("KakashiBiteAt")
			local bite = if typeof(biteAt)=="number" then math.sin(math.pi*math.clamp((now-biteAt)/.32,0,1)) else 0
			for i,key in legs do
				local front = i<=2
				local angle = r.phase + (if i==2 or i==3 then math.pi else 0) + (if front then 0 else .17)
				local reach = math.sin(angle)*weight
				local lift = math.max(0,math.cos(angle))*weight
				local fold = if front then -.97*lift else 1.18*lift
				r.joints[key.."Upper"].Transform = CFrame.Angles(.77*reach-fold*.43,0,0)
				r.joints[key.."Lower"].Transform = CFrame.Angles(fold,0,0)
				r.joints[key.."Foot"].Transform = CFrame.Angles(-.54*reach-fold*.57,0,0)
			end
			local bob = math.cos(2*r.phase)*weight
			r.joints.Spine.Transform = CFrame.new(0,.069*bob+.018*math.sin(now*3)*(1-weight),-.10*bite)*CFrame.Angles(.061*bob+.14*bite,0,.047*math.sin(r.phase)*weight)
			local sniff = if model:GetAttribute("KakashiScout") then .14*math.sin(now*2.2)*(1-weight) else 0
			r.joints.Neck.Transform = CFrame.Angles(-.10*bob+sniff-.24*bite,.11*math.sin(now*1.9)*(1-weight),0)
			r.joints.TailBase.Transform = CFrame.Angles(.16*bob,.38*math.sin(now*5+r.phase*.35),0)
			for _,s in {-1,1} do
				local ear = r.joints["Ear"..tostring(s)]
				if ear then ear.Transform = CFrame.Angles(.13*bob,0,s*.10*bob) end
			end
		end
	end)
end
return Controller
