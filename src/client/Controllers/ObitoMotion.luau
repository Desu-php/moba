--!strict
local Players=game:GetService("Players")
local Pose=require(game.ReplicatedStorage.Shared.Combat.ObitoPose)
local Mesh=require(script.Parent.ObitoMesh)
local Wood=require(script.Parent.ObitoWoodVisual)
local Motion={}
local warmed=false
local death:{[Model]:number}=setmetatable({},{__mode="k"})
local function clipFor(model:Model,root:BasePart,hp:Humanoid,now:number):(string,number,boolean)
	if hp.Health<=0 then
		death[model]=death[model] or now
		return "Death",now-death[model],false
	end
	local gesture=model:GetAttribute("ObitoClip")
	local start=model:GetAttribute("ObitoClipAt")
	if typeof(gesture)=="string" and typeof(start)=="number" then
		if gesture=="WoodHold" then
			if ((model:GetAttribute("ObitoChannelUntil") or 0) :: number)>now then return gesture,0,false end
		end
		local clip=Pose.clip(gesture)
		if now-start<clip.length then return gesture,now-start,false end
	end
	local attack=model:GetAttribute("CombatLastAttackAt")
	local finish=model:GetAttribute("CombatAttackEndsAt")
	if typeof(attack)=="number" and typeof(finish)=="number" and finish>now and finish>attack then
		local step=(model:GetAttribute("CombatAttackSerial") or 0) :: number
		return "Attack"..(1+step%3),(now-attack)/(finish-attack),false
	end
	if (root.AssemblyLinearVelocity*Vector3.new(1,0,1)).Magnitude>1 then return "Walk",now,true end
	return "Stand",now,true
end
function Motion.Start()
	game:GetService("RunService").PreSimulation:Connect(function()
		local now=workspace:GetServerTimeNow()
		for _,player in Players:GetPlayers() do
			local model=player.Character
			if not model or model:GetAttribute("HeroId")~="Obito" then continue end
			local folder=model:FindFirstChild("HeroAppearance")
			local root=model:FindFirstChild("HumanoidRootPart")
			local hp=model:FindFirstChildOfClass("Humanoid")
			if not folder or not root or not root:IsA("BasePart") or not hp then continue end
			if not warmed then warmed=true;task.defer(Wood.preload) end
			local name,time,loop=clipFor(model,root,hp,now)
			local clip,bytes=Pose.clip(name)
			local frame=(if loop then time%clip.length else math.clamp(time,0,clip.length))/clip.length*(clip.frames-1)
			local lower=math.floor(frame)
			for _,part in folder:GetChildren() do
				local weld=part:FindFirstChild("Pose")
				if not weld or not weld:IsA("Weld") or not part:IsA("BasePart") then continue end
				local index=part:GetAttribute("BoneIndex") :: number
				local a=Pose.frame(bytes,lower,index)
				local b=Pose.frame(bytes,math.min(lower+1,clip.frames-1),index)
				weld.C0=a:Lerp(b,frame-lower)*(part:GetAttribute("RestOffset") :: CFrame)
				Mesh.update(part,model:GetAttribute("ObitoPhase")==true)
			end
		end
	end)
end
return Motion
