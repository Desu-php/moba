--!strict
local Players=game:GetService("Players")
local Pose=require(game.ReplicatedStorage.Shared.Combat.ObitoPose)
local Retarget=require(script.Parent.ObitoStoreMotion)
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
	local attack=model:GetAttribute("CombatLastAttackAt")
	local finish=model:GetAttribute("CombatAttackEndsAt")
	if typeof(attack)=="number" and typeof(finish)=="number" and finish>now and finish>attack
		and (typeof(start)~="number" or attack>=start) then
		local step=(model:GetAttribute("CombatAttackSerial") or 0) :: number
		return "Attack"..(1+step%3),(now-attack)/(finish-attack),false
	end
	if typeof(gesture)=="string" and typeof(start)=="number" then
		local elapsed=math.max(0,now-start)
		local channelUntil=(model:GetAttribute("ObitoChannelUntil") or 0) :: number
		local fireUntil=(model:GetAttribute("SasukeFireUntil") or 0) :: number
		if (gesture=="WoodHold" or gesture=="Throw") and channelUntil>now then
			return gesture,elapsed,true
		end
		if gesture=="Seal" and math.max(fireUntil,channelUntil)>now then return gesture,elapsed,true end
		local clip=Pose.clip(gesture)
		if elapsed<clip.length then return gesture,elapsed,false end
	end
	if (root.AssemblyLinearVelocity*Vector3.new(1,0,1)).Magnitude>1 then return "Walk",now,true end
	return "Stand",now,true
end
local function animate(model: Model, owner: boolean, now: number)
	local folder=model:FindFirstChild("HeroAppearance")
	local root=model:FindFirstChild("HumanoidRootPart")
	local hp=model:FindFirstChildOfClass("Humanoid")
	if not folder or not root or not root:IsA("BasePart") or not hp then return end
	if not warmed then warmed=true;task.defer(Wood.preload) end
	local name,time,loop=clipFor(model,root,hp,now)
	local clip,bytes=Pose.clip(name)
	local frame=(if loop then time%clip.length else math.clamp(time,0,clip.length))/clip.length*(clip.frames-1)
	local rig=folder:FindFirstChild("ObitoStoreRig")
	if rig and rig:IsA("Model") then
		Retarget.apply(rig,bytes,frame,clip.frames,owner and model:GetAttribute("ObitoPhase")==true)
	end
end
function Motion.Start()
	local tags=game:GetService("CollectionService")
	game:GetService("RunService").PreSimulation:Connect(function()
		local now=workspace:GetServerTimeNow()
		for _,player in Players:GetPlayers() do
			local model=player.Character
			if model and model:GetAttribute("HeroId")=="Obito" then animate(model,player==Players.LocalPlayer,now) end
		end
		local own=Players.LocalPlayer.Character
		local realm=if own then own:GetAttribute("ObitoRealm") else nil
		if realm then
			for _,body in tags:GetTagged("ObitoPhysicalBody") do
				if body:IsA("Model") and body:GetAttribute("ObitoRealm")==realm then animate(body,false,now) end
			end
		end
	end)
end
return Motion
