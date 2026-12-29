--!strict
-- Called only by the bounded TrainingBots loop. Consumables, spawn shields,
-- item ownership and zone damage remain authoritative in ArenaService.
local Shared = game.ReplicatedStorage.Shared
local A = require(Shared.Game.ArenaRules)
local Loot = require(Shared.Game.ArenaLoot)
local Rules = require(Shared.Game.TrainingArenaRules)
local Sight = require(Shared.Combat.TeamSight)
local Arena = require(script.Parent.ArenaService)
local Targets = require(script.Parent.AbilityTargetService)
local origin = require(Shared.Config.MapConfig).Origin
local flat = Vector3.new(1,0,1)
local Training = {}

local function visible(b:any, p:Vector3, goal:Vector3, zone:number):boolean
	return ((goal-origin)*flat).Magnitude<=zone-2 and Sight.visibleAt(b.model,goal)
		and Targets.Visible(b.model,b.model,p,goal+Vector3.yAxis*2)
end

local function objective(b:any, now:number, p:Vector3, zone:number, hp:number, d:number):Vector3?
	local state = game.ReplicatedStorage:FindFirstChild("SurvivalState")
	if not state then return nil end
	local best: Vector3? = nil
	local score = 0
	local scroll = state:GetAttribute("ScrollPosition")
	local kind = state:GetAttribute("ScrollType")
	local at = state:GetAttribute("ScrollAt")
	if typeof(scroll)=="Vector3" and typeof(kind)=="number" and typeof(at)=="number"
		and now>=at and now<at+A.PickupTime and (not b.returning or kind==A.HealScroll) then
		local readyIn = 0
		if kind==A.RefreshScroll then
			for _,spell in b.spec.spells do
				readyIn=math.max(readyIn,(b.model:GetAttribute("Ready_"..spell) or 0)-now)
			end
		end
		local value = Rules.scroll(kind,hp,readyIn,(scroll-p).Magnitude,d)
		if value>score and visible(b,p,scroll,zone) then best,score=scroll,value end
	end

	local drops = state:FindFirstChild("ArenaLoot")
	if not drops or not Loot.canTake(b.model) or b.returning then
		b.comparing=nil
		return best
	end
	local held = next(b.profile.Owned :: {[string]:boolean})
	local chosen: Vector3Value? = nil
	local nearest: Vector3Value? = nil
	local reach = Loot.Reach
	for _,node in drops:GetChildren() do
		if not node:IsA("Vector3Value") then continue end
		local id=node:GetAttribute("Item")
		if typeof(id)~="string" or id==held then continue end
		local distance=(node.Value-p).Magnitude
		if distance<=reach then nearest,reach=node,distance end
		local value=Rules.artifact(b.spec.hero,held,id,distance,d)
		if value>score and visible(b,p,node.Value,zone) then
			best,score,chosen=node.Value,value,node
		end
	end
	-- Auto-loot is identical for an empty slot. With an item equipped, use
	-- the same nearest comparison as the HUD and spend time on the choice.
	if held and chosen and nearest==chosen then
		if b.comparing~=chosen then
			b.comparing,b.swapAt=chosen,now+.3
		elseif now>=b.swapAt then
			Arena.exchangeBot(b.model,chosen,held,now)
			b.comparing=nil
		end
		return p
	end
	b.comparing=nil
	return best
end

function Training.decide(b:any, now:number, elapsed:number, enemy:Model?, d:number):(Vector3?,boolean)
	local zone=A.zone(A.radius(workspace:GetAttribute("TrainingSize") :: number),A.Duration-elapsed)
	local p:Vector3=b.root.Position
	local offset=(p-origin)*flat
	if offset.Magnitude>zone-4 then
		b.comparing=nil
		return origin,false
	end
	local hp=b.hp.Health/b.hp.MaxHealth
	b.returning=Rules.recovering(hp,b.returning)
	local goal=objective(b,now,p,zone,hp,d)
	if goal then
		local delta=(goal-origin)*flat
		return if delta.Magnitude>zone-5 then origin+delta.Unit*(zone-5) else goal,false
	end

	local root=enemy and enemy:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local threat=(root.Position-origin)*flat
		if b.returning and (d<30 or (b.model:GetAttribute("ArenaCombat") or 0)>now) then
			local x,z=Rules.escape(offset.X,offset.Z,threat.X,threat.Z,zone,if b.slot%2==0 then 1 else -1)
			return origin+Vector3.new(x,0,z),false
		end
		if b.returning then return p,false end
		if threat.Magnitude>zone-5 then
			local rim=origin+threat.Unit*(zone-8)
			if (rim-p).Magnitude>9 and d>12 then return rim,false end
			return nil,true
		end
		return nil,false
	end
	if b.returning then return p,false end
	-- Search different sectors without reading any hidden enemy positions.
	local angle=math.pi*(b.slot*.66+math.floor(elapsed/4)*.75)
	return origin+Vector3.new(math.cos(angle),0,math.sin(angle))*zone*.32,false
end

return Training
