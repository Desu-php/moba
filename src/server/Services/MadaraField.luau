--!strict
local Field=require(script.Parent.KakashiField)
local Definitions=require(game.ReplicatedStorage.Shared.Abilities.MadaraDefinitions)
local Damage=require(script.Parent.DamageService)
local Fighters=require(script.Parent.FighterStateService)
local Displace=require(script.Parent.AbilityDisplacementService)
local Target=require(script.Parent.AbilityTargetService)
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
local function push(c:any,enemy:Model,distance:number)
	Displace.Begin(c.model,enemy,clock(),.4,.4,distance/8,0,.05,function()
		return c.alive() and Damage.CanDamage(c.model,enemy)
	end,nil,nil)
end
local function corridor(c:any,direction:Vector3,length:number,width:number,hit:(Model,number)->())
	local center=c.origin+direction*length*.5
	for _,enemy in Field.near(c.model,center,length*.5+width) do
		local p=enemy:GetPivot().Position
		local delta=p-c.origin
		local along=delta:Dot(direction)
		if along>=0 and along<=length and (delta-direction*along).Magnitude<=width
			and Target.Visible(c.model,enemy,c.origin,p) then hit(enemy,along) end
	end
end
local function ignite(c:any,center:Vector3,radius:number)
	for _,tree in c.state.trees do
		if (tree.point-center).Magnitude<=radius and tree.burnUntil<=clock() then
			tree.burnUntil=math.min(clock()+15,tree.expiresAt)
			local remaining=tree.burnUntil-clock()
			if remaining>0 then c.emit("BurningTree",tree.point,tree.point,remaining) end
		end
	end
end
local function cone(c:any,amount:number,front:boolean)
	local reach=c.spell.range/16
	corridor(c,c.dir,reach,25,function(enemy,distance)
		local delta=enemy:GetPivot().Position-c.origin
		if (delta-c.dir*distance).Magnitude<=((if front then 6.25 else 12.5)+distance/reach*(if front then 18.75 else 12.5)) then
			Field.hit(c.model,enemy,amount,0)
		end
	end)
	for _,tree in c.state.trees do
		local delta=tree.point-c.origin
		local d=delta:Dot(c.dir)
		if d>=0 and d<=reach and (delta-c.dir*d).Magnitude<25 then ignite(c,tree.point,.1) end
	end
end
local function volley(c:any,fire:boolean)
	local count=if fire then 10 elseif c.form>=2 then 8 else 6
	for i=1,count do
		local dir=CFrame.fromAxisAngle(Vector3.yAxis,math.rad((i-(count+1)/2)*(if fire then 4 else 5)))*c.dir
		local length=c.spell.range/16
		local flight=.85
		c.emit(if fire then "FlameShot" else "Magatama",c.origin,c.origin+dir*length,flight)
		task.spawn(function()
			local seen:{[Model]:boolean}={}
			for step=1,10 do
				task.wait(flight/10)
				if not c.alive() then return end
				local p=c.origin+dir*(step*length/10)
				for _,enemy in Field.near(c.model,p,if fire then 6.25 else 8) do
					if seen[enemy] or not Target.Visible(c.model,enemy,c.origin,enemy:GetPivot().Position) then continue end
					seen[enemy]=true
					local amount=if fire then (50+20*c.rank+.4*c.agi)*(if (p-c.origin).Magnitude<18.75 then .4 else 1) else 100+c.agi
					Field.hit(c.model,enemy,amount,0)
					return
				end
				if fire then ignite(c,p,6.25) end
			end
		end)
	end
end
local function forest(c:any)
	local spawned:{ {point:Vector3,flower:boolean,burnUntil:number,bloomAt:number,expiresAt:number} }={}
	local random=Random.new()
	local ray=RaycastParams.new();ray.FilterDescendantsInstances={c.model};ray.RespectCanCollide=true
	local finish=clock()+c.spell.duration
	task.spawn(function()
		for i=1,24 do
			if not c.still() then break end
			local a=i*2.39996
			local radius=math.sqrt((i-.5)/24)*c.spell.radius/16
			local p=c.origin+Vector3.new(math.cos(a)*radius,0,math.sin(a)*radius)
			local floor=workspace:Raycast(p+Vector3.yAxis*8,-Vector3.yAxis*45,ray)
			if floor and floor.Normal.Y>.5 then
				local from=Vector3.new(c.origin.X,floor.Position.Y,c.origin.Z)
				for _,previous in spawned do
					if (previous.point-floor.Position).Magnitude<(from-floor.Position).Magnitude then from=previous.point end
				end
				local tree={point=floor.Position,flower=(c.rank :: number)>=4 and i%2==0 and i<=20,burnUntil=0,bloomAt=clock()+Definitions.BloomDelay,expiresAt=finish}
				table.insert(spawned,tree);table.insert(c.state.trees,tree)
				c.emit(if tree.flower then "Flower" else "Tree",from,tree.point,finish-clock())
			end
			task.wait(random:NextNumber(.20,.35))
		end
	end)
	task.spawn(function()
		while clock()<finish and c.alive() do
			task.wait(1)
			if not c.alive() then break end
			local affected:{[Model]:number}={}
			for _,tree in spawned do
				local burning=tree.burnUntil>clock()
				if not burning and (not tree.flower or tree.bloomAt>clock()) then continue end
				for _,enemy in Field.near(c.model,tree.point,if burning then 12.5 else 31.25) do
					affected[enemy]=math.max(affected[enemy] or 0,if burning then 30 else 40+20*(c.rank-4))
					if not burning then slow(enemy,.5,1.2) end
				end
			end
			for enemy,amount in affected do Field.hit(c.model,enemy,amount,0) end
		end
		for _,tree in spawned do local index=table.find(c.state.trees,tree);if index then table.remove(c.state.trees,index) end end
	end)
end
function FieldSpells.cast(c:any):boolean
	local id=c.id
	if id=="DragonFlames" or id=="YasakaVolley" then volley(c,id=="DragonFlames")
	elseif id=="GreatFireLine" or id=="GreatFireFront" then
		local front=id=="GreatFireFront"
		if front then cone(c,25+25*c.rank+c.agi,true) end
		task.spawn(function()
			for _=1,4 do
				if not c.still() or not c.spend(if front then 45 else 25) then break end
				c.emit("FireBreath",c.origin,c.origin+c.dir*c.spell.range/16,1)
				cone(c,if front then 16*c.rank+c.agi else 5+20*c.rank+c.agi,front)
				task.wait(1)
			end
		end)
	elseif id=="ForestAdvance" then
		task.spawn(function()
			local seen:{[Model]:boolean}={}
			for i=1,15 do
				if not c.alive() then break end
				local p=c.origin+c.dir*i*5
				if i%3==1 then c.emit("Roots",c.origin,p,1.1) end
				for _,enemy in Field.near(c.model,p,9.375) do
					if not seen[enemy] then seen[enemy]=true;Field.hit(c.model,enemy,100+50*math.min(4,c.rank)+c.str,0);slow(enemy,.7,6) end
				end
				task.wait(.08)
			end
		end)
	elseif id=="FlowerForest" then forest(c)
	elseif id=="WoodClones" or id=="WoodDragon" then
		local wood=id=="WoodClones"
		task.delay(if wood then 2 else 0,function()
			if not c.alive() or (wood and not c.still()) then return end
			local count=if wood and c.rank>=5 then 5 else 1
			for i=1,count do
				Field.summon(c.model,if wood then "WoodClone" else "WoodDragon",i,nil,c.spell.duration,
					if wood then 10+c.baseAgi else 140,c.agi,c.alive,if wood then nil else c.point)
			end
		end)
	elseif id=="LimboBind" then Field.root(c.victim,3.5);c.emit("Bind",c.origin,c.point,3.5)
	elseif id=="LimboPush" then
		c.emit("Limbo",c.origin,c.point,.55)
		for _,enemy in Field.near(c.model,c.point,50) do Field.hit(c.model,enemy,200+2*c.int,2);push(c,enemy,400) end
	elseif id=="TengaiShinsei" then
		for i,delay in {3.4,5.6} do
			c.emit("Meteor",c.point+Vector3.yAxis*(75+35*i),c.point,delay)
			task.delay(delay,function()
				if not c.alive() then return end
				for _,enemy in Field.near(c.model,c.point,75) do Field.hit(c.model,enemy,350+2.5*c.int,if i==1 then 6 else 8) end
				if i==2 then c.closeEye() end
			end)
		end
	elseif id=="SwordWaves" or id=="SwordCleave" then
		local waves=id=="SwordWaves"
		task.delay(if waves then 0 else 1,function()
			if not c.alive() then return end
			local seen:{[Model]:boolean}={}
			for i=1,if waves then 4 else 1 do
				local dir=CFrame.fromAxisAngle(Vector3.yAxis,(i-1)*math.pi/2)*c.dir
				local length=if waves then 93.75 else 312.5
				c.emit("Wave",c.origin,c.origin+dir*length,.65)
				corridor(c,dir,length,if waves then 6.25 else 15.625,function(enemy)
					if seen[enemy] then return end
					seen[enemy]=true
					Field.hit(c.model,enemy,if waves then 300+3*c.agi else 200+.1*c.fighter.humanoid.MaxHealth,0)
					push(c,enemy,if waves then 400 else 200)
					if not waves then slow(enemy,.7,3) end
				end)
			end
		end)
	else return false end
	return true
end
return FieldSpells
