--!strict
local Pose=require(game.ReplicatedStorage.Shared.Combat.MadaraPose)
local Players=game:GetService("Players")
local Tags=game:GetService("CollectionService")
local Motion={}
local rigs:{[Instance]:{Motor6D}}=setmetatable({},{__mode="k"}) :: any
local function animate(model:Model,now:number)
	local folder=model:FindFirstChild("HeroAppearance")
	local root=model:FindFirstChild("HumanoidRootPart")
	local hp=model:FindFirstChildOfClass("Humanoid")
	if not folder or not root or not root:IsA("BasePart") or not hp or hp.Health<=0 then return end
	local joints=rigs[folder]
	if not joints then
		local ready={}
		for i,id in Pose.order do
			local p=folder:FindFirstChild("Bone"..id)
			local m=if p then p:FindFirstChild("StormJoint") else nil
			if not m or not m:IsA("Motor6D") then return end
			ready[i]=m
		end
		joints=ready;rigs[folder]=ready
		task.defer(require(script.Parent.MadaraSurface).fit,folder)
	end
	local name=if (root.AssemblyLinearVelocity*Vector3.new(1,0,1)).Magnitude>1 or model:GetAttribute("SummonMoving") then "Run" else "Idle"
	local clip=Pose.clip(name)
	local phase=(now%clip.length)/clip.length
	local cast=model:GetAttribute("MadaraClip")
	local start=(model:GetAttribute("MadaraClipAt") or 0) :: number
	local swing=(model:GetAttribute("SummonSwingAt") or model:GetAttribute("CombatLastAttackAt") or 0) :: number
	local finish=if model:GetAttribute("AutonomousSummon") then swing+.7 else (model:GetAttribute("CombatAttackEndsAt") or 0) :: number
	if swing>=start and now<finish and finish>swing then
		clip=Pose.clip("Attack"..(1+((model:GetAttribute("CombatAttackSerial") or 0) :: number)%3))
		phase=math.clamp((now-swing)/(finish-swing),0,1)
	elseif typeof(cast)=="string" then
		local gesture=Pose.clip(cast)
		if now-start<gesture.length then clip=gesture;phase=math.clamp((now-start)/clip.length,0,1) end
	end
	local frame=phase*(clip.count-1)
	local left=math.floor(frame)
	for i,joint in joints do
		local a=Pose.frame(clip.bytes,left,i)
		local b=Pose.frame(clip.bytes,math.min(left+1,clip.count-1),i)
		joint.Transform=joint.C0:Inverse()*a:Lerp(b,frame-left)
	end
end
function Motion.Start()
	require(script.Parent.MadaraPropVisuals).Start()
	game:GetService("RunService").PreSimulation:Connect(function()
		local now=workspace:GetServerTimeNow()
		for _,player in Players:GetPlayers() do
			local model=player.Character
			if model and model:GetAttribute("HeroId")=="Madara" then animate(model,now) end
		end
		for _,model in Tags:GetTagged("MadaraWoodClone") do
			if model:IsA("Model") then animate(model,now) end
		end
	end)
end
return Motion
