--!nocheck
-- Studio-only public AbilityService ingress fixture. Never included in a release.
-- Uses production clocks for preparation/heal ticks; only admitted form expiry is accelerated.
assert(game:GetService("RunService"):IsStudio())
local Services=game.ServerScriptService.Server.Services
local Ability=require(Services.AbilityService)
local Naruto=require(Services.NarutoAbilityService)
local Cloak=require(Services.NarutoCloakService)
local Three=require(Services.NarutoThreeHeadService)
local Kcm=require(Services.NarutoKcmService)
local Kurama=require(Services.NarutoKuramaService)
local Meditation=require(Services.MeditationCloneService)
local Stats=require(Services.CharacterStatsService)
local Fighters=require(Services.FighterStateService)
local Damage=require(Services.DamageService)
local Teams=require(Services.TeamService)
local Match=require(Services.MatchService)
local Dev=require(Services.DeveloperCommandService)
local serial=3000000;local checks=0;local actors={};local floor;local player;local model;local originalPivot
workspace:SetAttribute("CloakThreeHeadStatus","RUNNING")
workspace:SetAttribute("CloakThreeHeadChecks",0);workspace:SetAttribute("CloakThreeHeadError","")
local function check(ok,label)
 assert(ok,label);checks+=1;workspace:SetAttribute("CloakThreeHeadChecks",checks);workspace:SetAttribute("CloakThreeHeadStage",label)
end
local function near(a,b,epsilon) return math.abs(a-b)<(epsilon or .01) end
local function waitFor(fn,seconds,label)
 local deadline=os.clock()+seconds
 repeat if fn() then return end;task.wait(.04) until os.clock()>=deadline
 error("timeout: "..label)
end
local function cast(id,target)
 task.wait(.26);serial+=1
 local ok,reason
 if target==nil then ok,reason=Ability.TryCast(player,serial,player.Character,id)
 else ok,reason=Ability.TryCast(player,serial,player.Character,id,target) end
 workspace:SetAttribute("CloakThreeHeadLastCast",id..":"..tostring(ok)..":"..tostring(reason))
 return ok,reason
end
local function actor(name,position,ally)
 local m=Instance.new("Model");m.Name=name;m:SetAttribute("EntityKind","Minion");m:SetAttribute("RoundId",Match.GetState().roundId)
 local r=Instance.new("Part");r.Name="HumanoidRootPart";r.Size=Vector3.new(2,4,2);r.Anchored=true;r.CanCollide=false;r.Position=position;r.Parent=m
 local h=Instance.new("Humanoid");h.RequiresNeck=false;h.MaxHealth=100000;h.Health=100000;h.WalkSpeed=16;h.Parent=m
 m.PrimaryPart=r;m.Parent=workspace
 if ally then m:SetAttribute("TeamId",Teams.GetId(model)) else Teams.RegisterNeutral(m) end
 Fighters.GetOrCreate(m);Fighters.SetWalkSpeed(m,16);table.insert(actors,m);return m
end
local function cloneCount()
 local n=0;local mana=0
 for _,r in Meditation.GetAll() do if r.owner==player and r.character==player.Character then n+=1;mana+=r.clone.mana end end
 return n,mana
end
local function preparePair()
 check(cast("MeditationCast"),"public meditation cast in full Kurama")
 waitFor(function()return cloneCount()==2 end,2,"two Kurama meditation clones spawn")
 for _,r in Meditation.GetAll() do if r.owner==player then check(r.clone.maximum==2000 and r.clone.regen==100,"actual nmbg-equivalent reserves") end end
 waitFor(function()return model:GetAttribute("SagePhase")=="Active" end,6,"real rank3 Sage preparation")
 waitFor(function()local f=Fighters.Get(model);return f and f.logic.mode=="Idle" and not Naruto.Get(player).selfStun end,2,"meditation attack lock released")
 check(model:GetAttribute("KuramaThreeHeadAvailable")==true,"three-head availability from real pair")
 local _,descriptions=Meditation.ThreeHeadPair(player,workspace:GetServerTimeNow())
 check(#descriptions==2 and descriptions[1].life==model:GetAttribute("LifeId") and descriptions[2].life==model:GetAttribute("LifeId"),"pair bridge uses combat LifeId, not private meditation counter")
end
local function expireSage()
 local active=Naruto.Get(player).sage.active;if active then active.expiresAt=workspace:GetServerTimeNow()-.01 end
 waitFor(function()return Naruto.Get(player).sage.active==nil end,2,"admitted Sage expiry")
end
local ok,err=xpcall(function()
 waitFor(function()
  player=game.Players:GetPlayers()[1]
  return player and player:GetAttribute("HeroId")=="OrangeNinja" and player:GetAttribute("HeroChosenRound") and Naruto.Get(player)
   and Match.GetState() and Match.GetState().phase=="InProgress"
 end,45,"chosen Naruto in live round")
 local match=Match.GetState();match.nextWaveAt=workspace:GetServerTimeNow()+10000
 require(Services.MinionAIService).Reset();require(Services.JungleService).Stop()
 check(Dev.Execute(player,"level 30"),"level30 via development command")
 check(Dev.Execute(player,"learnall"),"learn all playable Naruto abilities")
 task.wait(.3);Dev.Execute(player,"refresh")
 model=player.Character;originalPivot=model:GetPivot()
 floor=Instance.new("Part");floor.Name="CloakThreeHeadQAFloor";floor.Anchored=true;floor.Size=Vector3.new(300,2,300);floor.Position=Vector3.new(-1100,100,-1100);floor.Parent=workspace
 model.HumanoidRootPart:SetNetworkOwner(nil);model:PivotTo(CFrame.new(-1100,104,-1100));task.wait(.35)
 for _,v in model:GetChildren() do if v:IsA("ForceField") then v:Destroy() end end
 local root=model.HumanoidRootPart;local hp=model.Humanoid
 local ally=actor("CloakQAAlly",root.Position+Vector3.new(4,0,0),true)
 local enemy=actor("CloakQAEnemy",root.Position+Vector3.new(8,0,0),false)
 local mana=Naruto.Get(player).pool.mana
 check(select(2,cast("ChakraCloak",root.Position))=="Form","cloak rejects ordinary form through public ingress")
 check(select(2,cast("KuramaThreeHead"))=="Form","three-head rejects ordinary form")
 check(Naruto.Get(player).pool.mana>=mana and Cloak.Ready(player).ChakraCloak==0 and Three.Ready(player).KuramaThreeHead==0,"invalid form spends no mana or cooldown")

 -- A one-player session cannot provide a second real Player recipient. Exercise the
 -- exact production attribute-layer seam separately; self-cast must never grant it.
 local base=Stats.Get(player)
 Stats.SetAttributeLayer(model,"CloakQAHeroA",{strength=15,agility=15,speedMultiplier=1.1})
 local boosted=Stats.Get(player)
 check(boosted.Strength==base.Strength+15 and boosted.Agility==base.Agility+15,"actual hero +15STR/+15AGI layer")
 check(boosted.MaxHealth==base.MaxHealth+300 and near(boosted.Defense,base.Defense+3),"hero attributes contribute HP and armor")
 check(boosted.AttackDamageBonus==base.AttackDamageBonus+15 and near(boosted.WalkSpeed,base.WalkSpeed*1.1),"hero layer changes attack and movement")
 Stats.SetAttributeLayer(model,"CloakQAHeroB",{strength=15,agility=15,speedMultiplier=1.1})
 check(Stats.Get(player).Strength==boosted.Strength and near(Stats.Get(player).WalkSpeed,boosted.WalkSpeed),"independent owners do not stack cloak stats")
 Stats.SetAttributeLayer(model,"CloakQAHeroA",nil)
 check(Stats.Get(player).Strength==boosted.Strength,"removing one owner retains other grant")
 Stats.SetAttributeLayer(model,"CloakQAHeroB",nil)
 check(Stats.Get(player).Strength==base.Strength and near(Stats.Get(player).WalkSpeed,base.WalkSpeed),"last hero grant removal restores baseline")

 check(cast("KCM"),"KCM enables public cloak cast")
 waitFor(function()return Kcm.ActiveRank(player)==2 end,2,"KCM II private authority")
 local before=Stats.Get(player);Naruto.Get(player).pool.mana=100;hp.Health=100
 check(cast("ChakraCloak",root.Position),"zero-mana cloak applies through public ability")
 check(hp.Health>=450 and hp.Health<465,"self gets immediate350 heal")
 check(Stats.Get(player).Strength==before.Strength and Stats.Get(player).Agility==before.Agility,"self receives no ally attribute grant")
 check(Naruto.Get(player).pool.mana>=100 and Naruto.Get(player).pool.mana<105,"cloak has no ordinary mana debit")
 check(Cloak.SharingCount(player)==1 and model:GetAttribute("ChakraCloakCount")==1,"only allied recipient contributes resource count")
 check(ally:GetAttribute("ChakraCloakActive")==true and enemy:GetAttribute("ChakraCloakActive")~=true,"ally grant excludes enemy")
 check(near(ally.Humanoid.WalkSpeed,17.6),"NPC receives actual +10 percent speed")
 check(near(Damage.Apply(enemy,ally.Humanoid,100,"Spell"),65),"actual spell damage gets35 percent cloak resistance")
 check(near(Damage.ApplyAttack(enemy,ally.Humanoid,100),100),"physical damage bypasses cloak resistance")
 check(near(Damage.Apply(enemy,ally.Humanoid,100,"Pure"),100),"pure damage bypasses cloak resistance")
 waitFor(function()return hp.Health>=1150 end,3,"two additional350 self-heal ticks")
 check(hp.Health<1170,"three source heal ticks without duplicate timers")
 check(cast("ChakraCloakCancel"),"manual cloak cancellation")
 check(Cloak.SharingCount(player)==0 and ally:GetAttribute("ChakraCloakActive")~=true,"cancel removes owned grant and billing count")
 check(near(ally.Humanoid.WalkSpeed,16) and near(Damage.Apply(enemy,ally.Humanoid,100,"Spell"),100),"cancel restores NPC speed and spell damage")
 hp.Health=500
 check(cast("ChakraCloak",root.Position),"second cloak cast after1s cooldown")
 check(hp.Health<520,"61-second self-heal lockout is enforced")
 ally.Humanoid.Health=0
 waitFor(function()return Cloak.SharingCount(player)==0 end,2,"dead recipient grant revoked")
 check(ally:GetAttribute("ChakraCloakActive")~=true,"recipient death clears cloak presentation")
 local survivor=actor("CloakQASurvivor",root.Position+Vector3.new(-4,0,0),true)
 task.wait(1.1);check(cast("ChakraCloak",root.Position),"cloak for owner-lifecycle cleanup")
 check(Cloak.SharingCount(player)==1,"only surviving ally billed")
 check(cast("KcmCancel"),"KCM cancellation before full Kurama")
 waitFor(function()return Kcm.ActiveRank(player)==0 end,3,"KCM exited")
 check(survivor:GetAttribute("ChakraCloakActive")==true,"source group timer survives KCM exit")
 Dev.Execute(player,"refresh")
 check(cast("KuramaForm"),"full Kurama admitted")
 local noPairMana=Naruto.Get(player).pool.mana;local noPairReady=Three.Ready(player).KuramaThreeHead
 check(select(2,cast("KuramaThreeHead"))=="Pair","full form cannot consume a missing pair")
 check(Naruto.Get(player).pool.mana>=noPairMana and Three.Ready(player).KuramaThreeHead==noPairReady,"missing pair spends nothing")
 preparePair()
 local formStats=Stats.Get(player);local _,reserve=cloneCount();Naruto.Get(player).pool.mana=0
 check(cast("KuramaThreeHead"),"three-head accepted with two real meditation clones")
 local after=Stats.Get(player)
 check(cloneCount()==0,"both meditation clones consumed atomically")
 check(after.AttackDamageBonus==formStats.AttackDamageBonus+80 and near(after.Defense,formStats.Defense+10),"source +80 attack and +10 armor")
 check(after.MaxHealth==formStats.MaxHealth and near(after.WalkSpeed,formStats.WalkSpeed),"three-head adds no invented HP or movement")
 check(model:GetAttribute("KuramaThreeHeadActive")==true,"three-head presentation flag")
 check(Naruto.Get(player).pool.mana>=reserve and Naruto.Get(player).pool.mana<reserve+120,"consumed clones return accumulated mana once")
 local credited=Naruto.Get(player).pool.mana
 check(select(2,cast("KuramaThreeHead"))=="Cooldown","duplicate consumption rejected")
 check(Naruto.Get(player).pool.mana<credited+35,"duplicate request cannot credit clone reserves again")
 expireSage()
 check(Kurama.ObserveBuffRemoved(player,model:GetAttribute("LifeId"),model:GetAttribute("RoundId"),model:GetAttribute("KuramaCastId")),"admitted full form expiry")
 waitFor(function()return not Kurama.IsActive(player) and model:GetAttribute("KuramaThreeHeadActive")~=true end,2,"form end clears extra heads")
 check(Stats.Get(player).MaxHealth==1420 and near(Stats.Get(player).Defense,7.2) and Stats.Get(player).AttackDamageBonus==56,"form end removes only form-owned stats")
 check(survivor:GetAttribute("ChakraCloakActive")==true,"unrelated ally cloak survives form end")

 Dev.Execute(player,"refresh");check(cast("KuramaForm"),"full form for death cleanup")
 preparePair();check(cast("KuramaThreeHead"),"three-head before owner death")
 local old=model;hp.Health=0
 waitFor(function()return Cloak.SharingCount(player)==0 and survivor:GetAttribute("ChakraCloakActive")~=true end,2,"owner death revokes all owned recipient grants")
 check(near(survivor.Humanoid.WalkSpeed,16),"owner death restores recipient movement")
 waitFor(function()return player.Character~=old and player.Character and player.Character:FindFirstChildOfClass("Humanoid") and Naruto.Get(player) and Naruto.Get(player).character==player.Character end,16,"normal respawn")
 model=player.Character;task.wait(.25)
 check(not Kurama.IsActive(player) and model:GetAttribute("KuramaThreeHeadActive")~=true and model:GetAttribute("KuramaActive")~=true,"respawn has no old form or side heads")
 check(Stats.Get(player).MaxHealth==1420 and near(Stats.Get(player).Defense,7.2) and Stats.Get(player).AttackDamageBonus==56,"respawn normal stats")
 check(cloneCount()==0 and Cloak.SharingCount(player)==0,"respawn has no stale summons or cloak owner grants")
 check(Three.Ready(player).KuramaThreeHead>workspace:GetServerTimeNow(),"three-head cooldown retained through death")
 check(select(2,cast("KuramaThreeHead"))=="Form","respawn cannot reuse old full-form technique")
end,debug.traceback)
if player and player.Character then
 Stats.SetAttributeLayer(player.Character,"CloakQAHeroA",nil);Stats.SetAttributeLayer(player.Character,"CloakQAHeroB",nil)
 if originalPivot and player.Character:FindFirstChild("HumanoidRootPart") then player.Character:PivotTo(originalPivot+Vector3.new(0,3,0)) end
end
for _,actorModel in actors do Fighters.Remove(actorModel);actorModel:Destroy() end
if floor then floor:Destroy() end
workspace:SetAttribute("CloakThreeHeadStatus",if ok then "PASS" else "FAIL")
workspace:SetAttribute("CloakThreeHeadError",if ok then "" else tostring(err))
print("[CloakThreeHeadQA]",if ok then "PASS" else "FAIL",checks,err or "")
