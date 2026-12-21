--!strict
local Rules = require("../src/shared/Combat/BasicAttackRules")
for _, base in {10, 14, 100} do
	for _, gear in {0, 20, 200} do
		for _, primary in {0, 15, 50} do
			local stats = {AttackDamageBonus = primary + gear, GearAttack = gear}
			assert(Rules.cloneAttack(base, stats) == base + primary)
			assert(stats.AttackDamageBonus == primary + gear, "owner attack changed")
		end
	end
end
print("PASS clone attack, 27 combinations of base, gear and primary attribute")
