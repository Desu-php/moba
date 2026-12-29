--!nonstrict
-- Injected only as a ModuleScript in the isolated Arena QA place.
return function(env)
 local state,s,waitFor=env.state,env.s,env.waitFor
 local abilities=require(s.AbilityService)
 local naruto=require(s.NarutoAbilityService)
 local rules=require(game.ReplicatedStorage.Shared.Game.ArenaRules)
 waitFor("scroll notice",function() return state:GetAttribute("ScrollPosition") end)
 assert(state:GetAttribute("ScrollType")==rules.RefreshScroll)
 local pos=state:GetAttribute("ScrollPosition")
 local due=workspace:GetServerTimeNow()+90
 for i,p in env.group do
  local session=assert(naruto.Get(p))
  local m=assert(p.Character)
  session.q.cooldownAt=due
  session.clones.cooldownAt=due
  session.sage.cooldownAt=due
  session.gama.cooldownAt=due
  session.variants.cooldowns.Odama=due
  session.meditationRecallAt=due
  m:SetAttribute("Ready_KuramaThreeHead",due)
  m:SetAttribute("Ready_Rasengan",due)
  m:SetAttribute("Ready_GamakichiOil",due)
  m:SetAttribute("ArenaCombat",due)
  m.Humanoid.Health=m.Humanoid.MaxHealth*.5
  session.pool.mana=session.pool.maximum*.5
  local ok,why=abilities.TryCast(p,1,m,"Rasengan")
  assert(not ok and why=="Cooldown","pre-refresh "..tostring(why))
  env.place(p,pos+Vector3.xAxis*(if i==1 then 1.6 else -1.6))
 end
 waitFor("single refresh",function() return not state:GetAttribute("ScrollPosition") end)
 local winner
 for _,p in env.group do
  local m,session=p.Character,naruto.Get(p)
  if not m:GetAttribute("ArenaRefreshAt") then
   assert(session.q.cooldownAt==due,"second recipient")
   continue
  end
  assert(not winner and not m:GetAttribute("ArenaBuff"),"duplicate refresh")
  winner=p
  assert(session.q.cooldownAt==0 and session.clones.cooldownAt==0 and session.sage.cooldownAt==0,"basic recovery")
  assert(session.gama.cooldownAt==0 and session.meditationRecallAt==0 and not next(session.variants.cooldowns),"variants")
  assert(m:GetAttribute("Ready_KuramaThreeHead")==0 and m:GetAttribute("Ready_Rasengan")==0,"HUD timers")
  assert(m:GetAttribute("Ready_GamakichiOil")==due and m:GetAttribute("ArenaCombat")==due,"summon timer")
  assert(m.Humanoid.Health<m.Humanoid.MaxHealth*.6 and session.pool.mana<session.pool.maximum*.95,"unexpected heal")
 end
 assert(winner,"no refresh recipient")
 env.park()
 local session=naruto.Get(winner)
 local accepted,why=abilities.TryCast(winner,2,winner.Character,"Rasengan")
 assert(accepted,why)
 local nextCast=session.q.cooldownAt
 assert(nextCast>workspace:GetServerTimeNow(),"new cooldown")
 task.wait(.4)
 assert(session.q.cooldownAt==nextCast,"refresh applied twice")
 env.mark("one refresh, preserved summon, re-cast")
end
