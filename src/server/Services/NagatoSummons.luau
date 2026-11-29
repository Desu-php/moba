--!strict
local Shared=game.ReplicatedStorage.Shared
local Run=game:GetService("RunService")
local Policy=require(Shared.Abilities.CloneAutonomyPolicy)
local SummoningCast=require(script.Parent.SummoningCast)
local Navigation=require(script.Parent.CloneNavigation)
local Structures=require(script.Parent.StructureService)
local Teams=require(script.Parent.TeamService)
local Damage=require(script.Parent.DamageService)
local Fighters=require(script.Parent.FighterStateService)
local Rig=require(script.Parent.NagatoSummonRig)
local Service={}
local specs={
	RinneRhino={hp=1300,attack=42,armor=6,time=18,height=2.6},
	RinneOx={hp=1200,attack=45,armor=4,time=18,height=2.6},
	RinnePanda={hp=1450,attack=0,armor=14,time=18,height=3.2},
	RinneCrab={hp=1000,attack=32,armor=5,time=18,height=1.8},
	RinneCentipede={hp=1050,attack=33,armor=3,time=18,height=1.55},
	RinneBird={hp=800,attack=30,armor=0,time=25,height=7},RinneHound={hp=1900,attack=50,armor=2,time=25,height=2.7},
	RinneChameleon={hp=1500,attack=0,armor=8,time=35,height=1.65},RinneStatue={hp=8000,attack=300,armor=40,time=30,height=7}} :: {[string]:{hp:number,attack:number,armor:number,time:number,height:number}}
type Pet={model:Model,root:BasePart,hp:Humanoid,kind:string,used:{[string]:boolean},release:(()->())?,flight:Vector3?,small:boolean}
local rosters:{[Model]:{[string]:Pet}}={}
local function clock():number return workspace:GetServerTimeNow() end
function Service.get(source:Model,kind:string?):Pet?
	local roster=rosters[source]
	local pet=if roster and kind then roster[kind] else nil
	return if pet and pet.model.Parent and pet.hp.Health>0 then pet else nil
end
function Service.reset()
	for _,roster in rosters do for _,pet in roster do pet.model:Destroy() end end
	table.clear(rosters)
end
function Service.guard(target:Model,amount:number,kind:string?):number
	if amount<=0 or kind=="Pure" then return amount end
	local guard=Service.get(target,"RinnePanda")
	if not guard or (guard.root.Position-target:GetPivot().Position).Magnitude>10 then return amount end
	local absorbed=math.min(amount*.5,guard.hp.Health)
	guard.model:SetAttribute("NagatoStrikeAt",clock())
	guard.hp:TakeDamage(absorbed)
	return amount-absorbed
end
local function opacity(model:Model,seconds:number):()->()
	local old:{[BasePart]:number}={}
	local active=true
	for _,p in model:GetDescendants() do if p:IsA("BasePart") then old[p]=p.Transparency;p.Transparency=1 end end
	model:SetAttribute("NagatoHidden",true)
	local function restore()
		if not active then return end
		active=false
		for p,value in old do if p.Parent then p.Transparency=value end end
		model:SetAttribute("NagatoHidden",nil)
	end
	task.delay(seconds,restore)
	return restore
end
local function groundStep(pet:Pet,goal:Vector3,height:number,step:number,params:RaycastParams)
	local pos=pet.root.Position
	local delta=(goal-pos)*Vector3.new(1,0,1)
	local dir=if delta.Magnitude>.1 then delta.Unit else pet.root.CFrame.LookVector
	local shift=dir*math.min(step,delta.Magnitude)
	local wall=if shift.Magnitude>.01 then workspace:Blockcast(CFrame.new(pos),Vector3.new(1,1,1),shift,params) else nil
	if wall then shift=dir*math.max(0,wall.Distance-.12) end
	local nextPos=pos+shift
	local hit=workspace:Raycast(nextPos+Vector3.yAxis*8,-Vector3.yAxis*30,params)
	if hit then nextPos=Vector3.new(nextPos.X,hit.Position.Y+height,nextPos.Z) end
	pet.model:PivotTo(CFrame.lookAt(nextPos,nextPos+dir))
end
local function live(c:any,pet:Pet):boolean
	return pet.model.Parent~=nil and pet.hp.Health>0 and c.alive()
end

local function bombRun(c:any,pet:Pet,finish:Vector3)
	local start=pet.root.Position
	local flat=(finish-start)*Vector3.new(1,0,1)
	local direction=if flat.Magnitude>.01 then flat.Unit else pet.root.CFrame.LookVector
	pet.flight=start+direction*62.5
	task.spawn(function()
		local begin=clock()
		for _,distance in {100,350,600,850} do
			task.wait(math.max(0,begin+distance/1000-clock()))
			if not live(c,pet) then return end
			local point=pet.root.Position-Vector3.yAxis*7
			pet.model:SetAttribute("NagatoStrikeAt",clock())
			c.emit("BirdBombDrop",point,18.75,1.5,pet.model)
			task.delay(1.5,function() if c.alive() then c.area(point,18.75,130+c.intelligence) end end)
		end
		task.wait(math.max(0,begin+1-clock()))
		pet.flight=nil
	end)
end

local function dragon(c:any,pet:Pet,point:Vector3)
	local origin=pet.root.Position
	pet.model:SetAttribute("NagatoDragonCastAt",clock())
	local facing=Vector3.new(point.X-origin.X,0,point.Z-origin.Z)
	if facing.Magnitude>.05 then pet.model:PivotTo(CFrame.lookAt(origin,origin+facing)) end
	c.emit("DragonFlight",point,18.75,15,pet.model)
	task.spawn(function()
		for tick=1,30 do
			if not c.alive() then return end
			local pos=origin:Lerp(point,math.min(1,(tick-1)*.5*31.25/math.max(.01,(point-origin).Magnitude)))
			c.nearby(pos,18.75,function(other:Model,hp:Humanoid)
				if c.enemy(c.source,other) then Damage.Apply(c.source,hp,hp.MaxHealth*.025,"Pure") end
			end)
			task.wait(.5)
		end
	end)
end

local function shelter(c:any,pet:Pet,ally:Model)
	pet.used.Shelter=true
	c.emit("Shelter",pet.root.Position,4,.55,ally,pet.model)
	local restore=opacity(ally,10)
	ally:SetAttribute("NagatoSheltered",true)
	local expires=clock()+10
	local function release()
		if not pet.release then return end
		pet.release=nil
		restore()
		ally:SetAttribute("NagatoSheltered",nil)
		if ally.Parent and live(c,pet) then c.emit("Emerge",pet.root.Position,3,.5,ally,pet.model) end
	end
	pet.release=release
	task.spawn(function()
		while pet.release and live(c,pet) and ally.Parent and Damage.CanAct(ally)
			and clock()<expires and (ally:GetPivot().Position-pet.root.Position).Magnitude<=8 do task.wait(.1) end
		release()
	end)
end

local function enemyTower(pet:Pet):Model?
	local best=math.huge
	local target:Model?=nil
	for model,tower in Structures.GetAll() do
		if tower.kind=="Tower" and Structures.Alive(tower) and Damage.CanDamage(pet.model,model) then
			local distance=(tower.root.Position-pet.root.Position).Magnitude
			if distance<best then best=distance;target=model end
		end
	end
	return target
end

local function spawn(c:any,kind:string,rank:number,index:number?,birth:CFrame?):Pet
	local spec=specs[kind]
	local small=index~=nil
	local key=if index then kind..index else kind
	local source:Model=c.source
	local roster=rosters[source] or {};rosters[source]=roster
	local previous=roster[key]
	if previous then previous.model:Destroy() end
	local model=Rig.build(kind,small);model.Name=key
	local root=model.PrimaryPart :: BasePart
	local hp=model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local strong=kind=="RinneBird" and rank>=4
	model:SetAttribute("NagatoVisualKind",if strong then "WarBird" elseif small then "SplitHound" else kind)
	hp.MaxHealth=if small then 900 elseif strong then 1800 else spec.hp;hp.Health=hp.MaxHealth
	model:SetAttribute("NativeNagatoSummon",true);model:SetAttribute("NagatoSummonKind",kind)
	model:SetAttribute("EntityKind","Summon");model:SetAttribute("TeamId",source:GetAttribute("TeamId"));model:SetAttribute("SummonOwner",c.player.UserId)
	model:SetAttribute("SummonArmor",if strong then 8 else spec.armor);model:SetAttribute("RoundId",source:GetAttribute("RoundId"))
	local container=workspace:FindFirstChild("HeroSummons")
	if not container then container=Instance.new("Folder");container.Name="HeroSummons";container.Parent=workspace end
	local spread=if index then Vector3.new(math.cos(index*math.pi/2)*4,0,math.sin(index*math.pi/2)*4) else Vector3.zero
	model:PivotTo(if birth then birth+spread else source:GetPivot()*CFrame.new(0,1,-6));model.Parent=container
	local pet:Pet={model=model,root=root,hp=hp,kind=kind,small=small,used={}}
	rosters[source]=roster
	roster[key]=pet
	source:SetAttribute("Pet_"..key,true)
	model.Destroying:Once(function()
		Navigation.Remove(model)
		if pet.release then pet.release() end
		if roster[key]==pet then roster[key]=nil;source:SetAttribute("Pet_"..key,nil) end
		if next(roster)==nil and rosters[source]==roster then rosters[source]=nil end
	end)
	local stationary=kind=="RinneStatue" or kind=="RinnePanda"
	local bird=kind=="RinneBird"
	local chameleon=kind=="RinneChameleon"
	local walker=not stationary and not bird
	local height=spec.height*(if small then .62 else 1)
	local params=RaycastParams.new()
	params.RespectCanCollide=true
	params.FilterDescendantsInstances={container :: Instance,source}
	groundStep(pet,root.Position,height,0,params)
	if walker then Navigation.Register(model,root,hp,height) end
	local expires=clock()+(if small then 15 else spec.time)
	local attack=if small then 40 elseif strong then 50 else spec.attack
	local speed=if kind=="RinneCentipede" or kind=="RinneRhino" then 28 elseif bird then 30 elseif chameleon then 310/16 elseif kind=="RinneHound" then 350/16 else 21
	local reach=if kind=="RinneStatue" then 12.5 elseif kind=="RinneCrab" then 16 elseif bird then 350/16 else 7
	task.spawn(function()
		local target:Model?=nil
		local ally:Model?=nil
		local nextScan,nextAttack,nextBomb=0,0,0
		local strikes=0
		while live(c,pet) and clock()<expires do
			local dt=math.min(Run.Heartbeat:Wait(),.1)
			local now=clock()
			if not live(c,pet) or now>=expires then break end
			if kind=="RinneHound" and not small and (hp.Health<hp.MaxHealth or strikes>=3) then
				local birth=root.CFrame
				c.emit("HoundDivision",birth.Position,5,.75,nil)
				model:Destroy()
				for i=1,4 do spawn(c,kind,rank,i,birth) end
				break
			end
			if kind=="RinnePanda" then continue end
			if now>=nextScan then
				nextScan=now+Policy.ScanInterval
				local nearest:Model?=nil
				local distance=if kind=="RinneStatue" then 37.5 else Policy.AcquireRadius
				local allyDistance=16
				ally=nil
				c.nearby(root.Position,distance,function(other:Model,h:Humanoid,part:BasePart)
					local d=(part.Position-root.Position).Magnitude
					if c.enemy(source,other) then
						if d<=distance then nearest=other;distance=d end
					elseif chameleon and not pet.used.Shelter and d<=allyDistance and other:GetAttribute("EntityKind")=="Hero"
						and Teams.GetId(source)==Teams.GetId(other) and Damage.CanAct(other)
						and not other:GetAttribute("NagatoHidden") and h.Health<=h.MaxHealth*.3 then
						ally=other;allyDistance=d
					end
				end)
				if not target or target:GetAttribute("EntityKind")=="Tower" or not c.enemy(source,target)
					or (target:GetPivot().Position-root.Position).Magnitude>Policy.PursueRadius then
					target=nearest
					if not target and attack>0 and not stationary then target=enemyTower(pet) end
				end
				model:SetAttribute("SummonTarget",if target then target.Name else "")
			end
			local chosen=target
			if chosen and (not chosen.Parent or not Damage.CanDamage(model,chosen)) then target=nil;chosen=nil end
			if chameleon and hp.Health<hp.MaxHealth and not pet.used.Hide then
				pet.used.Hide=true
				c.emit("Camouflage",root.Position,4,.65,nil,model)
				opacity(model,15)
			end
			if small or bird then hp.Health=math.min(hp.MaxHealth,hp.Health+(if small then 500 else 1)*dt) end
			local flight=pet.flight
			if bird and flight then groundStep(pet,flight,height,62.5*dt,params) end
			if not chosen then continue end
			local part=chosen:FindFirstChild("HumanoidRootPart")
			if not part or not part:IsA("BasePart") then continue end
			local distance=(part.Position-root.Position).Magnitude
			local tower=chosen:GetAttribute("EntityKind")=="Tower"
			if not tower then
				if bird and distance<=62.5 and now>=nextBomb then
					nextBomb=now+20;bombRun(c,pet,part.Position)
				elseif kind=="RinneStatue" and distance<=37.5 and not pet.used.Dragon then
					pet.used.Dragon=true;dragon(c,pet,part.Position)
				elseif chameleon and distance<=25 and not pet.used.Tongue then
					pet.used.Tongue=true
					local travel=math.max(.04,math.ceil(math.max(0,distance*16-40)/50)*.04)
					local stun=if travel<=.4 then 3.5 elseif travel<=.8 then 3 else 2.5
					model:SetAttribute("NagatoMouthUntil",now+3.2)
					c.emit("Tongue",root.Position,0,3.2,chosen,model)
					local caught=chosen
					task.delay(travel,function()
						if live(c,pet) and c.enemy(source,caught) then
							local held=Fighters.GetOrCreate(caught);if held then Fighters.StunSpell(held,stun) end
						end
					end)
				end
			end
			local goalModel=chosen
			local goalPart=part
			local stop=reach+(if tower then math.min(part.Size.X,part.Size.Z)*.5 else 0)
			local rescue=ally
			if chameleon and rescue and rescue.Parent and not pet.used.Shelter then
				local allyRoot=rescue:FindFirstChild("HumanoidRootPart")
				if allyRoot and allyRoot:IsA("BasePart") and not rescue:GetAttribute("NagatoHidden") then
					goalModel=rescue;goalPart=allyRoot;stop=6
					if (allyRoot.Position-root.Position).Magnitude<=7 then shelter(c,pet,rescue) end
				end
			end
			local moving=(goalPart.Position-root.Position).Magnitude>stop
			if bird and moving and not pet.flight then
				groundStep(pet,goalPart.Position,height,speed*dt,params)
			elseif walker and not pet.release and ((model:GetAttribute("NagatoMouthUntil") or 0) :: number)<=now and moving and Navigation.Settle(model,source,dt) then
				local before=root.Position
				if Navigation.Step(model,source,goalModel,goalPart,stop,now,dt,speed) then
					local direction=(root.Position-before)*Vector3.new(1,0,1)
					if direction.Magnitude>.001 then root.CFrame=CFrame.lookAt(root.Position,root.Position+direction) end
				end
			elseif not moving and not pet.flight then
				local direction=(goalPart.Position-root.Position)*Vector3.new(1,0,1)
				if direction.Magnitude>.1 then root.CFrame=CFrame.lookAt(root.Position,root.Position+direction) end
			end
			if attack>0 and distance<=reach+(if tower then math.min(part.Size.X,part.Size.Z)*.5 else 0) and now>=nextAttack then
				nextAttack=now+(if kind=="RinneStatue" then 2 else 1);strikes+=1
				model:SetAttribute("NagatoStrikeAt",now)
				local victim=chosen:FindFirstChildOfClass("Humanoid")
				if victim then Damage.Apply(model,victim,attack,"Attack") end
				if kind=="RinneCrab" then c.emit("CrabFoam",part.Position,3,.48,chosen,model) end
				if not tower and kind=="RinneRhino" and not pet.used.Charge then
					pet.used.Charge=true
					local held=Fighters.GetOrCreate(chosen)
					if held then Fighters.StunSpell(held,.65) end
				end
				if (kind=="RinneHound" and not small) or kind=="RinneOx" then
					c.nearby(part.Position,if kind=="RinneOx" then 7 else 18.75,function(other:Model,h:Humanoid)
						if other~=chosen and c.enemy(source,other) then Damage.Apply(model,h,attack*.8,"Attack") end
					end)
				end
			end
		end
		if model.Parent then model:Destroy() end
	end)
	return pet
end

function Service.cast(c:any):boolean
	if not specs[c.id] then return false end
	SummoningCast.play(c.fighter,c.source:GetAttribute("NagatoGestureAt"),c.alive,function()
		return c.root.CFrame*CFrame.new(0,1,-6)
	end,c.visual,function(birth)
		spawn(c,c.id,c.rank,nil,birth)
	end)
	return true
end
return Service
