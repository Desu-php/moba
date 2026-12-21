--!strict
local Balance = require(game:GetService("ReplicatedStorage").Shared.Config.BalanceConfig)
local Slow = require(script.Parent.KunaiSlow)
local Targeting = require(script.Parent.SummonTargeting)
local Navigation = require(script.Parent.CloneNavigation)
local Collision = require(script.Parent.SummonCollision)
local MadaraAppearance = require(script.Parent.MadaraAppearance)
local Targets = require(script.Parent.AbilityTargetService)
local packProfile = { acquire = 31.25, pursue = 42 }
local scoutProfile = { acquire = 31.25, pursue = 31.25 }
local Players=game:GetService("Players")
local Damage=require(script.Parent.DamageService)
local Fighters=require(script.Parent.FighterStateService)
local Room=require(script.Parent.ObitoKamuiRoom)
local Field={Visual=Instance.new("BindableEvent")}
local clock=function():number return workspace:GetServerTimeNow() end
local hidden:{[Model]:{parts:{[BasePart]:number},reasons:{[string]:boolean},detection:RBXScriptConnection?}}={}
local summons:{[Model]:boolean}={}
function Field.hide(model:Model,reason:string,on:boolean)
	local state=hidden[model]
	if on then
		if not state then
			state={parts={},reasons={},detection=nil :: RBXScriptConnection?}
			hidden[model]=state
			model:SetAttribute("KakashiConcealed",true)
			-- Raw NPC parts cannot be made visible by a local fade if the
			-- server already set Transparency to 1. Keep the original values
			-- while revealed, then restore the mask if the unit escapes.
			if not Players:GetPlayerFromCharacter(model) then
				local parts=state.parts
				for _,p in model:GetDescendants() do
					if p:IsA("BasePart") then parts[p]=p.Transparency end
				end
				local function refresh()
					local visible=model:GetAttribute("RevealedTo")~=nil
					for p,alpha in parts do
						if p.Parent then p.Transparency=if visible then alpha else 1 end
					end
				end
				state.detection=model:GetAttributeChangedSignal("RevealedTo"):Connect(refresh)
				refresh()
			end
		end
		state.reasons[reason]=true
	elseif state then
		state.reasons[reason]=nil
		if not next(state.reasons) then
			if state.detection then state.detection:Disconnect() end
			for p,alpha in state.parts do if p.Parent then p.Transparency=alpha end end
			hidden[model]=nil
			model:SetAttribute("KakashiConcealed",nil)
		end
	end
end
function Field.near(source:Model,point:Vector3,radius:number):{Model}
	local result:{Model}={}
	local seen:{[Model]:boolean}={}
	for _,part in workspace:GetPartBoundsInRadius(point,radius) do
		local m=part:FindFirstAncestorOfClass("Model")
		if not m or seen[m] then continue end
		seen[m]=true
		local k=m:GetAttribute("EntityKind")
		local root=m:FindFirstChild("HumanoidRootPart")
		if (k=="Hero" or k=="Minion" or k=="Summon") and root and root:IsA("BasePart") and (root.Position-point).Magnitude<=radius and not m:FindFirstChildOfClass("ForceField") and Damage.CanDamage(source,m) then table.insert(result,m) end
	end
	table.sort(result,function(a:Model,b:Model) return (a:GetPivot().Position-point).Magnitude<(b:GetPivot().Position-point).Magnitude end)
	return result
end
function Field.root(model:Model,seconds:number,selfCast:boolean?)
	if not selfCast then require(script.Parent.EquipmentEffects).control(model) end
	local key=if selfCast then "CastRootUntil" else "KakashiRootUntil"
	local finish=math.max((model:GetAttribute(key) or 0) :: number,clock()+seconds)
	model:SetAttribute(key,finish)
	Fighters.RefreshWalkSpeed(model)
	task.delay(finish-clock(),function()
		if model.Parent and model:GetAttribute(key)==finish then
			model:SetAttribute(key,nil);Fighters.RefreshWalkSpeed(model)
		end
	end)
end
function Field.hit(source:Model,target:Model,amount:number,stun:number,pure:boolean?,direct:boolean?,area:boolean?)
	local hp=target:FindFirstChildOfClass("Humanoid")
	if hp and Damage.Apply(source,hp,amount,if pure then "Pure" elseif area then "Area" else "Spell",direct)>0 and stun>0 then
		local f=Fighters.GetOrCreate(target)
		if f then Fighters.StunSpell(f,stun) end
	end
end
function Field.eyeStrike(model:Model,root:BasePart,enemy:Model,agility:number,rank:number)
 if math.random(100)>15+3*rank then return end
	local target=enemy:GetPivot().Position
	local direction=(root.Position-target)*Vector3.new(1,0,1)
	if direction.Magnitude>.01 then
		local angle=math.random()*math.pi*2
		local dest=target+Vector3.new(math.cos(angle),0,math.sin(angle))*4.375
		local params=RaycastParams.new();params.FilterDescendantsInstances={model,enemy};params.RespectCanCollide=true
		if not workspace:Blockcast(root.CFrame,root.Size*.7,dest-root.Position,params) and workspace:Raycast(dest,-Vector3.yAxis*6,params) then model:PivotTo(CFrame.lookAt(dest,target)) end
	end
	Field.hit(model,enemy,1.5*agility,0)
end
function Field.illusion(target:Model,now:number)
 local fighter=Fighters.GetOrCreate(target)
 if fighter then Fighters.Sleep(fighter,now,3,true) end
end
local transit:{[Model]:()->()}={}
function Field.dimension(source:Model,target:Model,seconds:number?):boolean
	local root=target:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or transit[target] then return false end
	local from=root.Position
	local life=target:GetAttribute("LifeId")
	local round=target:GetAttribute("RoundId")
	local release=Room.sendGuest(source,target,seconds or 8,function()
		transit[target]=nil
		if root.Parent and source.Parent and target:GetAttribute("LifeId")==life and target:GetAttribute("RoundId")==round and Damage.CanAct(target) then
			Field.Visual:Fire("KamuiArrive",source,target,root.Position)
		end
	end)
	if not release then return false end
	transit[target]=release
	Field.Visual:Fire("KamuiDepart",source,target,from)
	return true
end
local dog = require(script.Parent.KakashiHoundRig).new
local Run = game:GetService("RunService")
local Clock=require(script.Parent.SummonClock)
-- Keep authority on the server. Goals can change at AI frequency while the
-- physics solver advances and replicates the moving assembly between decisions.
local function drive(root: BasePart, speed: number): (AlignPosition, AlignOrientation)
	local socket = Instance.new("Attachment")
	socket.Name = "Locomotion"
	socket.Parent = root
	local position = Instance.new("AlignPosition")
	position.Mode = Enum.PositionAlignmentMode.OneAttachment
	position.Attachment0 = socket
	position.ApplyAtCenterOfMass = true
	position.Position = root.Position
	position.MaxVelocity = speed
	position.Responsiveness = 24
	position.MaxForce = 1000000
	position.Parent = root
	local rotation = Instance.new("AlignOrientation")
	rotation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	rotation.Attachment0 = socket
	rotation.CFrame = root.CFrame.Rotation
	rotation.Responsiveness = 20
	rotation.MaxTorque = 1000000
	rotation.Parent = root
	root.Anchored = false
	root:SetNetworkOwner(nil)
	return position, rotation
end
local function floorPosition(point: Vector3, height: number, excluded: {Instance}): Vector3
	local ray = RaycastParams.new()
	ray.FilterDescendantsInstances = excluded
	ray.RespectCanCollide = true
	local hit = workspace:Raycast(point+Vector3.yAxis*3,-Vector3.yAxis*18,ray)
	return Vector3.new(point.X,if hit then hit.Position.Y+height else point.Y,point.Z)
end
function Field.wolf(source:Model,victim:Model,agility:number,spend:(number)->(),current:()->boolean)
	local m=dog(false,2,true);m.Name="Райкири-волк"
	for _,part in m:GetChildren() do
		if not part:IsA("Part") then continue end
		local bright=part.Name=="Eye" or part.Name=="Hackle" or part.Name=="Brush"
		local dark=part.Name=="Nose" or part.Name=="Brow" or part.Name=="Lower lip"
		part.Material=if dark then Enum.Material.SmoothPlastic else Enum.Material.Neon
		part.Color=if dark then Color3.fromRGB(29,68,134) elseif bright then Color3.fromRGB(218,252,255) else Color3.fromRGB(67,148,238)
	end
	local start=source:GetPivot()
	local pos=start.Position+start.LookVector*3
	pos=floorPosition(pos,1.35,{source,victim})
	m:PivotTo(CFrame.lookAt(pos,pos+start.LookVector));m.Parent=workspace;summons[m]=true
	local wolfRoot=m.PrimaryPart :: BasePart
	local motion,turn=drive(wolfRoot,62.5)
	local hand=source:FindFirstChild("RightHand")
	local endpoint=m.PrimaryPart
	if hand and hand:IsA("BasePart") and endpoint then
		local origin=Instance.new("Attachment");origin.Parent=hand
		local neck=Instance.new("Attachment");neck.Parent=endpoint
		local tether=Instance.new("Beam");tether.Attachment0=origin;tether.Attachment1=neck
		tether.FaceCamera=true;tether.Width0=.11;tether.Width1=.19;tether.Segments=10;tether.CurveSize0=1.3;tether.CurveSize1=-1
		tether.Color=ColorSequence.new(Color3.fromRGB(179,231,255));tether.LightEmission=.9;tether.Parent=endpoint
		m.Destroying:Once(function() origin:Destroy() end)
	end
	task.spawn(function()
		local seen:{[Model]:boolean}={}
		local distance=0
		local started=clock()
		local sampled=0
		while m.Parent and current() and Damage.CanDamage(source,victim) and distance<156.25 and clock()-started<4 do
			local dt=Clock.wait(0)
			if not m.Parent then break end
			local here=wolfRoot.Position
			local target=victim:GetPivot().Position
			local delta=(target-here)*Vector3.new(1,0,1)
			if delta.Magnitude>.01 then
				local side=if math.floor((clock()-started)/.4)%2==0 then 40 else -40
				local heading=CFrame.fromAxisAngle(Vector3.yAxis,math.rad(side)):VectorToWorldSpace(delta.Unit)
				local ahead=here+heading*math.min(6,delta.Magnitude)
				motion.Position=floorPosition(ahead,1.35,{m,source,victim})
				turn.CFrame=CFrame.lookAt(Vector3.zero,heading)
			end
			distance+=(here-pos).Magnitude
			pos=here
			sampled+=dt
			if sampled>=.04 then
				local ticks=math.floor(sampled/.04)
				sampled-=ticks*.04
				spend(ticks)
				for _,enemy in Field.near(source,here,9.375) do
					if not seen[enemy] then seen[enemy]=true;Field.hit(source,enemy,350+3*agility,0) end
				end
				if seen[victim] then break end
			end
		end
		summons[m]=nil;m:Destroy()
	end)
end
local dragons: {[Model]: (number)->()}={}
Run.PreSimulation:Connect(function()
	if not next(dragons) then return end
	local now=clock()
	for m,animate in dragons do if m.Parent then animate(now) else dragons[m]=nil end end
end)
local function bindDragonBody(model: Model)
	local motion = require(game.ReplicatedStorage.Shared.Combat.WoodDragonMotion)
	local joints = assert(motion.joints(model))
	local reach = 0
	for _, joint in joints do
		local part = assert(joint.Part1)
		part:SetAttribute("WoodDragonHurtbox", true)
		part.CanQuery = true
		reach = math.max(reach, joint.C0.Position.Magnitude + part.Size.Magnitude * .5)
	end
	model:SetAttribute("MeleeBodyReach", reach)
	model:SetAttribute("DragonStrideAt", clock())
	dragons[model]=function(now) motion.animate(model,joints,now) end
	return motion
end

local function summonStrike(summon: Model, victim: Model, amount: number)
	local hp = victim:FindFirstChildOfClass("Humanoid")
	if hp then Damage.ApplyAttack(summon, hp, amount) end
end

function Field.summon(source:Model,kind:string,index:number,preferred:Model?,seconds:number,attack:number,agility:number,current:()->boolean,spawnPoint:Vector3?,summonLevel:number?,onDragonGrip:((Model,Vector3)->())?):Model?
	local wood=kind=="WoodClone"
	local dragon=kind=="WoodDragon"
	local water=kind=="ZabuzaClone"
	local copyHero=kind=="Crow" or kind=="WaterDecoy" or water
	-- U006 illusions and Uwar copy the owner's movement bonuses. H001 has its own base speed.
	local speed=if dragon then 20 else 21.67
	if copyHero then
		local base=if water then require(game.ReplicatedStorage.Shared.Config.ZabuzaStatsConfig).BaseStats.WalkSpeed
			else require(game.ReplicatedStorage.Shared.Config.ItachiStatsConfig).BaseStats.WalkSpeed
		local ownerSpeed=Fighters.GetWalkSpeed(source)
		speed=if kind=="WaterDecoy" or ownerSpeed<=0 then base else math.min(ownerSpeed,600/16)
	end
	local isClone=kind=="Clone" or wood or copyHero
	local m:Model
	if wood or dragon then
		m = Instance.new("Model")
		m.Name = if wood then "Древесный клон Мадары" else "Мокурью"
		local body = Instance.new("Part")
		body.Name = "HumanoidRootPart"
		body.Size = if wood then Vector3.new(2,2,1) else Vector3.new(2.8,2.8,4)
		body.Transparency = 1
		body.Anchored = true
		body.Parent = m
		m.PrimaryPart = body
		m:SetAttribute("SoleHeight", if wood then 2.8 else 2.1)
		if wood then
			require(script.Parent.NpcBody).wood(source,m,nil)
			m:AddTag("MadaraWoodClone")
		else
			MadaraAppearance.attach(script.Parent:WaitForChild("MadaraDragon"),m,body,CFrame.identity,1,0,"DragonJoint")
			m:AddTag("MadaraWoodDragon")
		end
	elseif isClone then
		m=require(script.Parent.NpcBody).create(source)
		m.Name="Молниевый клон"
		if copyHero then
   m.Name=if kind=="Crow" then "Карасу" else "Водяной клон"
   if not water then m:SetAttribute("ItachiClone",kind) end
  else m:SetAttribute("HeroId",nil);m:SetAttribute("KakashiLightningClone",true) end
	else m=dog(kind=="Pakkun",index) end
	local root=m:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then m:Destroy();return nil end
	m.PrimaryPart=root
	local hp=m:FindFirstChildOfClass("Humanoid") or Instance.new("Humanoid")
	hp.RequiresNeck=false;hp.BreakJointsOnDeath=false;hp.MaxHealth=if wood then 300+20*(14+math.floor(.9*((summonLevel or 1)-1))) elseif dragon then 5000 elseif isClone then math.max(1,(source:FindFirstChildOfClass("Humanoid") :: Humanoid).MaxHealth*(if water then .1 elseif copyHero then .5 else .05)) else 220
	hp.Health=hp.MaxHealth;hp.AutoRotate=false;hp.EvaluateStateMachine=false;hp.Parent=m
	for _,p in m:GetDescendants() do if p:IsA("BasePart") then p.CanCollide=false;p.Anchored=p==root end end
	m:SetAttribute("EntityKind","Summon");m:SetAttribute("KakashiSummon",if wood or dragon or copyHero then nil else true)
	m:SetAttribute("AutonomousSummon",true)
	m:SetAttribute("ObitoRealm",source:GetAttribute("ObitoRealm"))
	m:SetAttribute("RoundId",source:GetAttribute("RoundId"));m:SetAttribute("TeamId",source:GetAttribute("TeamId"))
	local owner=Players:GetPlayerFromCharacter(source)
	if owner then m:SetAttribute("SummonOwner",owner.UserId) end
	local start=if preferred and preferred.Parent then preferred:GetPivot() else source:GetPivot()
	local angle=index*math.pi*2/(if wood or water then 5 else 3)
	local offset=Vector3.new(2.2*math.cos(angle),0,2.2*math.sin(angle))
	local height=if isClone and not wood then hp.HipHeight+root.Size.Y*.5 else m:GetAttribute("SoleHeight") :: number
	local excluded: {Instance}={source,m}
	if preferred then table.insert(excluded,preferred) end
	local spawnAt=floorPosition((spawnPoint or start.Position)+(if kind=="WaterDecoy" then Vector3.zero else offset),height,excluded)
	m:PivotTo(CFrame.new(spawnAt)*start.Rotation)
	if isClone or dragon then
		local folder=workspace:FindFirstChild("HeroSummons") or Instance.new("Folder")
		folder.Name="HeroSummons";folder.Parent=workspace;m.Parent=folder
	else m.Parent=workspace end
	local motion: AlignPosition? = nil
	local turn: AlignOrientation? = nil
	Navigation.Register(m, root, hp, height)
	if wood or dragon then
		Collision.Apply(m)
		if wood then Navigation.Place(m,source,start*CFrame.Angles(0,angle,0),4.5) end
	else
		if copyHero then Collision.Apply(m) end
		motion,turn=drive(root,speed)
		if copyHero then
			hp.WalkSpeed=speed
			motion.Responsiveness=64
		end
	end
	m.Destroying:Once(function() Navigation.Remove(m) end)
	summons[m]=true
	local dragonMotion = if dragon then bindDragonBody(m) else nil
	-- WC3 A09H and A03A move 1000 units forward. A fixed, unparented destination
	-- keeps the decoy from leading enemies back to its hidden owner.
	local advance: BasePart? = nil
	if kind=="WaterDecoy" or kind=="Crow" then
		local point=Instance.new("Part")
		local heading=source:GetPivot().LookVector*Vector3.new(1,0,1)
		if heading.Magnitude<.01 then heading=-Vector3.zAxis end
		point.Position=floorPosition(spawnAt+heading.Unit*(1000/16),height,excluded)
		advance=point
		m.Destroying:Once(function() point:Destroy() end)
	end
	local advancing=advance~=nil
	local arrived=false
	local nextAttack=clock()+.5
	local nextGrip=0
	local gripUntil=0
	local ends=clock()+seconds
	local contact:RBXScriptConnection?=nil
	local exploded=false
	if kind=="Clone" then
		contact=Damage.AttackAttempt.Event:Connect(function(_:Model,target:Model)
			if target~=m or exploded or not m.Parent or not current() then return end
			exploded=true
			Field.Visual:Fire("CloneDischarge",source,m,root.Position)
			for _,foe in Field.near(source,root.Position,12.5) do Field.hit(source,foe,100+2*agility,.5) end
			m:Destroy()
		end)
	end
	task.spawn(function()
		local mover, rotation = motion, turn
		local scout = kind=="Pakkun"
		local target = preferred
		local nextScan = 0
		local lastStep = clock()
		while m.Parent and hp.Health>0 and clock()<ends and current() do
			local t=clock()
			local dt=math.clamp(t-lastStep,0,.1);lastStep=t
			if t >= nextScan then
				nextScan = t + .35
				target = Targeting.choose(source,root.Position,target,if scout then scoutProfile else packProfile)
				m:SetAttribute("SummonTarget",if target then target.Name else "")
			end
			if target and not Damage.CanDamage(source,target) then target=nil end
			local goal = if target and not scout then target else source
			-- The initial crow order is consumed by first contact. Never return to a stale waypoint.
			if kind=="Crow" and target then advancing=false end
			local dest = if advancing and not target and advance then advance else goal:FindFirstChild("HumanoidRootPart")
			if not dest or not dest:IsA("BasePart") then break end
			local delta = dest.Position-root.Position
			local stop = if goal == source then 4.5 else 4
			-- Navigation reserves a ring around every destination. Once the order has
			-- reached that ring, hold the last safe point instead of orbiting it.
			if dest==advance and not arrived and (delta*Vector3.new(1,0,1)).Magnitude<=stop then
				arrived=true
				Navigation.Stop(m)
			end
			local grounded = mover ~= nil or Navigation.Settle(m,source,dt)
			local moving = false
			local origin = root.Position
			if not (dest==advance and arrived) and t>=gripUntil and grounded and (delta.Magnitude > stop or (goal ~= source and not Targets.Visible(m,goal,origin,dest.Position))) then
				-- A physics servo brakes as it approaches its goal. Aim ahead along the
				-- checked segment, keeping the actual speed limited even during slows.
				if mover and copyHero then
					local cap=speed*Slow.multiplier(m,t)
					if math.abs(mover.MaxVelocity-cap)>.001 then mover.MaxVelocity=cap end
				end
				local lookAhead=if mover then .1 else dt
				moving = Navigation.Step(m,source,goal,dest,stop,t,lookAhead,speed,mover)
			end
			-- Keep the last ground goal at rest. Feeding the simulated root back
			-- into AlignPosition each tick accumulates vertical drift on R15.
			if mover and not moving and not copyHero then mover.Position = root.Position end
			local heading = (if moving then (if mover then mover.Position else root.Position)-origin else delta)*Vector3.new(1,0,1)
			if heading.Magnitude > .05 then
				local facing = CFrame.lookAt(Vector3.zero,heading)
				if rotation then rotation.CFrame = facing else root.CFrame = CFrame.new(root.Position)*facing end
			end
			if dragonMotion and moving ~= (m:GetAttribute("SummonMoving") == true) then
				m:SetAttribute("DragonStridePhase", assert(dragonMotion).phase(m,t))
				m:SetAttribute("DragonStrideAt", t)
			end
			if not m:GetAttribute("NpcSkin") then m:SetAttribute("SummonMoving",moving) end
			if target and t>=nextAttack then
				if scout then
					nextAttack=t+1
					local mark=Instance.new("Highlight");mark.Name="Паккун";mark.Adornee=target;mark.FillTransparency=.87;mark.OutlineColor=Color3.fromRGB(243,196,98);mark.Parent=target;game:GetService("Debris"):AddItem(mark,1)
				elseif dragon and t>=nextGrip and delta.Magnitude<=25 and Targets.Visible(m,target,root.Position,dest.Position) then
					local victim=target
					local fighter=Fighters.GetOrCreate(victim)
					if fighter then Fighters.StunSpell(fighter,Balance.DragonGrip) end
					nextGrip=t+60
					gripUntil=t+2.02
					m:SetAttribute("DragonGripUntil",gripUntil)
					nextAttack=gripUntil
					m:SetAttribute("DragonBiteAt",t)
					local notifyGrip=onDragonGrip
					if notifyGrip then notifyGrip(m,dest.Position) end
					Navigation.Place(m,source,dest.CFrame,2.5)
					local player=Players:GetPlayerFromCharacter(victim)
					local life=victim:GetAttribute("LifeId")
					if player then
						local pool=require(script.Parent.NarutoAbilityService).Get(player)
						if pool then
							local amount=(350+.05*pool.pool.maximum)/10
							task.spawn(function()
								for i=1,10 do
									task.wait(math.max(0,t+.02+.2*i-clock()))
									if not m.Parent or hp.Health<=0 or not current() or player.Character~=victim
										or victim:GetAttribute("LifeId")~=life or not Damage.CanDamage(source,victim) then return end
									pool.pool.mana=math.max(0,pool.pool.mana-amount)
									pool.nextPublish=0
								end
							end)
						end
					end
				elseif delta.Magnitude<=5 and Targets.Visible(m,target,root.Position,dest.Position) then
					if isClone then m:SetAttribute("SummonSwingAt",t)
					elseif dragon then m:SetAttribute("DragonBiteAt",t)
					else m:SetAttribute("KakashiBiteAt",t) end
					if kind=="WaterDecoy" then
      hp.Health=0
     elseif kind=="Crow" or water then
      if not water then m:SetAttribute("ItachiStrikeAt",t) end
      local victim=target
      task.delay(.23,function()
       if m.Parent and hp.Health>0 and current() and Damage.CanDamage(source,victim)
        and (root.Position-victim:GetPivot().Position).Magnitude<=6
        and Targets.Visible(m,victim,root.Position,victim:GetPivot().Position) then summonStrike(m,victim,attack) end
      end)
     elseif wood and m:GetAttribute("MadaraForm")==2 then
						m:SetAttribute("CombatLastAttackAt",t)
						m:SetAttribute("CombatAttackHitAt",t+.22)
						m:SetAttribute("CombatAttackEndsAt",t+.7)
						m:SetAttribute("CombatAttackSerial",((m:GetAttribute("CombatAttackSerial") or 0) :: number)+1)
						local victim=target
						task.delay(.22,function()
							if m.Parent and hp.Health>0 and current() and Damage.CanDamage(source,victim)
								and (root.Position-victim:GetPivot().Position).Magnitude<=6 then summonStrike(m,victim,Balance.AvatarStrike) end
						end)
					elseif wood or dragon then summonStrike(m,target,attack)
					else summonStrike(m,target,attack) end
					nextAttack=t+(if water then 2/math.clamp(1+agility*.02,1,5) elseif dragon or wood then 2 else 1)/Slow.multiplier(m,t)/((m:GetAttribute("MistAttackRate") or 1) :: number)

				end
			end
			Clock.wait(if mover and not copyHero then .12 else 1/30)
		end
		if contact then contact:Disconnect() end
		summons[m]=nil;m:Destroy()
	end)
	return m
end
function Field.reset()
	for _,release in table.clone(transit) do release() end
	for m in summons do m:Destroy() end
	for m,state in hidden do for reason in table.clone(state.reasons) do Field.hide(m,reason,false) end end
end
return Field
