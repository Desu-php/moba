--!strict
export type Item = {
 Stack:boolean?, Supply:boolean?,
 Power:number?, Tempo:number?, Critical:number?, Drain:number?, Pierce:number?, Breach:number?,
 Haste:number?, Tenacity:number?, Recovery:number?, Wound:number?, Farm:number?,
 Name: string, Description: string, Cost: number, Permanent: boolean,
 DamageBonus: number?, AttackBonus: number?, HealthBonus: number?, SpeedBonus: number?, DefenseBonus: number?, MagicResistance: number?,
 Throw: {Cooldown: number, Speed: number, Range: number, ClashRadius: number, Damage: number}?, Lore: string?, StrengthBonus: number?, AgilityBonus: number?, IntelligenceBonus: number?, BasicAttackReduction: number?,
 ManaBonus: number?, RegenBonus: number?, Heal: number?, Recipe: {string}?, ActiveCooldown: number?, PassiveCooldown: number?,
}
-- Prices include all ingredients. Only the finished item's attributes are equipped.
local items: {[string]: Item} = {}
local order: {string} = {}
local function put(id:string,name:string,cost:number,stats:{[string]:any},recipe:{string}?,effect:string?)
 local parts: {string} = {}
 for _,pair in {
  {"StrengthBonus","силы"},{"AgilityBonus","ловкости"},{"IntelligenceBonus","интеллекта"},
  {"AttackBonus","к атаке"},{"Tempo","% базовой скорости атак"},{"Critical","% крита ×1,65"},
  {"Drain","% вампиризма атак"},{"Pierce","% пробивания брони"},{"Power","% силы техник"},
  {"Breach","% пробивания маг. защиты"},{"Haste","% сокращения КД"},
  {"HealthBonus","здоровья"},{"DefenseBonus","брони"},{"MagicResistance","% маг. защиты"},
  {"ManaBonus","чакры"},{"RegenBonus","чакры/с"},{"Recovery","здоровья/с"},
  {"SpeedBonus","к бегу"},{"Tenacity","% стойкости к оглушению"},
  {"Wound","% подавления лечения на 3 с"},{"Farm","% урона крипам и лесу, кроме боссов"},
 } do
  local value=stats[pair[1]]
  if value then table.insert(parts,"+"..value..(if pair[2]:sub(1,1)=="%" then "" else " ")..pair[2]) end
 end
 if stats.BasicAttackReduction then table.insert(parts,"−"..math.round(stats.BasicAttackReduction*100).."% урона от атак") end
 if effect then table.insert(parts,effect) end
 stats.Name=name
 stats.Cost=cost
 stats.Recipe=recipe
 stats.Description=table.concat(parts," · ")
 stats.Permanent=not (stats.Heal or stats.Supply)
 stats.Stack=stats.Supply
 items[id]=stats :: any
 table.insert(order,id)
end

-- Starter items and specialist components.
put("IronBlade","Кунай шиноби",75,{AttackBonus=4})
put("GuardianArmor","Протектор Конохи",100,{HealthBonus=55})
put("SwiftBoots","Сандалии шиноби",165,{SpeedBonus=2})
put("ChakraPaper","Бумага чакры",80,{ManaBonus=60,RegenBonus=.5})
put("AnbuGuard","Наручи АНБУ",100,{DefenseBonus=3})
put("SignalWire","Катушка троса",180,{Tempo=12})
put("FieldFlask","Фляга разведчика",225,{HealthBonus=75,Recovery=1.5})
put("SealLining","Подкладка с печатью",150,{MagicResistance=10})
put("FocusInk","Чернила концентрации",100,{Power=5})
put("RedCord","Алый шнур",275,{StrengthBonus=5})
put("SilkCord","Шёлковый шнур",275,{AgilityBonus=5})
put("Jade","Нефритовая бусина",275,{IntelligenceBonus=5})
put("Clock","Песочные часы",260,{Haste=5})
put("Fang","Клык рыси",300,{Critical=12})
put("Leech","Кровавая нить",285,{Drain=7})
put("Shard","Осколок печати",240,{Breach=12})

-- General gear. The next tier retains the complete stat line of its base.
put("SageScroll","Свиток Мёбоку",1025,{HealthBonus=175,ManaBonus=180,RegenBonus=2,Haste=7},{"ChakraPaper","GuardianArmor"})
put("JoninVest","Жилет дзёнина",1025,{HealthBonus=275,DefenseBonus=6},{"GuardianArmor","AnbuGuard"})
put("Kusanagi","Кусанаги",1125,{AttackBonus=19,Power=9,ManaBonus=90,RegenBonus=1},{"IronBlade","ChakraPaper"})
put("FumaShuriken","Сюрикен Фума",1110,{AttackBonus=14,Tempo=22,SpeedBonus=3},{"IronBlade","SwiftBoots"})
put("AkatsukiCloak","Плащ Акацуки",950,{DefenseBonus=5,ManaBonus=220,RegenBonus=3,Power=10},{"AnbuGuard","ChakraPaper"})
put("WireGauntlet","Перчатка тросовика",990,{AttackBonus=15,Tempo=24,DefenseBonus=5},{"SignalWire","AnbuGuard"})
put("CourierSash","Пояс гонца",985,{HealthBonus=185,SpeedBonus=4,Recovery=3},{"FieldFlask","SwiftBoots"})
put("StoneWraps","Бинты каменной ладони",1125,{StrengthBonus=11,DefenseBonus=4,Power=12},{"RedCord","AnbuGuard"})
put("ThreadRing","Кольцо возвратной нити",1175,{AgilityBonus=10,AttackBonus=8,SpeedBonus=2,Power=10},{"SilkCord","SwiftBoots"})
put("RainBeads","Чётки тихого дождя",1150,{IntelligenceBonus=11,Power=16,RegenBonus=2,Haste=6},{"Jade","FocusInk"})
put("EmberSeal","Печать тлеющих углей",1075,{ManaBonus=240,RegenBonus=1.5,Power=20},{"ChakraPaper","FocusInk"})
put("ReedLining","Тростниковый подбой",1080,{HealthBonus=180,DefenseBonus=4,BasicAttackReduction=.15,Recovery=2},{"FieldFlask","AnbuGuard"})
put("MistMantle","Плащ хранителя тумана",1350,{HealthBonus=240,MagicResistance=25,Recovery=3},{"FieldFlask","SealLining"})
put("StormTabi","Таби грозового дозора",755,{SpeedBonus=3,ManaBonus=115,RegenBonus=1,Haste=7},{"SwiftBoots","ChakraPaper"})
put("MistTabi","Таби туманной переправы",1220,{SpeedBonus=3,ManaBonus=115,RegenBonus=1,Haste=7,MagicResistance=18,Tenacity=15},{"StormTabi","SealLining"})
put("AnbuMask","Маска АНБУ",920,{DefenseBonus=5,SpeedBonus=3,HealthBonus=135,Tenacity=10},{"AnbuGuard","SwiftBoots"})

local function upgrade(itemId:string,base: string, name: string, premium: number, effect: string, lore: string, cooldown: number?): Item
 local item = table.clone(items[base])
 item.Name = name
 item.Recipe = {base}
 item.Cost += premium
 item.Description = effect
 item.Lore = lore
 item.ActiveCooldown = cooldown
 table.insert(order,itemId)
 return item
end
items.RiverShell = upgrade("RiverShell","ReedLining", "Панцирь речной черепахи", 410,
 "На 4 с снижает урон обычных атак клонов и призывов на 30%. КД 35 с.",
 "Разведчик затягивает боковые ремни, и пластины смыкаются вокруг рёбер.", 35)
items.ReturnKnot = upgrade("ReturnKnot","JoninVest", "Подкладка с узлом возврата", 500,
 "Захват, обездвиживание или гендзюцу дают −20% урона от героев, кроме чистого, на 2 с. КД 32 с.",
 "В вороте зашит узел чакры. Когда тело сковывает чужая техника, узел распускается.")
items.WatchBell = upgrade("WatchBell","AnbuMask", "Дозорный колокольчик", 350,
 "Ставит у ног звонок на 12 с. В радиусе 8 студов замедляет героя на 25% на 1,5 с. КД 30 с.",
 "Латунный колокольчик висит на разведочной нити. Её можно перебить обычным ударом.", 30)
items.SparkTanto = upgrade("SparkTanto","Kusanagi", "Танто второй искры", 575,
 "После прямого попадания техникой следующий удар по тому же герою за 3 с сильнее на 25%. КД 6 с.",
 "По желобку чакропроводящего лезвия пробегает искра от последней техники.")
items.SuppressionSeal = upgrade("SuppressionSeal","WireGauntlet", "Печать подавления", 500,
 "Ваши атаки и техники наносят на 25% больше урона боевым клонам и призывам, кроме чистого урона.",
 "Чернила на перчатке проявляют нити чужой чакры.")
items.ReleaseBand = upgrade("ReleaseBand","StormTabi", "Браслет освобождения", 535,
 "Снимает обычное оглушение и корни. Не прерывает захват, сон или вытягивание души. КД 50 с.",
 "Движение пальцев высвобождает короткий импульс чакры.", 50)
items.DispelScroll = upgrade("DispelScroll","SageScroll", "Свиток усмирения", 425,
 "В радиусе 24 студов на 4 с замедляет движение и атаки видимых вражеских клонов и призывов на 40%. КД 40 с.",
 "Круг печатей ослабляет связь с призывателем.", 40)
items.SamuraiArmor = upgrade("SamuraiArmor","JoninVest", "Доспех самурая", 435,
 "При атаках двух разных героев или призывов за 2 с снижает урон обычных атак от них на 15%, начиная со второго нападающего.",
 "Перекрывающиеся пластины защищают от ударов с разных сторон.")
items.ReturnKnot.PassiveCooldown = 32
items.SparkTanto.PassiveCooldown = 6
-- Attacks, farming and sustain.
put("TigerClaw","Коготь тигра",1390,{AttackBonus=19,Critical=26},{"Fang","IronBlade"})
put("Falcon","Перья сокола",1275,{Tempo=34,Critical=18,SpeedBonus=1.5},{"SignalWire","Fang"})
put("RedFang","Багровый клык",1460,{AttackBonus=16,Drain=18,HealthBonus=110},{"Leech","IronBlade"})
put("Breaker","Клинок раскола",1450,{AttackBonus=22,Pierce=40},{"IronBlade","SilkCord"})
put("Hunt","Коса жатвы",925,{AttackBonus=12,Tempo=15,Farm=38},{"IronBlade","SignalWire"})
put("Thorn","Колючая цепь",1125,{Tempo=21,AttackBonus=14,Wound=40},{"SignalWire","IronBlade"})
put("Duel","Пояс дуэлянта",1350,{StrengthBonus=9,Tempo=26,Drain=10},{"RedCord","Leech"})
put("Crescent","Серп полумесяца",1580,{Critical=20,AttackBonus=16,Pierce=25},{"Fang","SilkCord"})

-- Techniques and chakra.
put("SunScript","Свиток полуденного солнца",1580,{Power=31,IntelligenceBonus=8},{"FocusInk","Jade"})
put("VoidInk","Чернила пустоты",1330,{Power=16,Breach=38},{"Shard","FocusInk"})
put("Hourglass","Часы Песка",1375,{Power=14,Haste=16,ManaBonus=125},{"Clock","FocusInk"})
put("Cinder","Пепельная метка",1140,{Power=15,Wound=40,RegenBonus=1},{"FocusInk","ChakraPaper"})
put("Thunder","Свиток грома",1490,{Power=20,AgilityBonus=11,Haste=6},{"SilkCord","FocusInk"})
put("Mountain","Печать горы",1475,{Power=18,StrengthBonus=12,HealthBonus=75},{"RedCord","FocusInk"})
put("DeepWell","Чаша глубин",1180,{IntelligenceBonus=8,ManaBonus=360,RegenBonus=5,Haste=6},{"Jade","ChakraPaper"})
put("WildFire","Огненный оберег",955,{Power=12,Farm=35,ManaBonus=125},{"ChakraPaper","FocusInk"})
put("Eclipse","Затмение",1690,{Power=13,Breach=25,ActiveCooldown=45},{"Shard","FocusInk"},"На 5 с +20% силы техник (предел 100%). КД 45 с.")

-- Defence and initiation.
put("Bastion","Панцирь горного духа",1450,{HealthBonus=420,Recovery=7},{"GuardianArmor","FieldFlask"})
put("Fort","Сталь Железной страны",1500,{DefenseBonus=14,HealthBonus=180},{"AnbuGuard","GuardianArmor"})
put("Will","Узел несгибаемой воли",1240,{Tenacity=30,HealthBonus=205,MagicResistance=12},{"SealLining","GuardianArmor"})
put("Dawn","Мантия рассвета",1350,{MagicResistance=20,Power=14,IntelligenceBonus=6},{"Jade","SealLining"})
put("Mirror","Зеркало воздаяния",1580,{DefenseBonus=8,HealthBonus=180,ActiveCooldown=35},{"AnbuGuard","FieldFlask"},"4 с возвращает героям 30% полученного от атак урона магией. КД 35 с.")
put("Barrier","Печать убежища",1525,{HealthBonus=220,ActiveCooldown=40,Tenacity=15},{"GuardianArmor","RedCord"},"На 3 с −45% входящего урона, кроме чистого. КД 40 с.")
put("Tempest","Сандалии тайфуна",1120,{SpeedBonus=3,Tempo=22,ActiveCooldown=24},{"SwiftBoots","SignalWire"},"Ускорение бега на 45% на 3 с. КД 24 с.")
put("Chase","Лента преследования",1230,{SpeedBonus=3,AgilityBonus=8,Haste=8},{"SwiftBoots","SilkCord"})
put("Pulse","Громовой узел",1365,{Power=10,HealthBonus=165,ActiveCooldown=32},{"FocusInk","GuardianArmor"},"Враги в радиусе 17 бегут на 35% медленнее 2 с. КД 32 с.")

-- Team items. Shared effects refresh instead of multiplying.
put("Sanctuary","Свиток полевого медика",1480,{Haste=10,RegenBonus=2,ActiveCooldown=42},{"Clock","ChakraPaper"},"Лечит героев на 12% макс. здоровья раз в 8 с. Радиус 26, КД 42 с.")
put("Banner","Знамя союза",1460,{DefenseBonus=6,HealthBonus=160,ActiveCooldown=38},{"AnbuGuard","GuardianArmor"},"Герои рядом получают −22% урона, кроме чистого, на 5 с. Радиус 26, КД 38 с.")
put("March","Барабан наступления",1300,{Tempo=22,SpeedBonus=2,ActiveCooldown=35},{"SignalWire","SwiftBoots"},"Союзникам рядом +25% бега на 5 с. Радиус 26, КД 35 с.")
put("Oath","Клятва стража",1210,{HealthBonus=245,Haste=10,Recovery=3},{"Clock","FieldFlask"})
put("SageBand","Повязка отшельника",1230,{DefenseBonus=6,IntelligenceBonus=9,Haste=9},{"Jade","AnbuGuard"})
put("ColdStar","Холодная звезда",1530,{Power=12,AttackBonus=16,Breach=25},{"Shard","IronBlade"})

-- The four supplies use inventory charges, never the projectile path.
put("HealingPotion","Рамэн Ичираку",45,{Heal=145},nil,"Сразу восстанавливает 145 здоровья при покупке.")
put("Herbs","Лечебные травы",65,{Supply=true,ActiveCooldown=25},nil,"Восстанавливают 120 здоровья. КД 25 с.")
put("Smoke","Дым скорости",55,{Supply=true,ActiveCooldown=20},nil,"На 3 с ускоряет бег на 30%. КД 20 с.")
put("Clay","Глиняная пластина",75,{Supply=true,ActiveCooldown=30},nil,"На 3 с −25% урона, кроме чистого. КД 30 с.")
put("Oil","Масло фокуса",85,{Supply=true,ActiveCooldown=32},nil,"На 6 с +15% силы техник. КД 32 с.")
local throwOrder = {"ThrowShuriken","ThrowKunai","ThrowSenbon","ThrowTag"}
items.ThrowShuriken = {Name="Метательный сюрикен", Description="24 урона. Широкая зона перехвата встречных снарядов.", Cost=20, Permanent=false, Throw={Cooldown=3, Speed=84, Range=72, ClashRadius=2.1, Damage=24}}
items.ThrowKunai = {Name="Метательный кунай", Description="32 урона при попадании и ещё 14 от кровотечения через секунду.", Cost=25, Permanent=false, Throw={Cooldown=5, Speed=74, Range=70, ClashRadius=.85, Damage=32}}
items.ThrowSenbon = {Name="Сэнбон", Description="14 урона. Лишает цель обычной атаки на 1,2 с.", Cost=40, Permanent=false, Throw={Cooldown=8, Speed=94, Range=78, ClashRadius=.45, Damage=14}}
items.ThrowTag = {Name="Кунай с взрывной печатью", Description="Взрыв: 100 + сила + ловкость + интеллект. Враги теряют 30% скорости бега и атак на 4 с.", Cost=450, Permanent=false, Throw={Cooldown=6, Speed=60, Range=62, ClashRadius=1, Damage=100}}
for _,id in throwOrder do
 items[id].Stack=true
 table.insert(order,id)
end

export type Build = {
 Id: string, Name: string, Description: string,
 Items: {string}, Situational: {string},
}

local narutoCounters = table.freeze({"ReturnKnot","SuppressionSeal","Barrier"})
local sasukeCounters = table.freeze({"ReleaseBand","ReedLining","Cinder"})
local guyCounters = table.freeze({"RiverShell","ReleaseBand","Thorn"})
local meleeCounters = table.freeze({"RiverShell","ReleaseBand","Mirror"})
local nagatoCounters = table.freeze({"RiverShell","Barrier","Cinder"})
local madaraCounters = table.freeze({"ReturnKnot","SuppressionSeal","Will"})
local kakashiCounters = table.freeze({"ReleaseBand","WatchBell","MistMantle"})
local itachiCounters = table.freeze({"DispelScroll","ReleaseBand","Mirror"})

-- First entry is the default. IDs are stable within a hero and independent of display order.
local builds: {[string]: {Build}} = {
 OrangeNinja={
  {
   Id="melee", Name="Ближний бой",
   Description="Сближайся, чередуй техники с ударами и восстанавливай здоровье в бою.",
   Items={"StoneWraps","FumaShuriken","SparkTanto","Duel","TigerClaw","MistMantle"},
   Situational=narutoCounters,
  },
  {
   Id="rasengan", Name="Расенган",
   Description="Усиль Расенган и пробивай магическую защиту цели.",
   Items={"Mountain","EmberSeal","Hourglass","VoidInk","SunScript","MistTabi"},
   Situational=narutoCounters,
  },
 },
 Sasuke={
  {
   Id="sword", Name="Меч",
   Description="Быстрые удары мечом, критический урон и пробивание брони.",
   Items={"ThreadRing","SparkTanto","TigerClaw","RedFang","Breaker","Falcon"},
   Situational=sasukeCounters,
  },
  {
   Id="chidori", Name="Чидори",
   Description="Усиль Чидори и чаще повторяй комбинации техник.",
   Items={"Thunder","RainBeads","VoidInk","Hourglass","Eclipse","MistTabi"},
   Situational=sasukeCounters,
  },
 },
 Guy={
  {
   Id="combo", Name="Серия ударов",
   Description="Частые критические удары и восстановление здоровья от атак.",
   Items={"StoneWraps","FumaShuriken","RedFang","TigerClaw","Falcon","Breaker"},
   Situational=guyCounters,
  },
  {
   Id="gates", Name="Врата",
   Description="Запас здоровья и стойкость к оглушению для боя во Вратах.",
   Items={"Mountain","Duel","Will","Bastion","WireGauntlet","Barrier"},
   Situational=guyCounters,
  },
 },
 Zabuza={
  {
   Id="ambush", Name="Засада",
   Description="Сильные удары из засады и пробивание брони.",
   Items={"Mountain","Duel","RedFang","MistTabi","TigerClaw","Breaker"},
   Situational=meleeCounters,
  },
  {
   Id="water_prison", Name="Водяная тюрьма",
   Description="Больше здоровья и чакры для повторного захвата цели.",
   Items={"Thunder","Hourglass","MistMantle","Bastion","DeepWell","Will"},
   Situational=meleeCounters,
  },
 },
 Neji={
  {
   Id="palms", Name="Ладони",
   Description="Ускорь серию ударов ладонями и удерживай цель в ближнем бою.",
   Items={"ThreadRing","Duel","TigerClaw","Falcon","MistTabi","RedFang"},
   Situational=meleeCounters,
  },
  {
   Id="kaiten", Name="Кайтен",
   Description="Сократи перезарядку Кайтена и переживи ответные атаки.",
   Items={"Thunder","Mountain","Hourglass","MistMantle","Oath","DeepWell"},
   Situational=meleeCounters,
  },
 },
 Nagato={
  {
   Id="gravity", Name="Гравитация",
   Description="Запас чакры и сила техник для серий притяжений и отталкиваний.",
   Items={"RainBeads","EmberSeal","Hourglass","SunScript","DeepWell","Will"},
   Situational=nagatoCounters,
  },
  {
   Id="support", Name="Поддержка",
   Description="Прикрывай союзников, восстанавливай их здоровье и замедляй врагов.",
   Items={"SageBand","StormTabi","Banner","Sanctuary","MistMantle","WatchBell"},
   Situational=nagatoCounters,
  },
 },
 Madara={
  {
   Id="katon", Name="Катон",
   Description="Усиль огненные техники и пробивай магическую защиту врагов.",
   Items={"EmberSeal","Thunder","VoidInk","Hourglass","Dawn","MistTabi"},
   Situational=madaraCounters,
  },
  {
   Id="susanoo", Name="Сусаноо",
   Description="Чередуй техники с ударами Сусаноо. Броня поможет выдержать ответные атаки.",
   Items={"ThreadRing","AkatsukiCloak","SparkTanto","RedFang","Fort","Falcon"},
   Situational=madaraCounters,
  },
  {
   Id="sustain", Name="Затяжной бой",
   Description="Высокий запас чакры, восстановление ресурсов и контроль противников. Эффективна против клонов, призывов и в продолжительных сражениях.",
   Items={"AkatsukiCloak","DeepWell","MistTabi","DispelScroll","Thunder","VoidInk"},
   Situational={"RiverShell","SuppressionSeal","MistMantle","Fort","Cinder"},
  },
 },
 Obito={
  {
   Id="initiation", Name="Инициация",
   Description="Врывайся первым, замедляй врагов и прикрывай союзников.",
   Items={"ReedLining","Mountain","MistTabi","Pulse","Banner","Bastion"},
   Situational=meleeCounters,
  },
  {
   Id="ambush", Name="Засада",
   Description="Сблизься с целью и закрепи попадание техникой усиленным ударом.",
   Items={"Thunder","SparkTanto","Mountain","Hourglass","ColdStar","Tempest"},
   Situational=meleeCounters,
  },
 },
 Kakashi={
  {
   Id="raikiri", Name="Райкири",
   Description="Усиль Райкири и подкрепи его ударом после попадания.",
   Items={"Thunder","SparkTanto","Hourglass","VoidInk","SunScript","MistTabi"},
   Situational=kakashiCounters,
  },
  {
   Id="pursuit", Name="Преследование",
   Description="Догоняй цель, чаще атакуй и ускоряй союзников.",
   Items={"Chase","WireGauntlet","RedFang","TigerClaw","ColdStar","March"},
   Situational=kakashiCounters,
  },
 },
 Itachi={
  {
   Id="illusions", Name="Иллюзии",
   Description="Усиль техники и успей провести серию атак, пока враг под контролем.",
   Items={"RainBeads","Hourglass","SunScript","Dawn","Eclipse","MistTabi"},
   Situational=itachiCounters,
  },
  {
   Id="sustain", Name="Затяжной бой",
   Description="Восполняй чакру, лечи союзников и выдерживай долгие сражения.",
   Items={"AkatsukiCloak","DeepWell","Thunder","Sanctuary","Will","Oath"},
   Situational=itachiCounters,
  },
 },
}
local tips: {[string]:string}={
 StoneWraps="Усиль техники и здоровье перед входом в ближний бой.",
 ThreadRing="Ловкость усиливает удары и техники. Скорость поможет догнать цель.",
 RainBeads="Интеллект, сила техник и восстановление для первых разменов.",
 Thunder="Усиль техники от ловкости и сократи время до следующего применения.",
 EmberSeal="Начни с бумаги или чернил для первой серии техник.",
 Hunt="Для быстрого фарма обычными атаками.",
 WildFire="Для зачистки лагерей и волн техниками.",
 ReleaseBand="Против оглушения и корней. Не снимает захваты и сон.",
 Thorn="Против вампиризма и лечения.",
 Cinder="Против сильного лечения. Наноси урон техниками, чтобы ослабить его.",
 VoidInk="Пробей магическую защиту. Чистому урону пробивание не нужно.",
 Breaker="Против высокой брони.",
 SuppressionSeal="Против массовых призывов.",
 RiverShell="Против физических атак клонов и призывов.",
 MistMantle="Против большого магического урона.",
 Fort="Против физического урона.",
 Mirror="Против серий обычных атак.",
 ReturnKnot="Защита, когда тебя ловят в контроль.",
 SparkTanto="После попадания техникой ударь ту же цель в течение 3 с.",
 Barrier="Включи перед основной серией атак противника.",
}
local function advice(id: string): string
 local item=assert(items[id],id)
 return tips[id] or (if item.ActiveCooldown then "Активный предмет. Используй клавишу слота или нажми на значок."
  elseif item.Power then "Для усиления техник. Чистый урон получает половину бонуса."
  elseif item.Tempo or item.Critical then "Усиль непрерывную серию обычных атак."
  elseif item.MagicResistance then "Защита от магии при сближении."
  elseif item.Drain then "Восстанавливай здоровье ударами по героям."
  elseif item.Haste then "Чаще применяй техники в затяжном бою."
  else "Выдержи ответную комбинацию противника.")
end
local groups={"Физ. урон","Маг. урон","Чакра","Здоровье","Броня","Маг. защита","Скорость","Расходники","Активные","Поддержка","Фарм","Контроль"}
local members: {[string]: {[string]: boolean}} = {}
local hints:{[string]:string}={}
for _,key in groups do members[key]={} end
for id,v in items do
 if v.AttackBonus or v.Tempo or v.Critical or v.Pierce or v.Drain or v.AgilityBonus or v.StrengthBonus or (v.Throw and id~="ThrowTag") then members["Физ. урон"][id]=true end
 if v.Power or v.Breach or id=="ThrowTag" or id=="Oil" then
  members["Маг. урон"][id]=true
  hints[id]=if id=="ThrowTag" then "Магический урон по площади." else "Сила техник до +100%. Половина бонуса для чистого урона. Пробивание действует только на магию."
 end
 if v.ManaBonus or v.RegenBonus or v.IntelligenceBonus or v.Haste then members["Чакра"][id]=true end
 if v.HealthBonus or v.StrengthBonus or v.Recovery or v.Heal or v.Drain or id=="Herbs" then members["Здоровье"][id]=true end
 if v.DefenseBonus or v.BasicAttackReduction or v.AgilityBonus then members["Броня"][id]=true end
 if v.MagicResistance then members["Маг. защита"][id]=true end
 if v.SpeedBonus or id=="Smoke" then members["Скорость"][id]=true end
 if not v.Permanent then members["Расходники"][id]=true end
 if v.ActiveCooldown or v.Throw then members["Активные"][id]=true end
 if v.Farm then members["Фарм"][id]=true end
 if v.Tenacity or v.Wound or table.find({"WatchBell","Pulse","DispelScroll","ReleaseBand","ReturnKnot","ThrowTag","ThrowSenbon"},id) then members["Контроль"][id]=true end
 if table.find({"Sanctuary","Banner","March","Pulse","DispelScroll","WatchBell","Thorn","Cinder"},id) then members["Поддержка"][id]=true end
end
return {
 KunaiBlast={Radius=require("../Abilities/WorldUnits").toStuds(300), AuraLife=.6, Duration=4, SpeedMultiplier=.7},
 Builds=builds, advice=advice, Groups=groups, Members=members, MagicHints=hints,
 Items=items, ThrowOrder=throwOrder, StackLimit=8, ThrowInterval=1.25, Slots=6, FullRefundSeconds=10, Order=order,
}
