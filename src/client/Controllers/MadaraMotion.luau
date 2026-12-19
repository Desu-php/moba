--!strict
local Pose=require(game.ReplicatedStorage.Shared.Combat.MadaraPose)
local CameraRules=require(game.ReplicatedStorage.Shared.Combat.CombatCameraRules)
local Players=game:GetService("Players")
local Tags=game:GetService("CollectionService")
local Summons=require(script.Parent.MadaraSummonMotion)
local Avatar=require(script.Parent.MadaraAvatarMotion)
local Views=require(script.Parent.NpcViews)
local Motion={}
local rigs:{[Instance]:{Motor6D}}=setmetatable({},{__mode="k"}) :: any
local function animate(model:Model,now:number)
	local folder=Views.get(model):FindFirstChild("HeroAppearance")
	local root=model:FindFirstChild("HumanoidRootPart")
	local hp=model:FindFirstChildOfClass("Humanoid")
	if not folder or not root or not root:IsA("BasePart") or not hp or hp.Health<=0 then return end
	local joints=rigs[folder]
	if not joints then
		local rig=folder:FindFirstChild("MadaraStoreRig")
		if not rig then return end
		local ready={}
		for i,id in Pose.order do
			local p=rig:FindFirstChild(id)
			local m=if p then p:FindFirstChildOfClass("Motor6D") else nil
			if not m or not m:IsA("Motor6D") then return end
			ready[i]=m
		end
		joints=ready;rigs[folder]=ready
	end
	local clone=model:HasTag("MadaraWoodClone")
	local speed,stepPhase=Summons.gait(model)
	if not clone then speed=(root.AssemblyLinearVelocity*Vector3.new(1,0,1)).Magnitude end
	local name=if speed>1 then "Run" else "Idle"
	local clip=Pose.clip(name)
	local phase=if clone and name=="Run" then stepPhase else (now%clip.length)/clip.length
	local cast=model:GetAttribute("MadaraClip")
	local start=(model:GetAttribute("MadaraClipAt") or 0) :: number
	local swing=(model:GetAttribute("SummonSwingAt") or model:GetAttribute("CombatLastAttackAt") or 0) :: number
	local finish=if model:GetAttribute("AutonomousSummon") then swing+.7 else (model:GetAttribute("CombatAttackEndsAt") or 0) :: number
	if ((model:GetAttribute("MadaraForm") or 0) :: number)<2 and swing>=start and now<finish and finish>swing then
		clip=Pose.clip("Attack"..(1+((model:GetAttribute("CombatAttackSerial") or 0) :: number)%3))
		phase=math.clamp((now-swing)/(finish-swing),0,1)
	elseif ((model:GetAttribute("GunbaiGuardUntil") or 0) :: number) > now then
		clip=Pose.clip("Guard")
		phase=math.clamp((now-start)/clip.length,0,1)
	elseif cast=="Fire" and ((model:GetAttribute("MadaraBusyUntil") or 0) :: number)>now then
		clip=Pose.clip("Fire")
		phase=math.min((now-start)/clip.length,.55)
	elseif typeof(cast)=="string" then
		local gesture=Pose.clip(cast)
		if now-start<gesture.length then clip=gesture;phase=math.clamp((now-start)/clip.length,0,1) end
	end
	local frame=phase*(clip.count-1)
	local left=math.floor(frame)
	local idle=Pose.clip("Idle")
	local idleFrame=(now%idle.length)/idle.length*(idle.count-1)
	local blend=if clone and clip==Pose.clip("Run") then math.clamp((speed-1)/7,0,1) else 1
	for i,joint in joints do
		local a=Pose.frame(clip.bytes,left,i)
		local b=Pose.frame(clip.bytes,math.min(left+1,clip.count-1),i)
		local pose=a:Lerp(b,frame-left)
		if blend<1 then
			local j=math.floor(idleFrame)
			local rest=Pose.frame(idle.bytes,j,i):Lerp(Pose.frame(idle.bytes,j+1,i),idleFrame-j)
			pose=rest:Lerp(pose,blend)
		end
		joint.Transform=pose
	end
end
function Motion.Start()
	Summons.Start()
	require(script.Parent.MadaraPropVisuals).Start()
	game:GetService("RunService").PreSimulation:Connect(function(dt)
		local now=workspace:GetServerTimeNow()
		local view=CameraRules.view(workspace.CurrentCamera)
		for _,player in Players:GetPlayers() do
			local model=player.Character
			if model and model:GetAttribute("HeroId")=="Madara" then
				if player~=Players.LocalPlayer and not CameraRules.intersects(view,model:GetPivot().Position,40) then continue end
				animate(model,now)
				if ((model:GetAttribute("MadaraForm") or 0) :: number)>=2 then Avatar.update(model,now,dt) end
			end
		end
		for _,model in Tags:GetTagged("MadaraWoodClone") do
			if model:IsA("Model") and Views.get(model)~=model then
				if not CameraRules.intersects(view,model:GetPivot().Position,24) then continue end
				animate(model,now)
				if model:GetAttribute("MadaraForm")==2 then Avatar.update(model,now,dt) end
			end
		end
	end)
end
return Motion
