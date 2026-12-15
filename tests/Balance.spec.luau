--!strict
local B = require("../src/shared/Config/BalanceConfig")
local M = require("../src/shared/Abilities/MadaraDefinitions")
local Items = require("../src/shared/Config/ItemConfig")
local Jungle = require("../src/shared/Game/JungleRules")
local Config = require("../src/shared/Config/ProgressionConfig")
local wave = require("../src/shared/Config/MinionConfig")
local N = require("../src/shared/Abilities/NagatoDefinitions")
for level, count in {[15]=0,[16]=1,[17]=1,[18]=2,[19]=2,[20]=3,[22]=3,[23]=4,[25]=4,[26]=5,[30]=5} do
 assert(B.woodCount(level)==count)
end
for _, level in {1, 10, 19, 30} do
 local threshold = 60 + level
 assert(B.susanooBlock(1, level, 0) == 0)
 assert(B.susanooBlock(threshold - 1, level, 1) == .4)
 assert(B.susanooBlock(threshold, level, 1) == .25)
 for _, form in {2, 3, 4} do
  assert(B.susanooBlock(threshold - .01, level, form) == .75)
  assert(B.susanooBlock(threshold, level, form) == .30)
  assert(B.susanooBlock(500, level, form) == .30)
 end
end
assert(M.Spells.WoodClones.cd==110)
assert(M.cost("MadaraSusanoo",5,1000,true,5)==275)
assert(M.cost("MadaraSusanoo",5,1000,true)==200)
assert(B.AvatarStrike*B.woodCount(20)/2==105)
assert(B.AvatarStrike*B.woodCount(30)/2==175)
assert(math.abs(30*B.SpiritPulse-.45)<1e-6)
for _,maxHP in {600,1050,1650,1500} do
 local damage=0
 for i=1,100 do
  if N.greatShinraReach(4950/16,(i-1)/100)>=45 then
   local pulse=(500+4*75)/40*B.ShinraStructureScale
   damage+=math.min(B.shinraBudget(maxHP,damage),pulse*(if maxHP==1500 then 3 else 1))
  end
 end
 assert(damage<=maxHP*.6 and damage>0)
end
local entries: {[string]:boolean}={}
for _,id in Items.Order do
 assert(Items.Items[id] and not entries[id],id)
 entries[id]=true
end
for _,id in {"ReleaseBand","SamuraiArmor","DispelScroll","SuppressionSeal"} do assert(entries[id]) end
assert(Items.Items.ReleaseBand.ActiveCooldown==50 and Items.Items.DispelScroll.ActiveCooldown==40)
assert(B.summonGold(true,false,false)==1 and B.summonGold(false,true,false)==5)
assert(B.summonGold(false,false,true)==15)
for _,time in {0,360,720,1080,1440} do
 local xp,gold=0,0
 for _,kind in wave.waveAt(time) do
  local bounty=Config.laneRewards(time)[kind]
  xp+=bounty.XP;gold+=bounty.Gold
 end
 if time==0 then assert(xp==325 and gold==85) end
 local routeXP,routeGold=0,0
 for tier=1,3 do
  for slot=1,3 do
   local reward=Jungle.reward(tier,gold,xp,slot,3)
   routeXP+=reward.XP;routeGold+=reward.Gold
  end
 end
 assert(routeXP==2*xp and routeGold==2*gold)
end
print("PASS balance: ranks, costs, siege, store, camp budget")
