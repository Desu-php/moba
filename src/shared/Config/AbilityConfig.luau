--!strict
export type Ability = { Name: string, Key: string, KeyLabel: string, Cooldown: number, Windup: number, Duration: number }
local abilities: { [string]: Ability } = {
 PlanetaryRasengan={Name="Планетарный Расенган",Key="Unknown",KeyLabel="1 → H",Cooldown=100,Windup=1,Duration=14},
 SageRasenganStrike={Name="Расенган мудреца",Key="Unknown",KeyLabel="1 → F",Cooldown=10,Windup=1.5,Duration=1.5},
 ChoOdama={Name="Чо Одама Расенган",Key="Unknown",KeyLabel="1 → T",Cooldown=40,Windup=.7,Duration=5.2},
 SageRasenshuriken={Name="Один Расенсюрикен",Key="Unknown",KeyLabel="1 → R",Cooldown=60,Windup=1.3,Duration=15},
 RasenRenShuriken={Name="Парный Расенсюрикен",Key="Unknown",KeyLabel="1 → G",Cooldown=60,Windup=1.3,Duration=15},
 RasenRangan={Name="Чо Мини Биджудама",Key="Unknown",KeyLabel="1 → J",Cooldown=100,Windup=1,Duration=15},
 RasenKyugan={Name="Расен Кюган",Key="Unknown",KeyLabel="1 → Y",Cooldown=30,Windup=1,Duration=1.6},
 RasenRampage={Name="Расен-Ранган",Key="Unknown",KeyLabel="1 → U",Cooldown=30,Windup=.8,Duration=.8},
 MeditationCast={Name="Медитация с клонами",Key="Unknown",KeyLabel="4 → E",Cooldown=150,Windup=0,Duration=51},
 RasenshurikenThrow={Name="Бросок Расенсюрикена",Key="Unknown",KeyLabel="ЛКМ",Cooldown=30,Windup=.2,Duration=3.5},
 RikudoHY={Name="Cho Bijudama RS",Key="V",KeyLabel="F → Z",Cooldown=60,Windup=1.5,Duration=8},
 RikudoHZ={Name="Cho Bijuu RS",Key="B",KeyLabel="F → X",Cooldown=60,Windup=1.5,Duration=8},
 MeditationToggle={Name="Медитация",Key="Right",KeyLabel="Архив",Cooldown=0,Windup=0,Duration=0},
 MeditationRecall={Name="Вернуть чакру",Key="J",KeyLabel="4 → R",Cooldown=5,Windup=0,Duration=0},
 Odama={Name="Одама Расенган",Key="Z",KeyLabel="1 → E",Cooldown=40,Windup=2,Duration=15},
 Rasenshuriken={Name="Расенсюрикен",Key="X",KeyLabel="1 → R",Cooldown=60,Windup=1.3,Duration=15},
 ShadowSleep={Name="Ойроке — сон противника",Key="Unknown",KeyLabel="2 → T",Cooldown=0,Windup=0,Duration=3},
 KuramaBomb={Name="Бомба хвостатого",Key="Q",KeyLabel="5 → Q",Cooldown=100,Windup=2.02,Duration=0},
 KuramaForm={Name="Курама",Key="Six",KeyLabel="5 → R",Cooldown=160,Windup=0,Duration=30},
 KcmDash={Name="Рывок KCM",Key="E",KeyLabel="5 → E",Cooldown=40,Windup=0,Duration=0},
 KcmCancel={Name="Выйти из KCM",Key="X",KeyLabel="5 → Q",Cooldown=0,Windup=0,Duration=0},
 KuramaConvert={Name="Обмен чакры",Key="Left",KeyLabel="5 → T",Cooldown=0,Windup=0,Duration=0},
 GamakichiOil={Name="Масло",Key="G",KeyLabel="3 → E",Cooldown=25,Windup=0,Duration=6},
 GamakichiChop={Name="Рубящий канал",Key="H",KeyLabel="3 → R",Cooldown=30,Windup=.5,Duration=3.5},
	Rasengan = { Name = "Расенган I", Key = "One", KeyLabel = "1 → Q", Cooldown = 60, Windup = 2, Duration = 15 },
	ShadowClones = { Name = "Клоны I", Key = "Two", KeyLabel = "2 → Q", Cooldown = 50, Windup = 0.25, Duration = 20 },
	Gamakichi = { Name = "Гамакичи", Key = "Three", KeyLabel = "3 → Q", Cooldown = 0, Windup = 0, Duration = 0 },
	SageMode = { Name = "Режим мудреца", Key = "Four", KeyLabel = "4 → Q", Cooldown = 150, Windup = 10, Duration = 51 },
	KCM = { Name = "KCM", Key = "Five", KeyLabel = "5 → Q", Cooldown = 10, Windup = 0, Duration = 0 },
	CloneCommand = { Name = "Цель клонам", Key = "F", KeyLabel = "2 → E / R / F", Cooldown = 0, Windup = 0, Duration = 0 },
}
for _, spell in require("../Abilities/ItachiDefinitions").Spells do
 abilities[spell.id]={Name=spell.name,Key="Unknown",KeyLabel="Итачи",Cooldown=spell.cd,Windup=0,Duration=spell.duration}
end
for _, spell in require("../Abilities/ZabuzaDefinitions").Spells do
 abilities[spell.id]={Name=spell.name,Key="Unknown",KeyLabel="Забуза",Cooldown=spell.cd,Windup=0,Duration=spell.duration}
end
for _, spell in require("../Abilities/NejiDefinitions").Spells do
 abilities[spell.id]={Name=spell.name,Key="Unknown",KeyLabel="Неджи",Cooldown=spell.cd,Windup=0,Duration=spell.duration}
end
for _, spell in require("../Abilities/GuyDefinitions").Spells do
 abilities[spell.id]={Name=spell.name,Key="Unknown",KeyLabel="Гай",Cooldown=spell.cd,Windup=0,Duration=spell.duration}
end
for _, spell in require("../Abilities/MadaraDefinitions").Spells do
 abilities[spell.id]={Name=spell.name,Key="Unknown",KeyLabel="Мадара",Cooldown=spell.cd,Windup=0,Duration=spell.duration}
end
for _, spell in require("../Abilities/ObitoDefinitions").Spells do
 abilities[spell.id]={Name=spell.name,Key="Unknown",KeyLabel="Обито",Cooldown=spell.cd,Windup=0,Duration=spell.duration}
end
for i, spell in require("../Abilities/KakashiDefinitions").Slots do
 abilities[spell.id]={Name=spell.name,Key="Unknown",KeyLabel="Книга Какаши",Cooldown=spell.cd,Windup=0,Duration=spell.duration}
end
for _, spell in require("../Abilities/NagatoDefinitions").Spells do
 abilities[spell.id]={Name=spell.name,Key="Unknown",KeyLabel="Нагато",Cooldown=spell.cd,Windup=0,Duration=spell.duration}
end
for id,d in require("../Abilities/SasukeDefinitions").Spells do
 abilities[id]={Name=d.name,Key="Unknown",KeyLabel="Семейство",Cooldown=d.cd,Windup=0,Duration=d.duration}
end
for id,d in require("../Abilities/NarutoExtraCatalog") do
 abilities[id]={Name=d.name,Key="Unknown",KeyLabel=d.key,Cooldown=d.cd,Windup=0,Duration=0}
end
return table.freeze({
	Abilities = abilities, Order = { "Rasengan", "ShadowClones", "Gamakichi", "SageMode", "KCM", "KuramaForm" },
	PrototypeEnabled = table.freeze({ MiniRasenshuriken=true,RasenshurikenEnlarge=true,PlanetaryRasenganAim=true,CloneShuriken=true,KuramaCloneCombo=true,KuramaHead=true,KuramaHeadBomb=true,ChakraCloak=true,ChakraCloakCancel=true,KuramaThreeHead=true, SageRasenganStrike=true,ChoOdama=true,SageRasenshuriken=true,RasenRenShuriken=true, PlanetaryRasengan=true,RasenRangan=true,RasenKyugan=true,RasenRampage=true, MeditationCast=true, RasenshurikenThrow=true, RikudoHY=false, RikudoHZ=false, KuramaBomb=true,KuramaForm=true, KCM=true, KcmDash=true, KcmCancel=true, KuramaConvert=true, Odama=true, Rasenshuriken=true, ShadowSleep=true, Rasengan = true, ShadowClones = true, Gamakichi = true, CloneCommand = true, GamakichiOil=true, GamakichiChop=true, SageMode=true, MeditationToggle=true, MeditationRecall=true }),
	InputAliases = table.freeze({ Q="Rasengan", Z="Odama", X="Rasenshuriken" }),
	MaxRequestId = 2147483647, Burst = 4, RequestsPerSecond = 3, ReplyInterval = 0.25,
	Clones = { Count = 2, GlobalLimit = 24, Lifetime = 5, Radius = 18, Range = 4, Damage = 3,
		MaxHits = 3, Interval = 0.8, UpdateInterval = 0.1, Speed = 16, SpawnOffset = 3, SpawnForward = 1 },
	Visual = { MaxEffects = 32, SmokeLifetime = 0.55, ViewDistance = 240, BlendSpeed = 20, HUDInterval = 0.1 },
})
