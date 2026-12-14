--!strict
export type Item = {
 Name: string, Description: string, Cost: number, Permanent: boolean,
 DamageBonus: number?, AttackBonus: number?, HealthBonus: number?, SpeedBonus: number?, DefenseBonus: number?, MagicResistance: number?,
 Throw: {Cooldown: number, Speed: number, Range: number, ClashRadius: number, Damage: number}?, Lore: string?, StrengthBonus: number?, AgilityBonus: number?, IntelligenceBonus: number?, BasicAttackReduction: number?,
 ManaBonus: number?, RegenBonus: number?, Heal: number?, Recipe: {string}?, ActiveCooldown: number?, PassiveCooldown: number?,
}
-- Gold benchmarks: HP 3.5, armor 50, flat attack 50, walk speed 100, chakra 1.5, chakra/s 130.
-- Price attack multipliers against a base hit of 10. STR/AGI/INT budgets of 125/105/100
-- include derived stats, primary attack and technique scaling on a hero who uses the attribute.
-- Value attack reduction as extra HP at 1,000 health with 65% of damage from basic attacks.
-- Components round to 5 gold. Completed recipes use 1.8x the stat budget, rounded to 25,
-- calibrated to six finished items around minute 22 at 70% last hits on one lane.
-- Cost is the total including components. Consumables use their own per-use prices.
local items: {[string]: Item} = {
 IronBlade = {Name="Кунай", Description="+15% к базовой части атаки", Cost=75, Permanent=true, DamageBonus=.15},
 GuardianArmor = {Name="Протектор Конохи", Description="+40 здоровья", Cost=140, Permanent=true, HealthBonus=40},
 SwiftBoots = {Name="Сандалии шиноби", Description="+2 к скорости бега", Cost=200, Permanent=true, SpeedBonus=2},
 ChakraPaper = {Name="Бумага чакры", Description="+45 чакры, +0,25 чакры/с", Cost=100, Permanent=true, ManaBonus=45, RegenBonus=.25},
 AnbuGuard = {Name="Наручи АНБУ", Description="+2 брони", Cost=100, Permanent=true, DefenseBonus=2},
 HealingPotion = {Name="Рамэн Ичираку", Description="Сразу восстанавливает 60 здоровья", Cost=100, Permanent=false, Heal=60},
 SageScroll = {Name="Свиток Мёбоку", Description="+90 здоровья, +100 чакры, +0,7 чакры/с", Cost=1000, Permanent=true,
  HealthBonus=90, ManaBonus=100, RegenBonus=.7, Recipe={"ChakraPaper","GuardianArmor"}},
 JoninVest = {Name="Жилет дзёнина", Description="+140 здоровья, +3 брони", Cost=1150, Permanent=true,
  HealthBonus=140, DefenseBonus=3, Recipe={"GuardianArmor","AnbuGuard"}},
 Kusanagi = {Name="Кусанаги", Description="+15% к базе атаки, +8 урона атаки, +65 чакры, +0,25 чакры/с", Cost=1100, Permanent=true,
  DamageBonus=.15, AttackBonus=8, ManaBonus=65, RegenBonus=.25, Recipe={"IronBlade","ChakraPaper"}},
 FumaShuriken = {Name="Сюрикен Фума", Description="+15% к базе атаки, +5 урона атаки, +3 к скорости бега", Cost=1125, Permanent=true,
  DamageBonus=.15, AttackBonus=5, SpeedBonus=3, Recipe={"IronBlade","SwiftBoots"}},
 AkatsukiCloak = {Name="Плащ Акацуки", Description="+3 брони, +120 чакры, +0,8 чакры/с", Cost=775, Permanent=true,
  DefenseBonus=3, ManaBonus=120, RegenBonus=.8, Recipe={"AnbuGuard","ChakraPaper"}},
 SignalWire = {Name="Катушка троса", Description="+3 урона обычной атаки", Cost=150, Permanent=true, AttackBonus=3},
 FieldFlask = {Name="Фляга разведчика", Description="+65 здоровья", Cost=230, Permanent=true, HealthBonus=65},
 WireGauntlet = {Name="Перчатка тросовика", Description="+9 урона обычной атаки, +3 брони", Cost=1075, Permanent=true,
  AttackBonus=9, DefenseBonus=3, Recipe={"SignalWire","AnbuGuard"}},
 CourierSash = {Name="Пояс гонца", Description="+100 здоровья, +4 к скорости бега", Cost=1350, Permanent=true,
  HealthBonus=100, SpeedBonus=4, Recipe={"FieldFlask","SwiftBoots"}},
 StoneWraps = {Name="Бинты каменной ладони", Cost=1075, Permanent=true, Recipe={"FieldFlask","AnbuGuard"},
  Description="+4 силы, +2 брони", Lore="Между слоями ткани зашиты тонкие каменные пластины.",
  StrengthBonus=4, DefenseBonus=2},
 ThreadRing = {Name="Кольцо возвратной нити", Cost=1575, Permanent=true, Recipe={"SignalWire","SwiftBoots"},
  Description="+4 ловкости, +5 урона обычной атаки, +2 к скорости бега", Lore="Нить проходит через паз кольца и возвращает брошенный кунай в ладонь.",
  AgilityBonus=4, AttackBonus=5, SpeedBonus=2},
 RainBeads = {Name="Чётки тихого дождя", Cost=1175, Permanent=true, Recipe={"ChakraPaper","AnbuGuard"},
  Description="+4 интеллекта, +45 чакры, +0,65 чакры/с, +2 брони", Lore="В каждой бусине спрятана полоска бумаги с печатью сосредоточения.",
  IntelligenceBonus=4, ManaBonus=45, RegenBonus=.65, DefenseBonus=2},
 EmberSeal = {Name="Печать тлеющих углей", Cost=850, Permanent=true, Recipe={"ChakraPaper","SignalWire"},
  Description="+180 чакры, +0,4 чакры/с, +3 урона обычной атаки", Lore="Медная нить замыкает контур печати вокруг угольного сердечника.",
  ManaBonus=180, RegenBonus=.4, AttackBonus=3},
 ReedLining = {Name="Тростниковый подбой", Cost=1225, Permanent=true, Recipe={"FieldFlask","AnbuGuard"},
  Description="+80 здоровья, +2 брони, −12% входящего урона обычных атак", Lore="Гибкие планки вшивают под жилет, чтобы распределить силу удара.",
  HealthBonus=80, DefenseBonus=2, BasicAttackReduction=.12},
 SealLining = {Name="Подкладка с рассеивающей печатью", Cost=130, Permanent=true, MagicResistance=10,
  Description="Снижает получаемый магический урон ещё на 10%.",
  Lore="Шиноби прячет под воротом полоску ткани. При касании чужой чакры тушь растекается по нитям."},
 MistMantle = {Name="Плащ хранителя тумана", Cost=1625, Permanent=true, Recipe={"FieldFlask","SealLining"},
  HealthBonus=160, MagicResistance=25, Description="+160 здоровья. Снижает получаемый магический урон ещё на 25%.",
  Lore="Перед боем подол смачивают из фляги. Под ударом техники по узору печати поднимается холодный пар."},
 MistTabi = {Name="Таби туманной переправы", Cost=1200, Permanent=true, Recipe={"StormTabi","SealLining"},
  SpeedBonus=2.5, ManaBonus=80, RegenBonus=.45, MagicResistance=18,
  Description="+2,5 к скорости бега, +80 чакры, +0,45 чакры/с. Снижают получаемый магический урон ещё на 18%.",
  Lore="Вторую печать вышивают вокруг щиколотки. Её нить отводит чужую чакру к мокрой подошве."},
 StormTabi = {Name="Таби грозового дозора", Cost=775, Permanent=true, Recipe={"SwiftBoots","ChakraPaper"},
  Description="+2,5 к скорости бега, +80 чакры, +0,45 чакры/с", Lore="На стельке выведена печать для переходов по мокрым ветвям.",
  SpeedBonus=2.5, ManaBonus=80, RegenBonus=.45},
 AnbuMask = {Name="Маска АНБУ", Description="+3 брони, +2,5 к скорости бега, +50 здоровья", Cost=1025, Permanent=true,
  DefenseBonus=3, SpeedBonus=2.5, HealthBonus=50, Recipe={"AnbuGuard","SwiftBoots"}},
}
-- A single finished component is credited in full. Copy its stats so buying the
-- effect preserves the build even when balance changes the component later.
local function upgrade(base: string, name: string, premium: number, effect: string, lore: string, cooldown: number?): Item
 local item = table.clone(items[base])
 item.Name = name
 item.Recipe = {base}
 item.Cost += premium
 item.Description = effect
 item.Lore = lore
 item.ActiveCooldown = cooldown
 return item
end
items.RiverShell = upgrade("ReedLining", "Панцирь речной черепахи", 900,
 "На 4 с снижает урон обычных атак клонов и призывов на 30%. КД 35 с.",
 "Разведчик затягивает боковые ремни, и пластины смыкаются вокруг рёбер.", 35)
items.ReturnKnot = upgrade("JoninVest", "Подкладка с узлом возврата", 800,
 "Захват, обездвиживание или гендзюцу дают −20% урона от героев, кроме чистого, на 2 с. КД 32 с.",
 "В вороте зашит узел чакры. Когда тело сковывает чужая техника, узел распускается.")
items.WatchBell = upgrade("AnbuMask", "Дозорный колокольчик", 650,
 "Ставит у ног звонок на 12 с. В радиусе 8 студов замедляет героя на 25% на 1,5 с. КД 30 с.",
 "Латунный колокольчик висит на разведочной нити. Её можно перебить обычным ударом.", 30)
items.SparkTanto = upgrade("Kusanagi", "Танто второй искры", 1000,
 "После прямого попадания техникой следующий удар по тому же герою за 3 с сильнее на 25%. КД 6 с.",
 "По желобку чакропроводящего лезвия пробегает искра от последней техники.")
items.SuppressionSeal = upgrade("WireGauntlet", "Печать подавления", 500,
 "Ваши атаки и техники наносят на 25% больше урона боевым клонам и призывам, кроме чистого урона.",
 "Чернила на перчатке проявляют нити чужой чакры.")
items.ReleaseBand = upgrade("StormTabi", "Браслет освобождения", 850,
 "Снимает обычное оглушение и корни. Не прерывает захват, сон или вытягивание души. КД 50 с.",
 "Движение пальцев высвобождает короткий импульс чакры.", 50)
items.DispelScroll = upgrade("SageScroll", "Свиток рассеивания", 600,
 "В радиусе 24 студов на 4 с замедляет движение и атаки видимых вражеских клонов и призывов на 40%. КД 40 с.",
 "Круг печатей ослабляет связь с призывателем.", 40)
items.SamuraiArmor = upgrade("JoninVest", "Доспех самурая", 850,
 "При атаках двух разных героев или призывов за 2 с снижает урон обычных атак от них на 15%, начиная со второго нападающего.",
 "Перекрывающиеся пластины защищают от ударов с разных сторон.")
items.ReturnKnot.PassiveCooldown = 32
items.SparkTanto.PassiveCooldown = 6
local throwOrder = {"ThrowShuriken","ThrowKunai","ThrowSenbon","ThrowTag"}
items.ThrowShuriken = {Name="Метательный сюрикен", Description="24 урона. Широкая зона перехвата встречных снарядов.", Cost=20, Permanent=false, Throw={Cooldown=3, Speed=84, Range=72, ClashRadius=2.1, Damage=24}}
items.ThrowKunai = {Name="Метательный кунай", Description="32 урона при попадании и ещё 14 от кровотечения через секунду.", Cost=25, Permanent=false, Throw={Cooldown=5, Speed=74, Range=70, ClashRadius=.85, Damage=32}}
items.ThrowSenbon = {Name="Сэнбон", Description="14 урона. Лишает цель обычной атаки на 1,2 с.", Cost=40, Permanent=false, Throw={Cooldown=8, Speed=94, Range=78, ClashRadius=.45, Damage=14}}
items.ThrowTag = {Name="Кунай с взрывной печатью", Description="Взрыв: 100 + сила + ловкость + интеллект. Враги теряют 30% скорости бега и атак на 4 с.", Cost=450, Permanent=false, Throw={Cooldown=6, Speed=60, Range=62, ClashRadius=1, Damage=100}}
export type Pick = {Id: string, Reason: string}
local function pick(id: string, reason: string): Pick
 return {Id=id, Reason=reason}
end

-- Each row is a playable six-slot inventory in purchase order. A situational
-- upgrade may consume a core item, but two core items must never do so.
local picks: {[string]: {Pick}} = {
 Itachi={
  pick("StormTabi","Скорость для выхода из боя и чакра для иллюзий."),
  pick("RainBeads","Интеллект усиливает Утакату и Цукуёми."),
  pick("SageScroll","Здоровье и чакра для затяжного боя."),
  pick("ThreadRing","Ловкость усиливает Катон и атаки."),
  pick("AkatsukiCloak","Броня и запас чакры для Сусаноо."),
  pick("MistMantle","Помогает пережить ответные техники."),
 },
 Neji={
  pick("ThreadRing","Ловкость усиливает Кайтен и каждую серию ладоней."),
  pick("StormTabi","Помогают сблизиться и дают чакру на вращение."),
  pick("SageScroll","Увеличивает запас здоровья и время работы Бьякугана."),
  pick("RainBeads","Интеллект усиливает сжигание чакры у 64 ладоней."),
  pick("ReedLining","Уменьшает урон обычных атак между вращениями."),
  pick("MistMantle","Помогает пережить ответные техники в ближнем бою."),
 },
 Guy={
  pick("StoneWraps","Сила усиливает Сенпу и Лотос. Бинты дают Гаю ещё 80 здоровья."),
  pick("FumaShuriken","Догоняй цель после отбрасывания Сенпу и бей сильнее."),
  pick("ThreadRing","Ловкость ускоряет серию ударов с нунчаками."),
  pick("ReedLining","Снижает урон ответных атак, пока ты дерёшься в упор."),
  pick("WireGauntlet","Урон атаки усиливает нунчаки, броня помогает в размене."),
  pick("MistMantle","Здоровье и защита от магии помогут пережить ответ после Лотоса."),
 },
 OrangeNinja={
  pick("StoneWraps","Сила повышает урон Расенгана и запас здоровья."),
  pick("FumaShuriken","Помогает добежать до цели с Расенганом в руке."),
  pick("SageScroll","Даёт чакру на клонов и здоровье для ближнего боя."),
  pick("SparkTanto","Ударь того же героя сразу после попадания Расенганом."),
  pick("JoninVest","Даёт броню и здоровье на время боя в упор."),
  pick("MistMantle","Помогает пережить вражеские техники при сближении."),
 },
 Sasuke={
  pick("ThreadRing","Ловкость усиливает Чидори и удары мечом."),
  pick("SparkTanto","После Чидори продолжи серию обычным ударом по той же цели."),
  pick("FumaShuriken","Позволяет догнать врага и продолжить атаку мечом."),
  pick("AkatsukiCloak","Чакра на Катон и броня для разменов на линии."),
  pick("MistMantle","Помогает пережить ответные техники после рывка."),
  pick("WireGauntlet","Усиливает удары мечом и защищает от физических атак."),
 },
 Nagato={
  pick("RainBeads","Интеллект усиливает Шинра Тенсей и увеличивает запас чакры."),
  pick("AkatsukiCloak","Восстановление чакры для долгого боя с призывами."),
  pick("MistTabi","Держи дистанцию и сохраняй чакру для отталкивания."),
  pick("SageScroll","Даёт здоровье и чакру для связки из нескольких техник."),
  pick("ReturnKnot","Снижает урон героев при захвате, пока ты не можешь оттолкнуть врага."),
  pick("WatchBell","Поставь колокольчик у ног перед долгим применением техники."),
 },
 Madara={
  pick("EmberSeal","Большой запас чакры для поддержания усиленного Катона."),
  pick("ThreadRing","Ловкость усиливает огненные волны и обычные атаки."),
  pick("RainBeads","Интеллект повышает урон обоих метеоритов Тенгай Шинсей."),
  pick("MistTabi","Меняй позицию между залпами и восстанавливай чакру."),
  pick("SparkTanto","После попадания Катоном ударь того же героя в течение 3 секунд."),
  pick("JoninVest","Добавляет здоровья и брони для боя в Сусаноо."),
 },
 Obito={
  pick("ReedLining","Снижает урон обычных ударов после выхода из Камуи."),
  pick("StoneWraps","Сила повышает урон Мокутона и даёт здоровье."),
  pick("CourierSash","Помогает сблизиться для захвата и выдержать ответный удар."),
  pick("ThreadRing","Ловкость усиливает Катон и обычные атаки."),
  pick("SageScroll","Запас чакры для нескольких техник Мокутона подряд."),
  pick("MistMantle","Защищает от магии, когда заканчивается фазирование."),
 },
 Kakashi={
  pick("StormTabi","Скорость для выхода на дистанцию Райкири и чакра для продолжения."),
  pick("ThreadRing","Ловкость повышает урон Райкири и Райдена."),
  pick("SparkTanto","После прямого попадания Райкири ударь ту же цель ещё раз."),
  pick("RainBeads","Интеллект усиливает Камуи, восстановление чакры помогает в долгом бою."),
  pick("SageScroll","Здоровье и чакра для захвата нинкэнами с последующим Райкири."),
  pick("AnbuMask","Скорость и броня помогают выйти из боя после рывка."),
 },
}
local situational: {[string]: {Pick}} = {
 Itachi={
  pick("ReedLining","Снижает урон обычных атак."),
  pick("DispelScroll","Замедляет чужих клонов."),
  pick("ReleaseBand","Помогает выйти из оглушения."),
 },
 Neji={
  pick("ReleaseBand","Если противник часто прерывает сближение контролем."),
  pick("RiverShell","Против многочисленных клонов и призывов."),
  pick("DispelScroll","Замедли вражеские призывы, чтобы выйти из окружения."),
 },
 Guy={
  pick("RiverShell","Против клонов и призывов улучши подбой и включай панцирь перед прыжком."),
  pick("ReturnKnot","Если тебя ловят в захват или гендзюцу сразу после входа в бой."),
  pick("CourierSash","Если враг держит дистанцию или не хватает здоровья на размен."),
 },
 OrangeNinja={
  pick("ReturnKnot","Улучши жилет, если тебя ловят в захват или гендзюцу."),
  pick("RiverShell","Если вражеские клоны окружают тебя при сближении."),
  pick("ThreadRing","Если противник уходит после Расенгана, догони его серией атак."),
 },
 Sasuke={
  pick("ReedLining","Против частых обычных атак в дуэлях на линии."),
  pick("ReturnKnot","Если после Чидори тебя обездвиживают и бьют всей командой."),
  pick("MistTabi","Если нужно догонять противника под огнём магических техник."),
 },
 Nagato={
  pick("RiverShell","Если клоны и призывы добираются до тебя между отталкиваниями."),
  pick("MistMantle","Против сильного магического урона с дальней дистанции."),
  pick("EmberSeal","Если чакра кончается до завершения серии призывов."),
 },
 Madara={
  pick("ReturnKnot","Улучши жилет, если во время Катона тебя часто ловят в захват."),
  pick("ReedLining","Если тебя постоянно атакуют вблизи между залпами Катона."),
  pick("MistMantle","Если вражеские техники сбивают здоровье до выхода в Сусаноо."),
 },
 Obito={
  pick("RiverShell","Улучши подбой, если после Камуи тебя окружают клоны."),
  pick("WatchBell","Если враг убегает, поставь колокольчик там, где закончится захват."),
  pick("SparkTanto","Для дуэлей, если успеваешь ударить сразу после попадания Мокутоном."),
 },
 Kakashi={
  pick("MistTabi","Улучши таби, если противник встречает твои рывки магией."),
  pick("WatchBell","Улучши маску, если враги преследуют тебя после Райкири."),
  pick("ReedLining","Если вражеский боец выигрывает размены обычными атаками."),
 },
}

-- There is no generic spell power. These attributes increase specific spells.
local magicHints: {[string]: string} = {
 StoneWraps="Сила усиливает Расенган Наруто и Мокутон Обито. У Гая тайдзюцу наносит чистый урон.",
 ThreadRing="Ловкость усиливает Чидори, Райкири и ряд техник Катона.",
 RainBeads="Интеллект усиливает пушку Асуры у Нагато и метеориты Мадары.",
 ThrowTag="Взрыв наносит магический урон по области.",
}
local groups = {"Физ. урон","Маг. урон","Чакра","Здоровье","Броня","Маг. защита","Скорость","Расходники"}
local members: {[string]: {[string]: boolean}} = {}
for _,group in groups do members[group] = {} end
for id,item in items do
 if item.AttackBonus or item.DamageBonus or item.StrengthBonus or item.IntelligenceBonus
  or item.AgilityBonus or (item.Throw and id ~= "ThrowTag") then members["Физ. урон"][id] = true end
 if magicHints[id] then members["Маг. урон"][id] = true end
 if item.ManaBonus or item.RegenBonus or item.IntelligenceBonus then members["Чакра"][id] = true end
 if item.HealthBonus or item.StrengthBonus or item.Heal then members["Здоровье"][id] = true end
 if item.DefenseBonus or item.BasicAttackReduction or item.AgilityBonus then members["Броня"][id] = true end
 if item.MagicResistance then members["Маг. защита"][id] = true end
 if item.SpeedBonus then members["Скорость"][id] = true end
 if not item.Permanent then members["Расходники"][id] = true end
end
return {
 -- sman/A0AL creates oswy. On explosion, odkt carries the AIae enemy move/attack aura.
 KunaiBlast={Radius=require("../Abilities/WorldUnits").toStuds(300), AuraLife=.6, Duration=4, SpeedMultiplier=.7},
 Situational=situational, Groups=groups, Members=members, MagicHints=magicHints,
 Items=items, Picks=picks, ThrowOrder=throwOrder, StackLimit=8, ThrowInterval=1.25, Slots=6, FullRefundSeconds=10,
 Order={"IronBlade","GuardianArmor","SwiftBoots","ChakraPaper","AnbuGuard","HealingPotion","SignalWire","FieldFlask","SealLining","WireGauntlet","CourierSash","JoninVest","SageScroll","Kusanagi","FumaShuriken","AkatsukiCloak","AnbuMask",
  "StoneWraps","ThreadRing","RainBeads","EmberSeal","ReedLining","StormTabi","RiverShell","ReturnKnot","WatchBell","SparkTanto","MistTabi","MistMantle","SuppressionSeal","ReleaseBand","DispelScroll","SamuraiArmor",table.unpack(throwOrder)},
}
