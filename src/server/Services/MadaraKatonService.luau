--!strict
local Run = game:GetService("RunService")
local K = require(game.ReplicatedStorage.Shared.Abilities.MadaraKaton)
local Units = require(game.ReplicatedStorage.Shared.Abilities.WorldUnits)
local Field = require(script.Parent.KakashiField)
local Damage = require(script.Parent.DamageService)
local Katon = {}
local random = Random.new()
local function clock(): number return workspace:GetServerTimeNow() end

-- Advance on absolute tick deadlines so a slow frame does not lengthen a channel.
local function ticks(started: number, count: number, valid: () -> boolean, step: (number) -> boolean)
	for tick = 1, count do
		while clock() < started + tick * K.Tick do Run.Heartbeat:Wait() end
		if not valid() or not step(tick) then break end
	end
end

local function ignite(c: any, center: Vector3, halfWidth: number)
	local now=clock()
	for _,tree in c.state.trees do
		local offset=tree.point-center
		if math.abs(offset.X)<=halfWidth and math.abs(offset.Z)<=halfWidth and tree.burnUntil<=now then
			tree.burnUntil=math.min(now+15,tree.expiresAt)
			if tree.burnUntil>now then c.emit("BurningTree",tree.point,tree.point,tree.burnUntil-now) end
		end
	end
end

local function shot(c: any, tick: number)
	local function spread(angle: number): Vector3
		return CFrame.fromAxisAngle(Vector3.yAxis, math.rad(random:NextNumber(-angle,angle))) * c.dir
	end
	local from = c.fighter.root.Position + spread(75) * Units.toStuds(50)
	local dir = spread(25)
	local token = tostring(c.now).."/"..tostring(tick)
	local step = dir * Units.toStuds(K.ShotStep)
	c.emit("FlameShot",from,from+step*K.ShotSteps,K.Tick*K.ShotSteps,token)
	task.spawn(function()
		ticks(clock(),K.ShotSteps,c.alive,function(index)
			local point = from + step*(index-1)
			local nextPoint = point+step
			ignite(c,nextPoint,Units.toStuds(112))
			for _,enemy in Field.near(c.model,point,Units.toStuds(100)) do
				local hp = enemy:FindFirstChildOfClass("Humanoid")
				if hp and hp.MaxHealth > 200 then
					Field.hit(c.model,enemy,K.shotDamage(c.rank,(nextPoint-c.origin).Magnitude*16),0,false,true)
					c.emit("FireEnd",point,point,0,token)
					return false
				end
			end
			return true
		end)
	end)
end

local function breath(c: any, front: boolean)
	local side = c.dir:Cross(Vector3.yAxis)
	local first: {[Model]: boolean} = {}
	local pulse = K.pulse(front,c.rank,c.agi)
	local token = tostring(c.now)
	c.emit(if front then "FireFront" else "FireLine",c.origin,c.origin+c.dir,4,token)
	ticks(c.now,K.ChannelTicks,c.still,function(tick)
		if not c.drain(if front then 1.8 else 1) then return false end
		-- One broad-phase query covers the furthest edge (1495 WC units).
		for _,enemy in Field.near(c.model,c.origin+c.dir*40,62.5) do
			local delta = enemy:GetPivot().Position-c.origin
			local hits = K.coverage(front,tick,delta:Dot(c.dir)*16,delta:Dot(side)*16)
			if hits == 0 then continue end
			for _ = 1,hits do Field.hit(c.model,enemy,pulse,0,false,false,true) end
			if front and not first[enemy] then
				first[enemy]=true
				Field.hit(c.model,enemy,if tick<=25 then 30+20*c.rank+math.floor(c.agi) else pulse,0,false,true,true)
			end
		end
		-- The map ignites forest near the flame emitters.
		if front then
			local mid = K.zone(true,tick,2)
			local far = K.zone(true,tick,3)
			ignite(c,c.origin+c.dir*Units.toStuds(if mid<240 then 110 else mid),Units.toStuds(112))
			ignite(c,c.origin+c.dir*Units.toStuds(far),Units.toStuds(336))
		else ignite(c,c.origin+c.dir*Units.toStuds(620),Units.toStuds(336)) end
		return true
	end)
	c.emit("FireEnd",c.origin,c.origin,0,token)
end

local function ash(c: any)
	local affected: {[Model]: boolean} = {}
	local hidden: {[Model]: boolean} = {}
	local reason = "MadaraAsh/"..c.player.UserId.."/"..tostring(c.now)
	local function conceal(model: Model, inside: boolean)
		Field.hide(model,reason,inside)
		Damage.SetAshDisarm(model,inside)
	end
	c.emit("Ash",c.origin,c.origin,5)
	ticks(c.now,125,c.alive,function(tick)
		local radius=Units.toStuds(K.ashRadius(tick))
		local inside: {[Model]: boolean} = {}
		for _,part in workspace:GetPartBoundsInRadius(c.origin,radius+3) do
			local model=part:FindFirstAncestorOfClass("Model")
			if not model or inside[model] or model:GetAttribute("RoundId")~=c.round or model:GetAttribute("ObitoRealm")~=c.realm then continue end
			local kind=model:GetAttribute("EntityKind")
			if kind~="Hero" and kind~="Minion" and kind~="Summon" then continue end
			local root=model:FindFirstChild("HumanoidRootPart")
			local hp=model:FindFirstChildOfClass("Humanoid")
			if not root or not root:IsA("BasePart") or not hp or hp.Health<=0 or (root.Position-c.origin).Magnitude>radius then continue end
			inside[model]=true
			if not hidden[model] then conceal(model,true) end
			if tick<=20 and not affected[model] and Damage.CanDamage(c.model,model) and not model:FindFirstChildOfClass("ForceField") then
				affected[model]=true
				Field.hit(c.model,model,60+30*c.rank+math.floor(c.agi),0,false,true,true)
			end
		end
		for model in hidden do if not inside[model] then conceal(model,false) end end
		hidden=inside
		if tick<=20 then ignite(c,c.origin,Units.toStuds(336)) end
		return true
	end)
	for model in hidden do conceal(model,false) end
end

function Katon.cast(c: any)
	task.spawn(function()
		if c.id=="AshConceal" then ash(c);return end
		if c.id=="DragonFlames" then
			ticks(c.now,K.VolleyTicks,c.still,function(tick)
				if tick%5==0 then shot(c,tick) end
				return true
			end)
		else breath(c,c.id=="GreatFireFront") end
		c.finishChannel()
	end)
end
return Katon
