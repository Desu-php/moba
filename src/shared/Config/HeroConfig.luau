--!strict
export type Hero = { Name: string, HUDName: string, Profile: string, Abilities: { string } }
local heroes: { [string]: Hero } = {
	OrangeNinja = { HUDName = "NARUTO", Name = "Наруто · базовый прототип", Profile = "OrangeNinja",
		Abilities = { "SageRasenganStrike", "ChoOdama", "SageRasenshuriken", "RasenRenShuriken", "PlanetaryRasengan", "RasenRangan", "RasenKyugan", "RasenRampage", "MeditationCast", "RasenshurikenThrow", "RikudoHY", "RikudoHZ", "Odama", "Rasenshuriken", "Rasengan", "ShadowClones", "Gamakichi", "SageMode", "KCM", "KcmDash", "KcmCancel", "KuramaConvert", "KuramaForm", "KuramaBomb", "CloneCommand", "GamakichiOil", "GamakichiChop", "MeditationToggle", "MeditationRecall" } },
}
local sasuke = {}
for id in require("../Abilities/NarutoExtraCatalog") do table.insert(heroes.OrangeNinja.Abilities,id) end
table.insert(heroes.OrangeNinja.Abilities,"ShadowSleep")
for id in require("../Abilities/SasukeDefinitions").Spells do table.insert(sasuke,id) end
heroes.Sasuke = {HUDName="SASUKE",Name="Саске Учиха",Profile="Sasuke",Abilities=sasuke}
local nagato = {}
for _, spell in require("../Abilities/NagatoDefinitions").Spells do table.insert(nagato, spell.id) end
heroes.Nagato = {HUDName="NAGATO",Name="Нагато Узумаки", Profile="Nagato", Abilities=nagato}
heroes.Kakashi = {HUDName="KAKASHI",Name="Какаши Хатаке", Profile="Kakashi", Abilities=require("../Abilities/KakashiDefinitions").Ids}
heroes.Obito = {HUDName="OBITO",Name="Обито Учиха",Profile="Obito",Abilities=require("../Abilities/ObitoDefinitions").Ids}
heroes.Itachi = {HUDName="ITACHI",Name="Итачи Учиха",Profile="Itachi",Abilities=require("../Abilities/ItachiDefinitions").Ids}
heroes.Zabuza = {HUDName="ZABUZA",Name="Забуза Момочи",Profile="Zabuza",Abilities=require("../Abilities/ZabuzaDefinitions").Ids}
heroes.Neji = {HUDName="NEJI",Name="Неджи Хьюга",Profile="Neji",Abilities=require("../Abilities/NejiDefinitions").Ids}
heroes.Guy = {HUDName="GUY",Name="Майто Гай",Profile="Guy",Abilities=require("../Abilities/GuyDefinitions").Ids}
heroes.Madara = {HUDName="MADARA",Name="Мадара Учиха",Profile="Madara",Abilities=require("../Abilities/MadaraDefinitions").Ids}
return table.freeze({ DefaultHero = "OrangeNinja", Heroes = heroes, AppearanceVersion = 1 })
