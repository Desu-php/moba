--!strict
local Plan = require(script.Parent.Parent.Game.MapSceneryPlan)
local Valley = require(script.Parent.Parent.Game.ValleyPlan)
local kinds = {"Leech","Centipede","Toad","Tiger","Spider","Viper","CaveSerpent","Gorilla"}
type Profile = {
	name:string, young:string?, count:number, hp:number, damage:number, tier:number,
	speed:number?, rush:number?, reach:number?, poison:number?, web:boolean?, stun:boolean?,
	seal:string?, teamBuff:string?, scale:number, barHeight:number,
}
-- Wild species, independent of hero summons. Keep each camp's economy tied to its slot.
local profiles: {[string]:Profile} = {
	Leech = {name="Гигантская пиявка", young="Малая пиявка", count=3, hp=82, damage=8, tier=1,
		rush=21, scale=1, barHeight=1.5},
	Centipede = {name="Сколопендра", young="Малая сколопендра", count=4, hp=114, damage=10, tier=2,
		speed=16, scale=1, barHeight=1.6},
	Toad = {name="Жаба с горы Мёбоку", count=1, hp=245, damage=19, tier=3,
		seal="SpiritUntil", scale=1.45, barHeight=3.6},
	Tiger = {name="Тигр Леса смерти", count=1, hp=265, damage=21, tier=3,
		seal="VitalityUntil", stun=true, scale=1.42, barHeight=4.2},
	Spider = {name="Гигантская паучиха", young="Паучок", count=4, hp=110, damage=10, tier=2,
		web=true, reach=10, scale=1, barHeight=1.6},
	Viper = {name="Змея Леса смерти", young="Змеёныш", count=3, hp=80, damage=8, tier=1,
		poison=2, scale=1, barHeight=1.8},
	CaveSerpent = {name="Змей пещеры Рюти", count=1, hp=3200, damage=64, tier=4,
		teamBuff="Renewal", poison=11, scale=1.9, barHeight=6.3},
	Gorilla = {name="Горилла с Гэнбу", count=1, hp=6400, damage=105, tier=5,
		teamBuff="Siege", stun=true, scale=2.05, barHeight=9.5},
}
type Definition = {Id:string, Kind:string, First:number, Respawn:number, Offset:Vector3}
local camps: {Definition} = {}
for i,point in Plan.Camps do
	local index=if i>12 then i-6 else (i-1)%6+1
	local kind=kinds[index]
	table.insert(camps,{Id=kind..i, Kind=kind, First=if i==13 then 300 elseif i==14 then 720 else 0,
		Respawn=if i>12 then 300 else 74,
		Offset=Vector3.new(point[1],4,point[2])})
end
-- Opposite banks of the crossing have identical camps. The fifth slot is
-- reserved for the river objective and is absent altogether in duels.
local valleyCamps: {Definition} = {}
local valleyKinds = {"Toad", "Toad", "Viper", "Viper", "CaveSerpent"}
local valleyTimers: {[string]:number} = {Toad=90, Viper=60, CaveSerpent=240}
for i,point in Valley.Camps do
	local kind = valleyKinds[i]
	table.insert(valleyCamps, {Id=kind..i, Kind=kind, First=if kind=="CaveSerpent" then 360 else 0,
		Respawn=valleyTimers[kind], Offset=Vector3.new(point[1],4,point[2])})
end
-- Shorten only real cast cooldowns. Recast windows and autonomous summons keep their own timing.
local Arena=require("../Game/ArenaRules")
local Equipment=require("../Game/EquipmentRules")
local function cooldown(model:Model,now:number,seconds:number):number
	if model:GetAttribute("Arena")==true then return Arena.cooldown(model,seconds) end
	return Equipment.recovery(seconds,(model:GetAttribute("ItemHaste") or 0) :: number,((model:GetAttribute("SpiritUntil") or 0) :: number)>now)
end
return table.freeze({
	cooldown=cooldown,
	TeamId="Neutral", Leash=27, AttackRange=5.5, BossRange=8, CorpseLifetime=1,
	AttackCooldown=1.45, Windup=.24, FirstStrikeDelay=.6,
	-- Distances are in studs. This is a shared camp budget in seconds.
	Patience=2.4, ThreatMemory=5, ChaseMargin=6, ReturnRecovery=.35, ReturnTimeout=5,
	UpdateInterval=.15, Camps=camps, ValleyCamps=valleyCamps, Profiles=profiles,
	SealDuration=90, CaptureTime=3, ScrollDuration=65, TeamDuration=105,
	ValleySealDuration=45, ValleyTeamDuration=45,
})
