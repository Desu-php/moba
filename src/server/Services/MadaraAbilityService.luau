--!strict
local Artifact=require(script.Parent.EquipmentEffects)
local GearPrice=require(game.ReplicatedStorage.Shared.Game.EquipmentRules)
local Balance = require(game:GetService("ReplicatedStorage").Shared.Config.BalanceConfig)
local forestCooldown=require(game:GetService("ReplicatedStorage").Shared.Config.JungleConfig).cooldown
local Run=game:GetService("RunService")
local Shared=game.ReplicatedStorage.Shared
local Reach=require(Shared.Combat.AbilityReach)
local D=require(Shared.Abilities.MadaraDefinitions)
local Kit=require(Shared.Abilities.SimpleAbilityKit)
local NagatoDefs=require(Shared.Abilities.NagatoDefinitions)
local Nagato=require(script.Parent.NagatoAbilityService)
local Resources=require(script.Parent.NarutoAbilityService)
local Combat=require(script.Parent.CombatService)
local Stats=require(script.Parent.CharacterStatsService)
local Fighters=require(script.Parent.FighterStateService)
local Damage=require(script.Parent.DamageService)
local Progress=require(script.Parent.HeroProgressionService)
local Field=require(script.Parent.KakashiField)
local Katon=require(script.Parent.MadaraKatonService)
local Spells=require(script.Parent.MadaraField)
local Barrier=require(script.Parent.MadaraBarrier)
local Appearance=require(script.Parent.MadaraAppearance)
local Service={Visual=Instance.new("BindableEvent")}
local active:{[Model]:any}={}
local function clock():number return workspace:GetServerTimeNow() end
local function valid(s:any):boolean
	return active[s.model]==s and s.player.Character==s.model and s.model:GetAttribute("HeroId")=="Madara"
		and s.model:GetAttribute("LifeId")==s.life and s.model:GetAttribute("RoundId")==s.round and Damage.CanAct(s.model)
end
local function remove(model:Model,name:string)
	local item=model:FindFirstChild(name)
	if item then item:Destroy() end
end
local function equipAvatar(model:Model,form:number)
	local folder=Instance.new("Folder");folder.Name="MadaraAvatar"
	local body=model:FindFirstChild("HumanoidRootPart") :: BasePart
	local asset=if form==1 then "MadaraRibs" elseif form==2 then "MadaraSusanoo" else "MadaraPerfect"
	folder:SetAttribute("AvatarForm",form)
	Appearance.attach(script.Parent:WaitForChild(asset),folder,body,
		CFrame.new(0,if form==3 then 7.95 elseif form==2 then 3.7 else .55,0),1,if form==1 then .23 else .29,
		if form>=2 then "AvatarJoint" else nil)
	folder.Parent=model
end
local function setForm(s:any,form:number,agi:number)
	local model=s.model
	remove(model,"MadaraAvatar")
	model:SetAttribute("MadaraForm",form)
	local fighter=Fighters.Get(model)
	if fighter then Fighters.SetAttackProfile(fighter,if form==3 then "MadaraPerfectSusanoo" elseif form==2 then "MadaraSusanoo" else "Madara") end
	s.formUntil=if form>=2 then clock()+30 else 0
	if form==0 then Stats.SetLayer(model,"MadaraForm",nil);return end
	equipAvatar(model,form)
	Stats.SetLayer(model,"MadaraForm",{health=if form==3 then 700 else 0,armor=if form==3 then 90 else 0,
		attack=if form==3 then 300 elseif form==2 then .5*agi else .2*agi,speed=if form==3 then 30/16 else 0})
end
local function closeEye(s:any)
	s.model:SetAttribute("MadaraEye",nil)
	if (s.model:GetAttribute("MadaraForm") or 0)~=0 then setForm(s,0,0) end
end
local function clear(s:any)
	active[s.model]=nil
	local close: (()->())?=s.closeBarrier
	if close then close() end
	closeEye(s)
	s.model:SetAttribute("GunbaiGuardUntil",nil)
	s.model:SetAttribute("MadaraRecovery",nil)
	s.model:SetAttribute("MadaraBusyUntil",nil)
	s.model:SetAttribute("MadaraClip",nil)
	s.model:SetAttribute("MadaraClipAt",nil)
end
local function state(player:Player,model:Model):any
	local s=active[model]
	if s and (s.life~=model:GetAttribute("LifeId") or s.round~=model:GetAttribute("RoundId")) then clear(s);s=nil end
	if not s then
		s={model=model,player=player,life=model:GetAttribute("LifeId"),round=model:GetAttribute("RoundId"),trees={},
			formUntil=0,counterUntil=0,guardUntil=0,upkeep=0,busy=0}
		active[model]=s
	end
	return s
end
function Service.Capture(_p:Player,model:Model):any
	local s=active[model]
	if not s then return nil end
	return {eye=model:GetAttribute("MadaraEye"),form=model:GetAttribute("MadaraForm") or 0,
		formUntil=s.formUntil,counterUntil=s.counterUntil,recovery=model:GetAttribute("MadaraRecovery"),upkeep=s.upkeep}
end
function Service.Resume(player:Player,f:Fighters.Fighter,saved:any)
	local m=f.character
	local s=state(player,m)
	local now=clock()
	s.upkeep=saved.upkeep
	m:SetAttribute("MadaraEye",saved.eye)
	if saved.recovery then s.healAt=now+.25; m:SetAttribute("MadaraRecovery",true) end
	if saved.counterUntil>now then
		s.counterUntil,s.guardUntil=saved.counterUntil,saved.counterUntil
		m:SetAttribute("GunbaiGuardUntil",s.guardUntil)
	end
	if saved.eye and saved.form>0 and (saved.formUntil==0 or saved.formUntil>now) then
		setForm(s,saved.form,Stats.Get(player).Agility)
		s.formUntil=saved.formUntil
	end
end
function Service.Ready(player:Player):{[string]:number}
	local ready:{[string]:number}={}
	local model=player.Character
	if model then for id in D.Spells do ready[id]=(model:GetAttribute("Ready_"..D.cooldownKey(id)) or 0) :: number end end
	return ready
end
function Service.Reset()
	for _,s in table.clone(active) do clear(s) end
end
function Service.Start()
	Combat.SetHeroHandlers("Madara",function(fighter,target)
		local s=active[fighter.character]
		if s and valid(s) and s.model:GetAttribute("MadaraEye") and target:GetAttribute("EntityKind")~="Tower" and target:GetAttribute("EntityKind")~="Base" then
			local profile=Progress.Get(s.player)
			if profile then
				local agi=Stats.Get(s.player).Agility
				Field.eyeStrike(s.model,fighter.root,target,agi,profile.Learned.MadaraEye or 0)
				if s.model:GetAttribute("MadaraForm")==3 and s.cleaveSwing~=fighter.logic.attackSerial then
					s.cleaveSwing=fighter.logic.attackSerial
					if math.random(4)==1 then
						local point=target:GetPivot().Position
						Service.Visual:Fire({kind="Madara",id="Wave",character=s.model,origin=fighter.root.Position,position=point,duration=.45,at=clock(),life=s.life})
						for _,enemy in Field.near(s.model,point,15.625) do Field.hit(s.model,enemy,150+agi,.6) end
					end
				end
			end
		end
		return false
	end,function(fighter)
		local s=active[fighter.character]
		return not s or (s.busy<=clock() and not fighter.character:GetAttribute("MadaraGuardActive") and s.counterUntil<=clock())
	end)
	Damage.RegisterIncoming("Madara",function(model,amount,kind,attacker)
		local s=active[model]
		if not s then return amount end
		if model:GetAttribute("MadaraGuardActive") then return 0 end
		if kind=="Pure" then return amount end
		if s.counterUntil>clock() and kind~="Reflected" and model~=attacker then
			local a=model:GetPivot().Position
			local delta=(attacker:GetPivot().Position-a)*Vector3.new(1,0,1)
			local center=a+(if delta.Magnitude>.01 then delta.Unit else model:GetPivot().LookVector)*15.625
			Service.Visual:Fire({kind="Madara",id="FanReturn",character=model,origin=a,position=center,duration=.42,at=clock(),life=s.life})
			local reflected=math.floor(amount)
			if delta.Magnitude>.01 then
				local root=model:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then root.CFrame=CFrame.lookAlong(root.Position,delta.Unit) end
			end
			task.defer(function()
				if not valid(s) then return end
				for _,enemy in Field.near(model,center,31.25) do
					local hp=enemy:FindFirstChildOfClass("Humanoid")
					if hp then Damage.Apply(model,hp,reflected,"Reflected") end
				end
			end)
			return amount-.99*reflected
		end
		local form=(model:GetAttribute("MadaraForm") or 0) :: number
		if amount<=0 or form==0 then return amount end
		local pool=Resources.Get(s.player)
		if not pool or pool.pool.mana<=20 then return amount end
		local incoming=math.floor(amount)
		pool.pool.mana=math.max(0,pool.pool.mana-incoming*.2);pool.nextPublish=0
		local profile=Progress.Get(s.player)
		local block=Balance.susanooBlock(amount,if profile then profile.Level else 1,form)
		return amount*(1-block)
	end)
	Run.Heartbeat:Connect(function(dt)
		for model,s in active do
			if not valid(s) then clear(s);continue end
			local now=clock()
			if s.formUntil>0 and now>=s.formUntil then setForm(s,0,0) end
			if s.guardUntil>0 and now>=s.guardUntil then s.guardUntil=0;model:SetAttribute("GunbaiGuardUntil",nil) end
			if model:GetAttribute("MadaraRecovery") and now>=s.healAt then
				local profile=Progress.Get(s.player)
				local pool=Resources.Get(s.player)
				local hp=model:FindFirstChildOfClass("Humanoid")
				while now>=s.healAt and profile and pool and hp do
					s.healAt+=.25
					local rank=math.clamp(math.floor((profile.Level-10)/2)+1,1,5)
					local cost=({40,70,100,130,100})[rank]*.25
					if hp.Health>=hp.MaxHealth or pool.pool.mana<=cost then model:SetAttribute("MadaraRecovery",nil);break end
					hp.Health=math.min(hp.MaxHealth,hp.Health+5*rank*require(game.ReplicatedStorage.Shared.Game.EquipmentRules).healing(model,now))
					pool.pool.mana-=cost;pool.nextPublish=0
				end
			end
			s.upkeep+=dt
			if s.upkeep<1 then continue end
			local ticks=math.floor(s.upkeep);s.upkeep-=ticks
			local pool=Resources.Get(s.player)
			local profile=Progress.Get(s.player)
			if not pool or not profile then continue end
			if model:GetAttribute("MadaraEye") then
				local cost=ticks*((if model:GetAttribute("Arena") then 0 elseif (profile.Learned.MadaraEye or 0)>=3 then 12 else 10)+(if model:GetAttribute("MadaraForm")==1 then 4 else 0))
				pool.pool.mana=math.max(0,pool.pool.mana-cost);pool.nextPublish=0
				if pool.pool.mana<=0 and cost>0 then closeEye(s) end
			end

		end
	end)
end
function Service.TryCast(player:Player,id:string,now:number,value:any):(boolean,string)
	local model=player.Character
	local profile=Progress.Get(player)
	local pool=Resources.Get(player)
	local spell=D.Spells[id]
	if not model or model:GetAttribute("HeroId")~="Madara" or not profile or not pool or not spell then return false,"Unavailable" end
	local f=Fighters.GetOrCreate(model)
	local s=state(player,model)
	if not f or not Fighters.CanStartAbility(f)
		or (id~="KyuinCancel" and (f.castLockUntil or 0)>now) or s.busy>now then return false,"Busy" end
	local eye=model:GetAttribute("MadaraEye")==true
	local form=(model:GetAttribute("MadaraForm") or 0) :: number
	local gate=D.gate(id,form)
	if gate then return false,gate end
	local rank=profile.Learned[spell.line] or 0
	if rank<1 then return false,"Unlearned" end
	local noCD=Run:IsStudio() and player:GetAttribute("DeveloperNoCooldown")==true
	local openEye=Kit.eyeActivation("Madara",id,rank,eye)
	if openEye and not noCD and ((model:GetAttribute("Ready_MadaraEye") or 0) :: number)>now then return false,"Cooldown" end
	local function commitEye()
		if not openEye then return end
		model:SetAttribute("MadaraEye",true)
		model:SetAttribute("Ready_MadaraEye",if noCD then now else now+forestCooldown(model,now,openEye.cd))
	end
	if NagatoDefs.Spells[id] then
		local ok,reason=Nagato.TryCast(player,id,now,value,if openEye then openEye.mana else 0)
		if ok then
			commitEye()
			model:SetAttribute("MadaraClip",id);model:SetAttribute("MadaraClipAt",now)
		end
		return ok,reason
	end
	local key="Ready_"..D.cooldownKey(id)
	if not noCD and ((model:GetAttribute(key) or 0) :: number)>now then return false,"Cooldown" end
	id=D.fireVariant(id,rank,GearPrice.budget(model,pool.pool.mana))
	spell=D.Spells[id]
	local avatars: {Model} = {}
	if id=="MadaraSusanoo" and profile.Level>=20 then
		for _,clone in game:GetService("CollectionService"):GetTagged("MadaraWoodClone") do
			if clone:IsA("Model") and clone:GetAttribute("SummonOwner")==player.UserId
				and clone:GetAttribute("MadaraForm")~=2 and Damage.CanAct(clone) then
				table.insert(avatars,clone)
			end
		end
		end
	local cost=D.cost(id,rank,pool.pool.maximum,eye or model:GetAttribute("Arena")==true,#avatars)
	cost=GearPrice.price(model,id,cost)
	if not D.canPay(id,pool.pool.mana,cost,pool.pool.maximum) then return false,"Mana" end
	local origin=f.root.Position
	local point=origin
	local victim:Model?=nil
	if spell.target=="Enemy" then
		if typeof(value)~="Instance" then return false,"Target" end
		local target=value :: Instance
		if not target:IsA("Model") or not Damage.CanDamage(model,target)
			or target:FindFirstChildOfClass("ForceField") or not table.find({"Hero","Minion","Summon"},tostring(target:GetAttribute("EntityKind"))) then return false,"Target" end
		victim=target;point=target:GetPivot().Position
	elseif spell.target=="Point" then
		if typeof(value)~="Vector3" then return false,"Target" end
		point=value
	elseif value~=nil then return false,"Target" end
	if not (Reach.distance(victim,point-origin)<=spell.range/16) then return false,"Range" end
	local delta=(point-origin)*Vector3.new(1,0,1)
	local dir=if delta.Magnitude>.01 then delta.Unit else f.root.CFrame.LookVector
	local stats=Stats.Get(player)
	local function alive():boolean return valid(s) end
	local interrupted=false
	local function still():boolean
		interrupted=interrupted or not alive() or f.logic.mode=="Stunned" or (f.sleep~=nil and f.sleep.active) or (f.root.Position-origin).Magnitude>=1.25
		return not interrupted
	end
	local function spend(amount:number):boolean
		if pool.pool.mana<amount then return false end
		pool.pool.mana-=amount;pool.nextPublish=0;return true
	end
	local function emit(effect:string,from:Vector3,to:Vector3,duration:number,token:string?)
		Service.Visual:Fire({kind="Madara",id=effect,character=model,victim=victim,origin=from,position=to,duration=duration,at=clock(),life=s.life,token=token})
	end
	if not spend(cost) then return false,"Mana" end
	commitEye()
	local cd=if id=="GunbaiGuard" then 110-10*rank else spell.cd
	model:SetAttribute(key,if noCD then now else now+forestCooldown(model,now,cd))
	if Artifact.cast(model,id,cost,now,victim) then return true,"Accepted" end
	model:SetAttribute("MadaraClip",id)
	model:SetAttribute("MadaraClipAt",now)
	if form>=2 and (id=="SwordWaves" or id=="SwordCleave") then
		model:SetAttribute("MadaraAvatarCast",id)
		model:SetAttribute("MadaraAvatarCastAt",now)
	end
	if delta.Magnitude>.01 then f.root.CFrame=CFrame.lookAt(origin,origin+dir) end
	if id=="MadaraEye" then
		if eye then closeEye(s) else model:SetAttribute("MadaraEye",true) end
	elseif id=="MadaraIllusion" then Field.illusion(victim :: Model,now)
	elseif id=="GunbaiGuard" or id=="UchihaReturn" then
		if id=="UchihaReturn" then
			s.counterUntil=now+3;s.guardUntil=s.counterUntil
			Fighters.LockCast(f,s.counterUntil)
		else
			s.guardUntil=now+1.5+.5*rank
			local close: (()->())?=s.closeBarrier
			if close then close() end
			s.closeBarrier=Barrier.open(f,s.guardUntil)
		end
		model:SetAttribute("GunbaiGuardUntil",s.guardUntil)
	elseif id=="CellRecovery" then s.healAt=now+.25; model:SetAttribute("MadaraRecovery",if model:GetAttribute("MadaraRecovery") then nil else true)
	elseif id=="SusanooBones" then setForm(s,if form==1 then 0 else 1,stats.Agility)
	elseif id=="MadaraSusanoo" then
		setForm(s,2,stats.Agility)
		for _,clone in avatars do
			task.delay(1,function()
				if not alive() or not clone.Parent or not Damage.CanAct(clone) then return end
				clone:SetAttribute("MadaraForm",2)
				clone:SetAttribute("SummonArmor",10)
				require(script.Parent.NpcBody).wood(model,clone,equipAvatar)
			end)
		end
	elseif id=="PerfectSusanoo" then
		s.busy=now+3;Fighters.LockCast(f,s.busy)
		task.delay(3,function() if still() and model:GetAttribute("MadaraEye") then setForm(s,3,stats.Agility) end end)
	elseif spell.line=="MadaraFire" then
		local channel=id~="AshConceal"
		local finish=now+spell.duration
		if channel then s.busy=finish end
		local function finishChannel()
			if active[model]==s and s.busy==finish and model:GetAttribute("MadaraClipAt")==now then
				s.busy=0
				model:SetAttribute("MadaraBusyUntil",nil)
				model:SetAttribute("MadaraClip",nil)
			end
		end
		Katon.cast({id=id,now=now,model=model,player=player,round=s.round,realm=model:GetAttribute("ObitoRealm"),
			fighter=f,state=s,origin=origin,dir=dir,agi=stats.Agility,rank=rank,alive=alive,still=still,
			drain=function(amount:number) return pool.pool.mana>=10 and spend(amount) end,
			emit=emit,finishChannel=finishChannel})
	else
		local channel=if id=="WoodClones" then 2 elseif id=="TengaiShinsei" then 3.4 elseif id=="FlowerForest" then 7 else 0
		if channel>0 then
			s.busy=now+channel
			if id=="TengaiShinsei" or id=="WoodClones" then Fighters.LockCast(f,s.busy) end
			local untilAt=s.busy
			task.spawn(function()
				while s.busy==untilAt and clock()<untilAt and still() do task.wait(.1) end
				if s.busy==untilAt then s.busy=0;model:SetAttribute("MadaraBusyUntil",nil) end
			end)
		end
		Spells.cast({id=id,now=now,model=model,state=s,fighter=f,spell=spell,origin=origin,point=point,dir=dir,victim=victim,
			rank=rank,form=form,str=stats.Strength,agi=stats.Agility,level=profile.Level,int=stats.Intelligence,
			alive=alive,still=still,spend=spend,emit=emit,closeEye=function() closeEye(s) end})
	end
	model:SetAttribute("MadaraBusyUntil",s.busy)
	if id=="CellRecovery" then
		if model:GetAttribute("MadaraRecovery") then Service.Visual:Fire({kind="HeroCastSound",character=model,id=id}) end
	elseif not ((id=="MadaraEye" and eye) or (id=="SusanooBones" and form==1)) then
		-- id already reflects the affordable Katon variant. Clones never send their own callout.
		Service.Visual:Fire({kind="HeroCastAudio",character=model,clip=id})
	end
	return true,"Cast"
end
return Service
