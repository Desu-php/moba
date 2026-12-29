--!strict
-- Thresholds are part of the saved progression curve. Change with a migration,
-- never between retries of the same result.
local function curve(first: number, last: number, base: number, step: number): {[number]: number}
	local xp = {[first] = 0}
	for n = first, last-1 do xp[n+1] = xp[n] + base + (n-first)*step end
	return table.freeze(xp)
end

return table.freeze({
	Account = curve(1,100,100,10),
	Mastery = curve(0,30,50,15),
	Ranks = {
		{level=1, title="Ученик академии"},
		{level=6, title="Генин"},
		{level=16, title="Чунин"},
		{level=31, title="Джонин"},
		{level=51, title="Анбу"},
		{level=76, title="Каге"},
		{level=100, title="Легендарный шиноби"},
	},
	Milestones = {1,5,10,15,20,30},
	Seals = {
		{id="Plain", price=0, tier=0},
		{id="Wind", price=60, tier=7},
		{id="Ice", price=120, tier=8},
		{id="Flame", price=240, tier=9},
	},
	Match = {
		base=80, win=20, contributionCap=60, assist=10, objective=12, defense=8,
		opponent=8, damageStep=400, damagePoints=4, masteryBase=50, coins=5,
	},
	Daily = {
		{id="play", title="Заверши матч", target=1, coins=10},
		{id="xp", title="Заработай 200 опыта аккаунта", target=200, coins=15},
		{id="dailyHeroes", title="Сыграй за двух разных героев", target=2, coins=15},
	},
	Achievements = {
		{id="games", title="Заверши 10 матчей", target=10, coins=30},
		{id="variety", title="Сыграй за пять разных героев", target=5, coins=30},
		{id="victory", title="Арена · победи в матче", target=1, coins=30},
		{id="opponents", title="Арена · нанеси урон трём разным соперникам за матч", target=3, coins=30},
		{id="support", title="Долина · помоги в трёх убийствах за матч", target=3, coins=30},
		{id="sentinel", title="Долина · атакуй цель и защити своё строение за матч", target=2, coins=30},
	},
})
