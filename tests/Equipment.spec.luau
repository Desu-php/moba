--!strict
-- Run with luau tests/Equipment.spec.luau. No Studio state or random samples.
local Catalog=require("../src/shared/Config/ItemConfig")
local Profiles=require("../src/shared/Config/CombatConfig").Profiles
local Attack=require("../src/shared/Combat/BasicAttackRules")
local Progression=require("../src/shared/Game/ProgressionRules")
local Gear=require("../src/shared/Game/EquipmentRules")
local Income=require("../src/shared/Game/RewardRules")
local Economy=require("../src/shared/Config/ProgressionConfig")
local Guy=require("../src/shared/Abilities/GuyDefinitions")
local Neji=require("../src/shared/Abilities/NejiDefinitions")
local Zabuza=require("../src/shared/Abilities/ZabuzaDefinitions")
local Obito=require("../src/shared/Abilities/ObitoDefinitions")
local Sasuke=require("../src/shared/Abilities/SasukeDefinitions")
local Rasengan=require("../src/shared/Abilities/RasenganVariants")
local configs:{[string]:Progression.Configuration}={
 Guy=require("../src/shared/Config/GuyStatsConfig"),
 OrangeNinja=require("../src/shared/Config/NarutoStatsConfig").Progression,
 Sasuke=require("../src/shared/Config/SasukeStatsConfig").Progression,
 Nagato=require("../src/shared/Config/NagatoStatsConfig"),
 Madara=require("../src/shared/Config/MadaraStatsConfig"),
 Obito=require("../src/shared/Config/ObitoStatsConfig"),
 Kakashi=require("../src/shared/Config/KakashiStatsConfig"),
 Itachi=require("../src/shared/Config/ItachiStatsConfig"),
 Neji=require("../src/shared/Config/NejiStatsConfig"),
 Zabuza=require("../src/shared/Config/ZabuzaStatsConfig"),
}
local function near(a:number,b:number)
 assert(math.abs(a-b)<.00001,tostring(a).." vs "..tostring(b))
end
assert(#Catalog.Order==103)
local count=0
local rules=Progression.configure(Economy,Catalog.Items)
for _,id in Catalog.Order do
 local v=Catalog.Items[id]
 assert(v.Name~="" and v.Description~="" and v.Cost>0)
 if v.Supply then
  count+=1
  local p=rules.new()
  rules.addCharge(p,id,0)
  rules.addCharge(p,id,1)
  assert(not rules.consumeThrow(p,id,1))
  assert(rules.consumeSupply(p,id,2) and #p.Charges[id]==1)
  assert(not rules.consumeSupply(p,id,3) and not rules.consumeSupply(p,"ThrowTag",3))
  assert(rules.consumeSupply(p,id,2+assert(v.ActiveCooldown)) and not p.Owned[id])
  rules.addCharge(p,id,4)
  assert(not rules.consumeSupply(p,id,3+assert(v.ActiveCooldown)))
 end
end
assert(count==4)
near(Gear.critical(20,.19),1.65)
near(Gear.critical(20,.20),1)
near(Gear.leech(100,25,false),7.5)
near(Gear.leech(100,25,true),25)
near(Gear.technique(120,"Area"),2)
near(Gear.technique(80,"Pure"),1.4)
for _,kind in {"Reflected","Fixed","Attack","Physical","Tool"} do near(Gear.technique(90,kind),1) end
near(Gear.magic(50,40),.7)
near(Gear.physical(10,10,0,true),1/1.6/1.4)
near(Gear.physical(10,10,0,false),1/1.1/1.4)
near(Gear.physical(10,10,50,false),1/1.05/1.2)
near(Gear.recovery(10,30,true),6.5)
near(Gear.recovery(.6,30,true),.6)
near(Gear.recovery(10,25,false),7.5)
local function spendAt(total:number,single:boolean):number
 local gold=Economy.StartingGold
 for s=5,3600,5 do
  if s%10==0 then gold+=if single then Economy.SingleLanePassive else Economy.PassiveGold end
  if s%20==5 then
   local rewards=Economy.laneRewards(s)
   for _,kind in {"Melee","Melee","Melee","Ranged"} do
    local g=rewards[kind].Gold
    local ratio=if single then Economy.SingleLaneShare else Economy.ClassicShare
    local plan=Income.plan({kind="Minion",teamId="B",killer={teamId="A",userId=1},assists={}},
     {{userId=1,teamId="A",active=true,alive=true,inRange=true},{userId=2,teamId="A",active=true,alive=true,inRange=true},
      {userId=3,teamId="A",active=true,alive=false,inRange=true},{userId=4,teamId="B",active=true,alive=true,inRange=true},
      {userId=5,teamId="A",active=true,alive=true,inRange=false}},rewards[kind],Economy.HeroReward,Economy.AssistReward,true)
    Income.shareLane(plan,g,ratio)
    assert(plan[1].Gold==g and plan[2].Gold==math.round(g*ratio) and plan[2].MinionKills==0 and not plan[3] and not plan[4] and not plan[5])
    local share=if single then .2 else .7
    gold+=share*g+(1-share)*plan[2].Gold
   end
  end
  if gold>=total then return s end
 end
 error("unreachable budget")
end
local function metrics(id:string,v:Progression.Stats)
 local profile=Profiles[id]
 local S,A,I=v.Strength,v.Agility,v.Intelligence
 local primary=if id=="Guy" or id=="OrangeNinja" or id=="Zabuza" then S elseif id=="Nagato" then I else A
 local raw=profile.Damage*v.AttackDamageMultiplier+primary+v.AttackDamageBonus+profile.DamageDice*(profile.DamageSides+1)/2
 local aps,lo,hi=Attack.summary(profile,Attack.speed(profile,A,v.Tempo))
 local dps=aps*raw*(lo+hi)/2*(1+.0065*v.Critical)
 local amount=0
 if id=="Guy" then amount=Guy.damage("GuySenpu",S,4,1)
 elseif id=="Neji" then amount=Neji.spinDamage(5,A)/Neji.Spin.tick
 elseif id=="Zabuza" then amount=Zabuza.dragon(5,S,false)
 elseif id=="OrangeNinja" then amount=Rasengan.damage("Rasengan",30,S,false)
 elseif id=="Sasuke" then amount=Sasuke.chidoriDamage(30,A,"Chidori")
 elseif id=="Kakashi" then amount=420+A
 elseif id=="Obito" then amount=Obito.woodProcDamage(4,S)
 elseif id=="Itachi" then amount=250+4*I
 elseif id=="Madara" then amount=350+3.5*I
 elseif id=="Nagato" then amount=90+.3*I end
 local pure=id=="Guy" or id=="Neji" or id=="Nagato"
 local cast=amount*Gear.technique(v.Power,if pure then "Pure" else "Spell")
 local ehp=v.MaxHealth/(1-v.BasicAttackReduction)/Gear.physical(v.Defense-v.GearArmor,v.GearArmor,0,id=="OrangeNinja")
 return dps,cast,ehp
end
local rows,buildCount=0,0
for hero,cfg in configs do
 local r=Progression.configure(cfg,Catalog.Items)
 for _,build in Catalog.Builds[hero] do
  buildCount+=1
  assert(#build.Items==Catalog.Slots)
  local p=r.new()
  p.Level=30
  local unarmed=r.stats(p)
  local d0,c0,h0=metrics(hero,unarmed)
  local total=0
  local seen:{[string]:boolean}={}
  for n,id in build.Items do
   assert(not seen[id])
   seen[id]=true
   local cost=r.purchaseCost(p.Owned,id)
   assert(cost==Catalog.Items[id].Cost and not r.purchaseReason(p,cost,id,1,2))
   r.recordPurchase(p,id,n)
   total+=cost
   local d,c,h=metrics(hero,r.stats(p))
   assert(d>=d0 and c>=c0 and h>=h0)
   if n==1 or n==3 or n==Catalog.Slots then
    rows+=1
    print(string.format("%s %s slots=%d gold=%d DPS=%.2fx cast=%.1f->%.1f EHP=%.2fx classic=%d single=%d",hero,build.Id,n,total,d/d0,c0,c,h/h0,spendAt(total,false),spendAt(total,true)))
   end
  end
  for _,id in build.Situational do assert(not seen[id],hero..id) end
  local d,c,h=metrics(hero,r.stats(p))
  assert(math.max(d/d0,c/c0,h/h0)>1.5 and total<9500)
  if hero=="Sasuke" and build.Id=="chidori" then assert(c>=850 and c<=1050) end
  if hero=="Guy" and build.Id=="combo" then assert(d/d0>2.5) end
 end
end
assert(rows==buildCount*3)
print(string.format("PASS: %d builds, %d purchase milestones, 2 mode budgets, combat and inventory limits",buildCount,rows))
