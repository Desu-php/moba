--!strict
local Plan = require(script.Parent.Parent.Game.MapSceneryPlan)
local kinds = {"Boar","Wolf","Spirit","Golem","Spider","Viper","Elder","Beast"}
-- Pack size includes the leader. Gold and XP belong to the entire group.
local profiles = {
	Boar   = {name="Кабан", count=3, hp=82, damage=8, tier=1},
	Wolf   = {name="Вожак стаи", count=4, hp=114, damage=10, tier=2},
	Spirit = {name="Дух древнего кедра", count=1, hp=245, damage=19, tier=3},
	Golem  = {name="Каменный страж", count=1, hp=265, damage=21, tier=3},
	Spider = {name="Паучиха", count=4, hp=110, damage=10, tier=2},
	Viper  = {name="Гадюка", count=3, hp=80, damage=8, tier=1},
	Elder  = {name="Древний змей", count=1, hp=3200, damage=64, tier=4},
	Beast  = {name="Запечатанный зверь", count=1, hp=6400, damage=105, tier=5},
}
local camps = {}
for i,point in Plan.Camps do
	local index=if i>12 then i-6 else (i-1)%6+1
	local kind=kinds[index]
	table.insert(camps,{Id=kind..i, Kind=kind, First=if i==13 then 300 elseif i==14 then 720 else 0,
		Offset=Vector3.new(point[1],4,point[2])})
end
-- Shorten only real cast cooldowns. Recast windows and autonomous summons keep their own timing.
local function cooldown(model:Model,now:number,seconds:number):number
	return if seconds>=1 and (model:GetAttribute("SpiritUntil") or 0)>now then seconds*.9 else seconds
end
return table.freeze({
	cooldown=cooldown,
	TeamId="Neutral", Leash=27, DetectionRange=14, AttackRange=5.5, CorpseLifetime=1,
	RespawnDelay=74, BossRespawn=300, UpdateInterval=.15, Camps=camps, Profiles=profiles,
	SealDuration=90, CaptureTime=3, ScrollDuration=65, TeamDuration=105,
})
