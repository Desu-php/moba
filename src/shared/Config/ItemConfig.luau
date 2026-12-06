--!strict
export type Item = {
 Name: string, Description: string, Cost: number, Permanent: boolean,
 DamageBonus: number?, AttackBonus: number?, HealthBonus: number?, SpeedBonus: number?, DefenseBonus: number?,
 ManaBonus: number?, RegenBonus: number?, Heal: number?, Recipe: {string}?,
}
-- Cost is the total value, including both components. IDs of the original equipment stay stable.
local items: {[string]: Item} = {
 IronBlade = {Name="Кунай", Description="+15% к базовой части атаки", Cost=200, Permanent=true, DamageBonus=.15},
 GuardianArmor = {Name="Протектор Конохи", Description="+40 здоровья", Cost=200, Permanent=true, HealthBonus=40},
 SwiftBoots = {Name="Сандалии шиноби", Description="+2 к скорости бега", Cost=150, Permanent=true, SpeedBonus=2},
 ChakraPaper = {Name="Бумага чакры", Description="+45 чакры, +0,25 чакры/с", Cost=100, Permanent=true, ManaBonus=45, RegenBonus=.25},
 AnbuGuard = {Name="Наручи АНБУ", Description="+2 брони", Cost=100, Permanent=true, DefenseBonus=2},
 HealingPotion = {Name="Рамэн Ичираку", Description="Сразу восстанавливает 60 здоровья", Cost=100, Permanent=false, Heal=60},
 SageScroll = {Name="Свиток Мёбоку", Description="+90 здоровья, +100 чакры, +0,7 чакры/с", Cost=580, Permanent=true,
  HealthBonus=90, ManaBonus=100, RegenBonus=.7, Recipe={"ChakraPaper","GuardianArmor"}},
 JoninVest = {Name="Жилет дзёнина", Description="+140 здоровья, +3 брони", Cost=550, Permanent=true,
  HealthBonus=140, DefenseBonus=3, Recipe={"GuardianArmor","AnbuGuard"}},
 Kusanagi = {Name="Кусанаги", Description="+15% к базе атаки, +8 урона атаки, +65 чакры, +0,25 чакры/с", Cost=680, Permanent=true,
  DamageBonus=.15, AttackBonus=8, ManaBonus=65, RegenBonus=.25, Recipe={"IronBlade","ChakraPaper"}},
 FumaShuriken = {Name="Сюрикен Фума", Description="+15% к базе атаки, +5 урона атаки, +3 к скорости бега", Cost=650, Permanent=true,
  DamageBonus=.15, AttackBonus=5, SpeedBonus=3, Recipe={"IronBlade","SwiftBoots"}},
 AkatsukiCloak = {Name="Плащ Акацуки", Description="+3 брони, +120 чакры, +0,8 чакры/с", Cost=600, Permanent=true,
  DefenseBonus=3, ManaBonus=120, RegenBonus=.8, Recipe={"AnbuGuard","ChakraPaper"}},
 SignalWire = {Name="Катушка троса", Description="+3 урона обычной атаки", Cost=100, Permanent=true, AttackBonus=3},
 FieldFlask = {Name="Фляга разведчика", Description="+65 здоровья", Cost=230, Permanent=true, HealthBonus=65},
 WireGauntlet = {Name="Перчатка тросовика", Description="+9 урона обычной атаки, +3 брони", Cost=490, Permanent=true,
  AttackBonus=9, DefenseBonus=3, Recipe={"SignalWire","AnbuGuard"}},
 CourierSash = {Name="Пояс гонца", Description="+100 здоровья, +4 к скорости бега", Cost=560, Permanent=true,
  HealthBonus=100, SpeedBonus=4, Recipe={"FieldFlask","SwiftBoots"}},
 AnbuMask = {Name="Маска АНБУ", Description="+3 брони, +2,5 к скорости бега, +50 здоровья", Cost=520, Permanent=true,
  DefenseBonus=3, SpeedBonus=2.5, HealthBonus=50, Recipe={"AnbuGuard","SwiftBoots"}},
}
export type Pick = {Id: string, Reason: string}
local picks: {[string]: {Pick}} = {
 OrangeNinja={{Id="JoninVest",Reason="Чтобы пережить ответный удар после Расенгана."},{Id="SageScroll",Reason="Запас чакры для клонов и здоровье для ближнего боя."}},
 Sasuke={{Id="Kusanagi",Reason="Усиливает удары мечом и даёт чакру на Чидори."},{Id="FumaShuriken",Reason="Помогает догнать цель и продолжить атаку."}},
 Nagato={{Id="AkatsukiCloak",Reason="Для долгого боя с призывами и техниками Пейна."},{Id="SageScroll",Reason="Добавляет чакру для техник и здоровье против рывков."}},
 Madara={{Id="WireGauntlet",Reason="Броня и урон для разменов обычными атаками."},{Id="AkatsukiCloak",Reason="Чакра для Катона и броня против атак на линии."}},
 Obito={{Id="CourierSash",Reason="Скорость для сближения и здоровье после выхода из Камуи."},{Id="SageScroll",Reason="Запас чакры для Мокутона и контроля."}},
 Kakashi={{Id="SageScroll",Reason="Больше чакры на связку захвата нинкэнами и Райкири."},{Id="AnbuMask",Reason="Помогает сблизиться для Райкири и пережить размен."}},
}
return {
 Items=items, Picks=picks, Slots=6, FullRefundSeconds=10,
 Order={"IronBlade","GuardianArmor","SwiftBoots","ChakraPaper","AnbuGuard","HealingPotion","SignalWire","FieldFlask","WireGauntlet","CourierSash","JoninVest","SageScroll","Kusanagi","FumaShuriken","AkatsukiCloak","AnbuMask"},
}
