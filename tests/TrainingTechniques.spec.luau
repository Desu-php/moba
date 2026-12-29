--!strict
local AI=require("../src/shared/Game/TrainingRules")
local Plan=require("../src/shared/Game/TrainingTechniques")
local Learning=require("../src/shared/Abilities/HeroAbilityProgression")
local Heroes=require("../src/shared/Config/HeroConfig")
local Kit=require("../src/shared/Abilities/SimpleAbilityKit")

local function actor(attributes:{[string]:any}):any
	return {attrs=attributes,GetAttribute=function(_,key:string) return attributes[key] end}
end
local function seat(index:number,level:number):any
	local spec=AI.heroes[index]
	local profile={Level=level,Learned={}}
	Learning.apply(profile.Learned,spec.hero,level)
	return {spec=spec,profile=profile,model=actor({Arena=index~=1}),pool={mana=500},
		values={Strength=30},hp={Health=1000,MaxHealth=1000}}
end
local human=actor({EntityKind="Hero",LifeId=1})
local clone=actor({EntityKind="Summon",SummonOwner=123,TeamId="Blue",HeroClone=true,LifeId=2})
local creep=actor({EntityKind="Minion"})
local function pick(b:any,enemy:any,distance:number,gap:number?):string?
	return (Plan.pick(b,enemy,distance,gap or distance,10))
end
local function after(b:any,id:string)
	b.model.attrs["Ready_"..id]=30
	b.combo={target=human,life=human.attrs.LifeId,id=id,expires=14}
end

-- Every allowed bot action is a real player technique. A shape-shifting
-- clone gets the same opening move as a human, including costly grabs.
for index,spec in AI.heroes do
	for _,id in spec.spells do
		assert(table.find(Heroes.Heroes[spec.hero].Abilities,id) and Kit.allowed(spec.hero,id))
	end
	for level=1,30 do
		local b=seat(index,level)
		for _,d in {3,6,12,19,30,45,60,85} do
			local id=pick(b,human,d)
			assert(id==pick(b,clone,d))
			if id then assert(Learning.unlocked(spec.hero,id,level)) end
		end
		for _,id in spec.spells do b.model.attrs["Ready_"..id]=10.0001 end
		assert(not pick(b,human,4))
	end
end

local guy=seat(1,1)
assert(pick(guy,human,25)=="GuySenpu" and not pick(guy,human,25.01))
assert(not pick(guy,creep,15) and pick(guy,creep,12)=="GuySenpu")
guy.model.attrs.Ready_GuySenpu=10
assert(pick(guy,human,5)=="GuySenpu")
guy=seat(1,4)
assert(pick(guy,human,5)=="GuyNunchaku")
after(guy,"GuyNunchaku")
assert(pick(guy,human,5)=="GuySenpu" and pick(guy,clone,5)=="GuyGate")
guy.combo.expires=9
assert(pick(guy,human,5)=="GuyGate")
after(guy,"GuyGate")
guy.model.attrs.GuyGate=1
assert(pick(guy,human,5)=="GuyOmote")
guy.hp.Health=300
assert(pick(guy,human,5)=="GuySenpu","avoid lethal recoil")

local neji=seat(2,30)
neji.pool.mana=0
assert(pick(neji,human,5)=="NejiEye") -- free in Arena only
neji.model.attrs.NejiEye=true
assert(not pick(neji,human,5))
neji.pool.mana=36
assert(pick(neji,human,5)=="Neji64" and pick(neji,clone,5)=="Neji64")
assert(pick(neji,human,10,5)=="Neji64" and pick(neji,human,10)=="NejiPalm")
after(neji,"Neji64")
assert(pick(neji,human,5)=="NejiBurst")
assert(pick(neji,clone,5)=="NejiPalm")
human.attrs.LifeId=3
assert(pick(neji,human,5)=="NejiPalm","combo must not transfer to a new life")

local zabuza=seat(3,30)
assert(pick(zabuza,human,5)=="ZabuzaMist")
after(zabuza,"ZabuzaMist")
zabuza.model.attrs.ZabuzaMist=true
assert(pick(zabuza,human,5)=="ZabuzaDragon" and pick(zabuza,clone,5)=="ZabuzaPrison")
zabuza.pool.mana=53
assert(not pick(zabuza,human,50))
zabuza.pool.mana=54
assert(pick(zabuza,human,50)=="ZabuzaDragon")
after(zabuza,"ZabuzaDragon")
assert(not pick(zabuza,human,50))
zabuza.model.attrs.ItemSaving=30
assert(pick(zabuza,human,50)=="ZabuzaWave")
assert(not pick(zabuza,human,64,58),"point casts cannot borrow target body reach")
print("Training techniques passed: legal ranks, clones, combos, range, recoil, chakra and cooldowns")
