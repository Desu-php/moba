--!strict
local Arena=require(game:GetService("ReplicatedStorage").Shared.Game.ArenaRules)
local Reach=require(game:GetService("ReplicatedStorage").Shared.Combat.AbilityReach)
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Damage=require(script.Parent.DamageService)
local Fighters=require(script.Parent.FighterStateService)
local Resource=require(script.Parent.NarutoAbilityService)
local Teams=require(script.Parent.TeamService)
local Pets=require(script.Parent.NagatoSummons)
local Barrier=require(script.Parent.KyuinBarrier)
local Fire=require(script.Parent.SasukeFireService)
local Paths={}
local shields:{[Model]:any}={}
local function now():number return workspace:GetServerTimeNow() end
local function chakra(pool:any,amount:number)
	pool.pool.mana=math.clamp(pool.pool.mana+amount,0,pool.pool.maximum)
	pool.nextPublish=0
end
local function reviveTargets(c:any):{Player}
	local allies={}
	for _,p in Players:GetPlayers() do
		if p~=c.player and p:GetAttribute("TeamId")==c.player:GetAttribute("TeamId") and Teams.IsParticipant(p)
			and p:GetAttribute("RoundId")==c.source:GetAttribute("RoundId") and typeof(p:GetAttribute("RespawnAt"))=="number" then table.insert(allies,p) end
	end
	return allies
end
local function drain(c:any,chosen:Model,amount:number)
	local p=Players:GetPlayerFromCharacter(chosen)
	local other=if p then Resource.Get(p) else nil
	local mana=if other then other.pool.mana else chosen:GetAttribute("Mana")
	if typeof(mana)~="number" then return end
	local taken=math.min(mana,amount)
	if other then chakra(other,-taken) else chosen:SetAttribute("Mana",mana-taken) end
	chakra(c.pool,taken)
end
function Paths.check(c:any):string?
	local id=c.id
	if id=="ReceiverThrow" and (c.source:GetAttribute("ReceiverThrowUntil") or 0)<=now() then return "Сначала активируйте стойку Куройбо"
	elseif id=="KyuinCancel" and (c.source:GetAttribute("KyuinUntil") or 0)<=now() then return "Кьюин не активен" end
	return nil
end
local function rod(source:Model,target:Model,duration:number)
	local h=target:FindFirstChildOfClass("Humanoid")
	if h and Damage.Apply(source,h,70,"Pure")>0 then
		local f=Fighters.GetOrCreate(target);if f then Fighters.StunSpell(f,duration) end
	end
end
function Paths.afterPull(c:any,chosen:Model)
	if (c.source:GetAttribute("ReceiverUntil") or 0)>now() and c.enemy(c.source,chosen) then
		c.source:SetAttribute("ReceiverGuaranteedUntil",now()+1)
	end
end
local started=false
function Paths.start(emit:(any)->())
	if started then return end;started=true
	Damage.RegisterGlobalIncoming("NagatoPanda",Pets.guard)
	Damage.RegisterGlobalIncoming("Kyuin",function(target,amount,kind)
		if ((target:GetAttribute("ShinraGuardUntil") or 0) :: number)>now() then return 0 end
		if amount<=0 or not Damage.IsMagical(kind) then return amount end
		if ((target:GetAttribute("SoulShieldUntil") or 0) :: number)>now() and target:GetAttribute("SoulChannelUntil")==target:GetAttribute("SoulShieldUntil") then return 0 end
		for source,c in shields do
			if c.alive() and ((source:GetAttribute("KyuinUntil") or 0) :: number)>now()
				and target:GetAttribute("EntityKind")=="Hero" and Teams.GetId(source)==Teams.GetId(target) and (c.root.Position-target:GetPivot().Position).Magnitude<=15.625 then
				-- Projectile interception awards chakra once when the missile is consumed.
				return 0
			end
		end
		return amount
	end)
	Damage.AttackAttempt.Event:Connect(function(source:Model,target:Model)
		if (source:GetAttribute("HeroId")=="Nagato" or source:GetAttribute("HeroId")=="Obito" or source:GetAttribute("HeroId")=="Madara") and ((source:GetAttribute("ReceiverUntil") or 0) :: number)>now()
			and ((source:GetAttribute("ReceiverRollAt") or 0) :: number)<=now() and Damage.CanDamage(source,target) and target:GetAttribute("SasukeMode")~=3 then
			source:SetAttribute("ReceiverRollAt",now()+.5)
			local guaranteed=((source:GetAttribute("ReceiverGuaranteedUntil") or 0) :: number)>now()
			source:SetAttribute("ReceiverGuaranteedUntil",nil)
			if not guaranteed and math.random()*99+1>=12 then return end
			rod(source,target,4)
			emit({kind="Nagato",id="ReceiverHit",character=source,victim=target,position=target:GetPivot().Position,radius=0,duration=4})
		end
	end)
end
function Paths.reset() table.clear(shields);Pets.reset() end

local function shoot(c:any,laser:boolean,goal:Vector3)
	local delay=if laser then 1.5 else .5
	local start:Vector3=c.root.Position+Vector3.yAxis*.55
	local flat=(goal-start)*Vector3.new(1,0,1)
	local direction=if flat.Magnitude>.01 then flat.Unit else c.root.CFrame.LookVector
	local speed=if laser then 75 else 62.5
	local range=if laser then 125 else 50
	local width=if laser then 5 else 9.375
	Fighters.LockCast(c.fighter,now()+(if laser then 2.5 else .5))
	if laser then c.emit("AsuraCharge",goal,1,delay,nil) end
	task.delay(delay,function()
		if not c.alive() then return end
		local travelled=if laser then 4.6875 else 1.25
		local origin=start+direction*travelled
		c.emit(if laser then "AsuraFlight" else "ReceiverFlight",start+direction*range,0,(range-travelled)/speed,nil)
		while travelled<range and c.alive() do
			local dt=Run.Heartbeat:Wait()
			if not c.alive() then return end
			local step=math.min(range-travelled,speed*dt)
			local first:Model?=nil
			local nearest=math.huge
			c.nearby(origin+direction*step*.5,width+step*.5,function(model:Model,_,root:BasePart)
				if not c.enemy(c.source,model) then return end
				local along=math.clamp((root.Position-origin):Dot(direction),0,step)
				if (root.Position-origin-direction*along).Magnitude<=width and along<nearest then first=model;nearest=along end
			end)
			local target=first :: Model?
			local endPoint=origin+direction*(if target then nearest else step)
			if laser and Barrier.absorb(c.source,origin,endPoint) then break end
			if target then
				local point=endPoint
				if laser then
					c.emit("AsuraBeam",point,25,.3,nil)
					local level=c.profile.Level
					c.area(point,25,100*(if level>=15 then 3 elseif level>=8 then 2 else 1)+2*c.intelligence)
				else
					c.nearby(point,width,function(other:Model)
						if c.enemy(c.source,other) then rod(c.source,other,2);c.emit("ReceiverHit",point,0,2,other) end
					end)
				end
				break
			end
			travelled+=step;origin+=direction*step
		end
	end)
end
function Paths.soulCombo(c:any,chosen:Model)
	local mode=c.source:GetAttribute("SoulMode") or 0
	if mode==0 then return end
	if mode==2 and (c.source:GetAttribute("Ready_KyuinShield") or 0)<=now() and c.pool.pool.mana>=100 then
		chakra(c.pool,-100)
		c.source:SetAttribute("Ready_KyuinShield",now()+Arena.cooldown(c.source,61))
		c.source:SetAttribute("SoulShieldUntil",c.source:GetAttribute("SoulChannelUntil"))
		c.emit("KyuinShield",c.root.Position,0,4,nil)
	end
	if (c.source:GetAttribute("Ready_ShuraCannon") or 0)>now() or c.pool.pool.mana<120 then return end
	chakra(c.pool,-120);c.source:SetAttribute("Ready_ShuraCannon",now()+Arena.cooldown(c.source,40))
	local channel=c.source:GetAttribute("SoulChannelUntil")
	c.emit("AsuraCharge",chosen:GetPivot().Position,1,2,nil)
	task.delay(2,function()
		if not c.alive() or not c.enemy(c.source,chosen) or channel~=c.source:GetAttribute("SoulChannelUntil") then return end
		local origin=c.root.CFrame
		for _,offset in {85,225,375} do
			local point=origin.Position+origin.LookVector*(offset/16)
			c.emit("AsuraBeam",point,150/16,.3,nil)
			c.nearby(point,150/16,function(model:Model,h:Humanoid)
				if c.enemy(c.source,model) then
					Damage.Apply(c.source,h,50+15*c.profile.Level+2*c.intelligence,nil,true)
					local f=Fighters.GetOrCreate(model);if f then Fighters.StunSpell(f,2) end
				end
			end)
		end
	end)
end
function Paths.cast(c:any):boolean
	local id=c.id
	if id=="RainTiger" then
		local center=c.root.Position;local token=now();c.source:SetAttribute("RainTigerAt",token)
		c.emit(id,center,c.radius,c.spell.duration,nil)
		task.spawn(function()
			while c.alive() and now()-token<c.spell.duration and c.source:GetAttribute("RainTigerAt")==token do
				local sensed=false
				c.nearby(center,c.radius,function(model:Model)
					if model:GetAttribute("EntityKind")=="Hero" and Teams.IsEnemy(c.source,model) and model:GetAttribute("ObitoRealm")==c.source:GetAttribute("ObitoRealm") then
						model:SetAttribute("ForestRevealUntil",now()+1)
						model:SetAttribute("BrushHidden",nil)
						if c.enemy(c.source,model) then sensed=true end
					end
				end)
				if sensed then c.source:SetAttribute("RainSensedAt",now()) end
				task.wait(.65)
			end
		end)
	elseif id=="ReceiverStance" then
		c.source:SetAttribute("ReceiverThrowUntil",now()+11)
		c.source:SetAttribute("ReceiverUntil",now()+15)
		c.emit(id,c.root.Position,0,15,nil)
	elseif id=="ReceiverThrow" or id=="ShuraCannon" then
		if id=="ReceiverThrow" then c.source:SetAttribute("ReceiverThrowUntil",nil) end
		shoot(c,id=="ShuraCannon",c.point+Vector3.yAxis*1.4)
	elseif id=="KyuinCancel" then
		if c.fighter.castLockUntil==c.source:GetAttribute("KyuinUntil") then Fighters.LockCast(c.fighter,0) end
		c.source:SetAttribute("KyuinUntil",0);shields[c.source]=nil
	elseif id=="KyuinShield" or id=="KyuinDrain" then
		Fire.Extinguish(c.root.Position,100/16)
		local deadline=now()+4;c.source:SetAttribute("KyuinUntil",deadline)
		Fighters.LockCast(c.fighter,deadline)
		c.emit(id,c.root.Position,15.625,4,c.victim)
		if id=="KyuinShield" then
			shields[c.source]=c
			local close=Barrier.open(c.source,{root=c.root,active=function()
				return shields[c.source]==c and c.alive()==true and c.source:GetAttribute("KyuinUntil")==deadline and now()<deadline
			end,reward=function()
				chakra(c.pool,100);c.emit("ChakraAbsorbed",c.root.Position,3,.4,c.source)
			end})
			task.delay(4,function() close();if shields[c.source]==c then shields[c.source]=nil end end)
		else
			task.spawn(function()
				for _=1,4 do
					if c.source:GetAttribute("KyuinUntil")~=deadline or not c.alive() or not c.enemy(c.source,c.victim)
						or Reach.distance(c.victim,c.victim:GetPivot().Position-c.root.Position)>25 then break end
					drain(c,c.victim,150+c.profile.Level);task.wait(1)
				end
				if c.source:GetAttribute("KyuinUntil")==deadline then
					c.source:SetAttribute("KyuinUntil",0)
					if c.fighter.castLockUntil==deadline then Fighters.LockCast(c.fighter,0) end
				end
			end)
		end
	elseif id=="SoulMode" then c.source:SetAttribute("SoulMode",((c.source:GetAttribute("SoulMode") or 0)+1)%3)
	elseif id=="RinneRebirth" then
		Fighters.LockCast(c.fighter,now()+2.33);c.emit(id,if (c.source:GetAttribute("NarakaUntil") or 0)>now() then c.source:GetAttribute("NarakaPosition") else c.root.Position,18,2.33,nil)
		task.delay(2.33,function()
			if not c.alive() then return end
			if c.source:GetAttribute("Arena") then
				-- No allies in free-for-all. The uninterrupted ritual restores the caster.
				local hp=c.fighter.humanoid
				hp.Health=math.min(hp.MaxHealth,hp.Health+.45*hp.MaxHealth)
				return
			end
			for _,p in reviveTargets(c) do
				if p.Parent==Players and p:GetAttribute("RespawnAt") and p:GetAttribute("TeamId")==Teams.GetId(c.source) then
					Teams.RequestHeroSpawn(p)
				end
			end
			c.fighter.humanoid.Health=0
		end)
	else return Pets.cast(c) end
	return true
end
return Paths
