--!nocheck
-- Insert as a server Script in a fresh solo Studio match, level 1 Naruto.
-- This fixture changes the test player's items, XP and health, then kills the hero.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local Shared=game.ReplicatedStorage.Shared
local Stats=require(S.CharacterStatsService)
local Shop=require(S.ItemShopService)
local Sessions=require(S.NarutoAbilityService)
local Progress=require(S.HeroProgressionService)
local Rules=require(Shared.Game.ProgressionRules).configure(require(Shared.Config.ProgressionConfig),require(Shared.Config.ItemConfig).Items)
local function test()
 local players=game.Players:GetPlayers()
 local p=players[1]
 assert(#players==1 and p:GetAttribute("HeroId")=="OrangeNinja" and Progress.Get(p).Level==1)
 local model=p.Character
 local h=model.Humanoid
 local pool=Sessions.Get(p).pool
 -- Buy, combine and sell on the middle lane, away from fountain regeneration.
 model:PivotTo(CFrame.new(require(Shared.Config.MapConfig).Origin+Vector3.new(0,4,0)))
 assert(require(S.EconomyService).AddGold(p,4000,"Test")==4000)
 local function check(label,hp,mp)
  assert(math.abs(h.Health-hp*h.MaxHealth)<.01,label.." HP "..h.Health.."/"..h.MaxHealth)
  assert(math.abs(pool.mana-mp*pool.maximum)<.2,label.." MP "..pool.mana.."/"..pool.maximum)
  assert(pool.maximum==Stats.Get(p).MaxMana and h.MaxHealth==Stats.Get(p).MaxHealth,label.." wrong maximum")
  print("[ResourceTest]",label,h.Health,h.MaxHealth,pool.mana,pool.maximum)
 end
 check("spawn",1,1)
 local baseHp,baseMp=h.MaxHealth,pool.maximum
 assert(Shop.TryPurchase(p,1,"GuardianArmor"))
 assert(h.MaxHealth==baseHp+55)
 check("full armor",1,1)
 h.Health=h.MaxHealth*.5
 pool.mana=pool.maximum*.25
 assert(Shop.TryPurchase(p,2,"ChakraPaper"))
 assert(pool.maximum==baseMp+60)
 check("chakra paper",.5,.25)
 assert(Shop.TryPurchase(p,3,"SageScroll"))
 assert(h.MaxHealth==baseHp+175 and pool.maximum==baseMp+180)
 check("combined recipe",.5,.25)
 local quote=Rules.saleValue("SageScroll",Progress.Get(p).RefundUntil.SageScroll,workspace:GetServerTimeNow())
 assert(Shop.HandleRequest(p,4,"SageScroll","Sell",quote,model:GetAttribute("RoundId")))
 check("sale",.5,.25)
 local function buff(amount)
  Stats.SetLayer(model,"ResourceTest",if amount then {health=amount,armor=0,attack=0,speed=0} else nil)
 end
 buff(150)
 check("buff",.5,.25)
 h.Health=h.MaxHealth*.375
 pool.mana=pool.maximum*.125
 for i=1,10 do buff(150) end
 check("repeat",.375,.125)
 buff(nil)
 check("remove after damage",.375,.125)
 Stats.SetAttributeLayer(model,"ResourceTest",{strength=5,agility=0,speedMultiplier=1})
 assert(h.MaxHealth==baseHp+100)
 check("strength",.375,.125)
 Stats.SetAttributeLayer(model,"ResourceTest",nil)
 assert(Progress.AddXP(p,450)==3)
 Stats.RecalculateStats(p)
 assert(h.MaxHealth>baseHp and pool.maximum>baseMp)
 check("three levels",.375,.125)
 assert(math.abs(model:GetAttribute("Mana")-pool.mana)<.01 and model:GetAttribute("MaxMana")==pool.maximum)
 Stats.SetLayer(model,"NarutoKcm",{health=0,armor=0,speed=0,attack=0})
 check("reduced chakra capacity",.375,.125)
 Stats.SetLayer(model,"NarutoKcm",nil)
 check("restored chakra capacity",.375,.125)
 h.Health=0
 buff(150)
 assert(h.Health==0,"capacity gain revived a dead hero")
 local deadline=os.clock()+22
 repeat task.wait(.1) until (p.Character and p.Character~=model and p.Character:FindFirstChildOfClass("Humanoid") and Sessions.Get(p).character==p.Character) or os.clock()>deadline
 assert(p.Character and p.Character~=model,"respawn timeout")
 task.wait(.25)
 local new=p.Character.Humanoid
 local mana=Sessions.Get(p).pool
 assert(new.Health==new.MaxHealth and new.MaxHealth==Stats.Get(p).MaxHealth and mana.mana==mana.maximum,"respawn")
end
local ok,err=xpcall(test,debug.traceback)
workspace:SetAttribute("ResourceTestResult",if ok then "PASS" else tostring(err))
