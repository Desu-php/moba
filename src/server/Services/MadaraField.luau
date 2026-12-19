--!strict
local Balance = require(game:GetService("ReplicatedStorage").Shared.Config.BalanceConfig)
local Field=require(script.Parent.KakashiField)
local Definitions=require(game.ReplicatedStorage.Shared.Abilities.MadaraDefinitions)
local HeroMovement = require(game.ReplicatedStorage.Shared.Combat.HeroMovement)
local Collision = require(script.Parent.SummonCollision)
local Fighters=require(script.Parent.FighterStateService)
local Waves=require(script.Parent.MadaraWaves)
local FieldSpells={}
local function clock():number return workspace:GetServerTimeNow() end
local function slow(model:Model,multiplier:number,seconds:number)
	local key=if multiplier==.5 then "MadaraPollenUntil" else "MadaraRootsUntil"
	local deadline=clock()+seconds
	model:SetAttribute(key,deadline)
	Fighters.RefreshWalkSpeed(model)
	task.delay(seconds,function()
		if model.Parent and model:GetAttribute(key)==deadline then model:SetAttribute(key,nil);Fighters.RefreshWalkSpeed(model) end
	end)
end
local trunkCount, groveRadius, groveDuration = 15, 12.5, 6.8
-- Tangent segments meet at each corner. Only bodies collide with these
-- connections, so line-of-sight rays still see the original individual trunks.
local segmentWidth = 2 * groveRadius * math.tan(math.pi / trunkCount) + .1
function FieldSpells.dragonGrove(c:any,dragon:Model,center:Vector3,victim:Model)
	task.delay(1.22,function()
		if not c.alive() or not dragon.Parent then return end
		local grove=Instance.new("Folder")
		grove.Name="WoodDragonGrove"
		grove.Parent=workspace
		local ray=RaycastParams.new()
		ray.RespectCanCollide=true
		ray.ExcludeInstances={c.model,dragon,grove,victim}
		local segments = 0
		for i=1,trunkCount do
			local angle=2*math.pi*i/trunkCount
			local direction=Vector3.new(math.cos(angle),0,math.sin(angle))
			local point=center+direction*groveRadius
			local floor=workspace:Raycast(point+Vector3.yAxis*5,-Vector3.yAxis*16,ray)
			if floor and floor.Normal.Y>.5 then
				local trunk=Instance.new("Part")
				trunk.Name="Trunk"
				trunk.Size=Vector3.new(2.8,6,2.8)
				trunk.Anchored=true
				trunk.CanTouch=false
				trunk.Transparency=1
				trunk.Position=floor.Position+Vector3.yAxis*3
				trunk.Parent=grove
				local bottom = math.min(floor.Position.Y,center.Y-3)
				local top = math.max(floor.Position.Y+6,center.Y+3)
				local offset = Vector3.yAxis*((top+bottom)*.5-trunk.Position.Y)
				Collision.Hull(trunk,trunk,Vector3.new(segmentWidth,top-bottom,2.8),CFrame.lookAlong(offset,direction))
				segments += 1
				c.emit("Tree",floor.Position,floor.Position,groveDuration)
			end
		end
		local expires = clock() + groveDuration
		local humanoid = victim:FindFirstChildOfClass("Humanoid")
		local function inside(): boolean
			return victim.Parent ~= nil and humanoid ~= nil and humanoid.Health > 0
				and (victim:GetPivot().Position-center).Magnitude <= groveRadius
		end
		local release: (() -> ())? = nil
		if segments == trunkCount and victim:GetAttribute("EntityKind") == "Hero" and humanoid and inside() then
			local unlock = HeroMovement.lockJump(humanoid)
			release = unlock
			grove.ChildRemoved:Once(function() unlock() end)
		end
		while grove.Parent and c.alive() and clock() < expires do
			if release and not inside() then release(); release = nil end
			task.wait(math.min(.2,math.max(0,expires-clock())))
		end
		if release then release() end
		grove:Destroy()
	end)
end
local function forest(c:any)
	local started=clock()
	local channelEnds=started+7
	local finish=channelEnds+c.spell.duration
	local radius=c.spell.radius/32
	local trees:{ {point:Vector3,flower:boolean,burnUntil:number,bloomAt:number,expiresAt:number} }={}
	local ray=RaycastParams.new()
	ray.FilterDescendantsInstances={c.model}
	ray.RespectCanCollide=true
	local function plant(distance:number,angle:number,flower:boolean)
		local p=c.origin+distance*Vector3.new(math.cos(angle),0,math.sin(angle))
		local floor=workspace:Raycast(p+Vector3.yAxis*8,-Vector3.yAxis*45,ray)
		if not floor or floor.Normal.Y<=.5 then return end
		local from=Vector3.new(c.origin.X,floor.Position.Y,c.origin.Z)
		for _,tree in trees do
			if (tree.point-floor.Position).Magnitude<(from-floor.Position).Magnitude then from=tree.point end
		end
		local tree={point=floor.Position,flower=flower,burnUntil=0,bloomAt=clock()+Definitions.BloomDelay,expiresAt=finish}
		table.insert(trees,tree)
		table.insert(c.state.trees,tree)
		c.emit(if flower then "Flower" else "Tree",from,tree.point,finish-clock())
	end
	task.spawn(function()
		local nextTree=0
		local ring=0
		local limit=if c.rank>=4 then 14 else 24
		while clock()<channelEnds and c.still() do
			local elapsed=clock()-started
			if nextTree<limit and elapsed>=7*nextTree/limit then
				plant(radius*math.sqrt((nextTree+.5)/limit),nextTree*2.39996,false)
				nextTree+=1
			end
			if c.rank>=4 and ring<2 and elapsed>=(if ring==0 then 1 else 5) then
				for n=0,4 do plant((if ring==0 then 500 else 950)/16,math.rad(n*72+ring*36),true) end
				ring+=1
			end
			task.wait(.05)
		end
		local pollen=c.rank>=4 and clock()-started>=3.5
		local nextTick=clock()+1
		local ends=nextTick-1+c.spell.duration
		while c.alive() and nextTick<=ends do
			task.wait(math.max(0,nextTick-clock()))
			if not c.alive() then break end
			if pollen then
				for _,enemy in Field.near(c.model,c.origin,radius) do Field.hit(c.model,enemy,40+20*(c.rank-4),0) end
			end
			nextTick+=1
		end
	end)
	task.spawn(function()
		while clock()<finish and c.alive() do
			task.wait(1)
			if not c.alive() then break end
			local burned:{[Model]:boolean}={}
			for _,tree in trees do
				if tree.burnUntil>clock() then
					for _,enemy in Field.near(c.model,tree.point,Definitions.BurnRadius) do
						if not burned[enemy] then burned[enemy]=true;Field.hit(c.model,enemy,30,0) end
					end
				elseif tree.flower and clock()>=tree.bloomAt then
					for _,enemy in Field.near(c.model,tree.point,31.25) do slow(enemy,.5,1.2) end
				end
			end
		end
		for _,tree in trees do
			local index=table.find(c.state.trees,tree)
			if index then table.remove(c.state.trees,index) end
		end
	end)
end
function FieldSpells.cast(c:any):boolean
	local id=c.id
	c.slow=slow
	if id=="YasakaVolley" then Waves.yasaka(c)
	elseif id=="ForestAdvance" then Waves.forest(c)
	elseif id=="FlowerForest" then forest(c)
	elseif id=="WoodClones" or id=="WoodDragon" then
		local wood=id=="WoodClones"
		task.delay(if wood then 2 else 0,function()
			if not c.alive() or (wood and not c.still()) then return end
			local count=if wood then Balance.woodCount(c.level) else 1
			if not wood and c.state.dragon and c.state.dragon.Parent then c.state.dragon:Destroy() end
			for i=1,count do
				local summon=Field.summon(c.model,if wood then "WoodClone" else "WoodDragon",i,nil,c.spell.duration,
					if wood then 26+math.floor(1.3*(c.level-1)) else 140,c.agi,c.alive,if wood then nil else c.point,c.level,if wood then nil else function(dragon:Model,point:Vector3,victim:Model) FieldSpells.dragonGrove(c,dragon,point,victim) end)
				if not wood then c.state.dragon=summon end
			end
		end)
	elseif id=="LimboBind" then
		local held=Fighters.GetOrCreate(c.victim)
		if held then Fighters.StunSpell(held,if c.victim:GetAttribute("EntityKind")=="Hero" then 4 else 3.5) end
		c.emit("Bind",c.origin,c.point,4)
	elseif id=="LimboPush" then Waves.limbo(c)
	elseif id=="TengaiShinsei" then
		for i,delay in {3.4,5.6} do
			c.emit("Meteor",c.point+Vector3.yAxis*(75+35*i),c.point,delay)
			task.delay(delay,function()
				if not c.alive() then return end
				for _,enemy in Field.near(c.model,c.point,75) do Field.hit(c.model,enemy,350+3.5*c.int,if enemy:GetAttribute("EntityKind")=="Hero" then (if i==1 then 6.5 else 8.5) else (if i==1 then 6 else 8)) end
				if i==2 then c.closeEye() end
			end)
		end
	elseif id=="SwordWaves" or id=="SwordCleave" then Waves.swords(c)
	else return false end
	return true
end
return FieldSpells
