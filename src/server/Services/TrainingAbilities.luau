--!strict
local Shared = game.ReplicatedStorage.Shared
local Plan = require(Shared.Game.TrainingTechniques)
local Reach = require(Shared.Combat.AbilityReach)
local Targets = require(script.Parent.AbilityTargetService)
local Ability = require(script.Parent.AbilityService)
local Abilities = {}

-- Like the player's cooldown windows, only live deadlines survive a respawn.
-- Read them at replacement so a refresh scroll cannot resurrect an old timer.
function Abilities.capture(model:Model?,now:number):{[string]:number}
	local saved:{[string]:number}={}
	if model then
		for key,deadline in model:GetAttributes() do
			if key:sub(1,6)=="Ready_" and typeof(deadline)=="number" and deadline>now then
				saved[key]=deadline
				local start="CooldownStart_"..key:sub(7)
				local at=model:GetAttribute(start)
				if typeof(at)=="number" then saved[start]=at end
			end
		end
	end
	return saved
end

function Abilities.restore(model:Model,saved:{[string]:number})
	for key,value in saved do model:SetAttribute(key,value) end
end

function Abilities.tryCast(b:any,enemy:Model,now:number):boolean
	if now<b.castAt then return false end
	local root=enemy:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return false end
	local origin,goal=b.root.Position,root.Position
	local delta=goal-origin
	local id,kind=Plan.pick(b,enemy,delta.Magnitude,Reach.distance(enemy,delta),now)
	if not id then return false end
	b.castAt=now+.4
	if not Targets.Visible(b.model,enemy,origin,goal) then return false end
	local target:any=nil
	if kind=="Enemy" then target=enemy
	elseif kind=="Point" then
		target=goal
		if id=="GuySenpu" then
			-- Aim for the floor just short of the victim. The same ground,
			-- sight and swept-body tests as a human jump still apply.
			local flat=delta*Vector3.new(1,0,1)
			target=goal-Vector3.yAxis*3-(if flat.Magnitude>4 then flat.Unit*3 else Vector3.zero)
		end
	end
	if not Ability.TryBotCast(b,enemy,id,target,now) then return false end
	b.combo={id=id,target=enemy,life=enemy:GetAttribute("LifeId"),expires=now+4}
	return true
end

return table.freeze(Abilities)
