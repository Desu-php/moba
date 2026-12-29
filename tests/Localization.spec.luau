--!strict
local Text = require("../src/client/LocalizationText")
local Help = require("../src/client/TechniqueHelp")
local Mastery = require("../src/shared/Config/MasteryConfig")
local catalogs = {
	require("../src/client/Locales/Interface"), require("../src/client/Locales/Village"),
	require("../src/client/Locales/Shop"), require("../src/client/Locales/Techniques"),
	require("../src/client/Locales/Controls"), require("../src/client/Locales/CombatHud"),
	require("../src/client/Locales/Combat"), require("../src/client/Locales/Account"),
}
local variants: {[string]:string} = {
	["ru-RU"]="ru", ["EN-gb"]="en", ["fr_CA"]="fr", ["es-mx"]="es", ["pt-PT"]="pt", ["id-ID"]="id",
	["zh-Hans"]="zh-cn", ["zh"]="zh-cn", ["zh-Hant-HK"]="zh-tw", ["zh_TW"]="zh-tw", ["zh-hk"]="zh-tw",
	["ar-001"]="ar", ["hi-in"]="hi", ["unknown"]="en", [""]="en",
}
for id,want in variants do assert(Text.locale(id)==want, id) end
local function clean(value:string)
	assert(value ~= "" and not value:find("[\208\209]") and not value:find("{%w+}"),value)
end
local function placeholders(value:string)
	local list = {}
	for spec in value:gmatch("%%[%+%-]?%d*%.?%d*[dfgs%%]") do table.insert(list,spec) end
	return table.concat(list)
end
local count = 0
local seen: {[string]:boolean} = {}
for _,catalog in catalogs do
	for source,values in catalog do
		assert(not seen[source] and not Help.hints[source], "Duplicate: "..source)
		seen[source]=true
		local row = values:split("|")
		assert(#row==#Text.columns,source)
		for _,value in row do
			clean(value)
			assert(placeholders(source)==placeholders(value),source.." -> "..value)
		end
		count+=1
	end
end
for token,values in Help.terms do assert(#values:split("|")==#Text.columns,token) end
for source,hint in Help.hints do
	for key in hint:gmatch("{(%w+)}") do assert(Help.terms[key],key) end
	assert(placeholders(source)==placeholders(hint),source)
	count+=1
end
local cases={
	"Пати 2/3  ·  Долина · 2×2","Долина Завершения  ·  5×5","АРЕНА  •  БОТЫ","8 игроков",
	"Долина · 3×3 · Акацуки","МОБА  5×5  •  Альянс","Место занято · выбери свободный круг",
	"Арена шиноби  •  6 игроков","Пати · выберите разные места в одном формате",
	"Куда двигаться первые 0,28 с атаки","Гай · Бот","Чунин  ·  Двойное убийство",
	"ВЫБРАЛИ ГЕРОЯ  2 / 4", "Ждём возвращения игрока  ·  16 с","100 зол. · ×2","Природа   5с","Курама   40 / 200",
	"Кунай шиноби\n+4 к атаке · +5% базовой скорости атак","Легендарный артефакт в центре через 12 с",
	"Урон по базе ×1.25","Инвентарь 2/6","Бонусы мудреца 5 с","Перезарядка · ещё 1.3 с",
	"Штаб Альянса  320/400\nЗащищена башнями","Альянс шиноби\nI · Внешняя  |  80–100 урона\n300 / 400\n−50% без волны",
	"В Коноху через 5 с","Твой вклад   1/2/3   ·   245 урона   ·   Добито крипов  7",
	"Реванш   ·   Готовы 2 из 4","КД 3.5 с · В ячейке 1/2","000   /   Рекорд 015",
	"До следующего уровня: 45 опыта","До следующего ранга: 1234 опыта","До награды: 53 опыта",
	"Обновление через 04:08:19","Потратить 150 жетонов?","Купить за 120","Генин  ·  6",
	"Опыт аккаунта +135   ·   Мастерство +72   ·   Жетоны +30",
	"Помощь 3   ·   Соперники 2   ·   Цели 1   ·   Защита 4",
}
for _,rank in Mastery.Ranks do table.insert(cases,rank.title.."  ·  "..rank.level) end
for _,list in {Mastery.Daily, Mastery.Achievements} do
	for _,item in list do table.insert(cases,"✓   "..item.title) end
end
local russian=Text.compile(catalogs,"ru")
for _,s in cases do assert(russian(s)==s) end
for i,locale in Text.columns do
	local t = Text.compile(catalogs,locale)
	for _,catalog in catalogs do
		for k,row in catalog do assert(t(k)==row:split("|")[i], k) end
	end
	for k in Help.hints do clean(t(k)) end
	for _,s in cases do
		local result=t(s)
		if result:find("[\208\209]") then print(locale,s,"=>",result) end
		clean(result)
	end
	assert(t("K/D/A  8 / 2 / 5")=="K/D/A  8 / 2 / 5")
	assert(t("123")=="123")
	assert(t("Обновление через 04:08:19"):find("04:08:19",1,true) ~= nil)
	assert(t("До награды: 53 опыта"):find("53",1,true) ~= nil)
	assert(t("НовыйНеизвестныйТекст")=="НовыйНеизвестныйТекст")
	if locale=="en" then
		assert(t("Пати 2/3  ·  Долина · 2×2")=="Party 2/3  ·  Valley · 2×2")
		assert(t("Перезарядка · ещё 1.3 с"):find("1.3",1,true) ~= nil)
		assert(t("Кунай шиноби")=="Shinobi Kunai")
		assert(t("Обновление через 04:08:19")=="Resets in 04:08:19")
		assert(t("До следующего ранга: 1234 опыта")=="1234 XP to the next rank")
		assert(t("Потратить 150 жетонов?")=="Spend 150 tokens?")
	end
end
print("Localization OK",count,"messages",#Text.columns+1,"locales",count*#Text.columns,"translations")
