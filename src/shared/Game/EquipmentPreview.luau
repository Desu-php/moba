--!strict
local Items = require("../Config/ItemConfig")
local Progression = require("./ProgressionRules")
local Combat=require("../Config/CombatConfig")
local Attack=require("../Combat/BasicAttackRules")
local HeroesStats:{[string]:Progression.Configuration}={
 OrangeNinja=require("../Config/NarutoStatsConfig").Progression,
 Sasuke=require("../Config/SasukeStatsConfig").Progression,
 Madara=require("../Config/MadaraStatsConfig"), Obito=require("../Config/ObitoStatsConfig"),
 Guy=require("../Config/GuyStatsConfig"), Zabuza=require("../Config/ZabuzaStatsConfig"), Neji=require("../Config/NejiStatsConfig"),
 Kakashi=require("../Config/KakashiStatsConfig"), Nagato=require("../Config/NagatoStatsConfig"),
 Itachi=require("../Config/ItachiStatsConfig"),
}
-- Compare the actual post-recipe inventory, including removed ingredients and caps.
local function preview(hero:string,level:number,owned:{[string]:boolean},id:string):string
 local config=HeroesStats[hero]
 if not config or not Items.Items[id].Permanent or owned[id] then return "" end
 local calc=Progression.configure(config,Items.Items)
 local p=calc.new()
 p.Level=math.max(1,level)
 p.Owned=table.clone(owned)
 local a=calc.stats(p)
 calc.equip(p.Owned,id)
 local b=calc.stats(p)
 local profile=Combat.Profiles[hero]
 local function dps(v:Progression.Stats):number
  local primary=if hero=="Guy" or hero=="Zabuza" or hero=="OrangeNinja" then v.Strength elseif hero=="Nagato" then v.Intelligence else v.Agility
  local hit=profile.Damage+primary+v.AttackDamageBonus+profile.DamageDice*(profile.DamageSides+1)/2
  local rate,lo,hi=Attack.summary(profile,Attack.speed(profile,v.Agility,v.Tempo))
  return rate*hit*(lo+hi)/2*(1+.0065*v.Critical)
 end
 local parts:{string}={}
 local function delta(label:string,x:number,y:number,suffix:string)
  if math.abs(y-x)>.001 and #parts<3 then table.insert(parts,string.format("%s %g→%g%s",label,math.round(x*10)/10,math.round(y*10)/10,suffix)) end
 end
 delta("Чакра/с",a.ManaRegen,b.ManaRegen,"")
 delta("Экономия",a.Saving,b.Saving,"%")
 delta("Техники",a.Power,b.Power,"%")
 delta("Урон/с",dps(a),dps(b),"")
 delta("HP",a.MaxHealth,b.MaxHealth,"")
 delta("Броня",a.Defense,b.Defense,"")
 delta("Маг. защ.",a.MagicResistance,b.MagicResistance,"%")
 delta("Чакра",a.MaxMana,b.MaxMana,"")
 delta("КД −",a.Haste,b.Haste,"%")
 delta("Бег",a.WalkSpeed,b.WalkSpeed,"")
 return table.concat(parts,"  ·  ")
end
return preview
