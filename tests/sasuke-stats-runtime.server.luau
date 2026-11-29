--!nocheck
-- Inject only into a temporary Studio Play server, never ship this fixture.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local Stats=require(S.CharacterStatsService)
local Progression=require(S.HeroProgressionService)
local Resource=require(S.NarutoAbilityService)
local Dev=require(S.DeveloperCommandService)
local Ability=require(S.SasukeAbilityService)
local p=game.Players:GetPlayers()[1]
local checks=0
local function check(value,label) assert(value,label);checks+=1;workspace:SetAttribute("SasukeStatsChecks",checks) end
local function near(a,b) return math.abs(a-b)<.001 end
local function waitFor(fn,limit)
 local untilAt=os.clock()+limit
 repeat if fn() then return end;task.wait(.05) until os.clock()>untilAt
 error("timeout")
end
local ok,err=xpcall(function()
 waitFor(function() return p and p:GetAttribute("HeroId")=="Sasuke" and Resource.Get(p) and require(S.MatchService).GetState().phase=="InProgress" end,35)
 local match=require(S.MatchService).GetState();match.nextWaveAt=workspace:GetServerTimeNow()+10000
 require(S.MinionAIService).Reset();require(S.JungleService).Stop()
 require(game.ReplicatedStorage.Shared.Config.TowerConfig).Range=0;require(S.TowerService).CancelAll()
 check(Progression.Get(p).Level==1,"fixture starts at level1")
 for level=1,30 do
  check(Dev.Execute(p,"level "..level),"level command")
  task.wait(.13)
  local s=Stats.Get(p);local m=p.Character;local pool=Resource.Get(p).pool
  local hp=300+20*math.floor((150+9*(level-1))/10)
  local mp=300+15*math.floor((140+12*(level-1))/10)
  check(s.MaxHealth==hp and m.Humanoid.MaxHealth==hp,"live health level "..level)
  check(s.MaxMana==mp and pool.maximum==mp and m:GetAttribute("MaxMana")==mp,"live mana and HUD level "..level)
  check(p.HeroState:GetAttribute("MaxHealth")==hp and p.HeroState:GetAttribute("MaxMana")==mp,"published stat ledger")
 end
 local m=p.Character;local h=m.Humanoid;local s=Stats.Get(p)
 check(h.MaxHealth==1120 and Resource.Get(p).pool.maximum==1020,"level30 source totals")
 check(s.Strength==41 and s.Agility==56 and s.Intelligence==48,"level30 attributes")
 check(near(h.WalkSpeed,275/16) and near(s.Defense,11.2),"movement and armor")
 check(near(s.ManaRegen,2.41),"mana regeneration")
 local nativeHealth=m:FindFirstChild("Health")
 check(not nativeHealth or not nativeHealth.Enabled,"default percentage regen disabled")
 h.Health=500;Resource.Get(p).pool.mana=400
 local at=os.clock();task.wait(2.1);local elapsed=os.clock()-at
 check(math.abs((h.Health-500)/elapsed-2.3)<.15,"actual HP regen 2.3/sec without duplicate default script")
 check(math.abs((Resource.Get(p).pool.mana-400)/elapsed-2.41)<.2,"actual mana regen 2.41/sec")
 m:SetAttribute("StrengthBonus",1);task.wait(.15)
 check(h.MaxHealth==1140,"temporary STR gives20 HP")
 m:SetAttribute("StrengthBonus",nil);task.wait(.15)
 check(h.MaxHealth==1120,"STR removal restores baseline")
 Dev.Execute(p,"learnall");Dev.Execute(p,"refresh")
 check(Ability.TryCast(p,"Sharingan",0,workspace:GetServerTimeNow()),"activate eyes")
 Dev.Execute(p,"refresh")
 check(Ability.TryCast(p,"CompleteSusanoo",0,workspace:GetServerTimeNow()),"complete form affordable with source mana")
 waitFor(function() return m:GetAttribute("SusanooForm")==3 end,4)
 check(h.MaxHealth==1720 and near(Stats.Get(p).Defense,101.2),"form adds HP and armor once")
 check(near(Stats.Get(p).WalkSpeed,375/16),"form source movement375")
 check(Resource.Get(p).pool.maximum==1020,"form cannot create Rinnegan mana")
 check(Ability.TryCast(p,"SusanooEnd",0,workspace:GetServerTimeNow()),"manual exit")
 check(h.MaxHealth==1120 and near(Stats.Get(p).WalkSpeed,275/16),"exit restores baseline")
 Ability.TryCast(p,"SasukeModeOff",0,workspace:GetServerTimeNow())
 h.Health=0
 waitFor(function() return p.Character~=m and p.Character and p.Character:FindFirstChildOfClass("Humanoid") and p.Character.Humanoid.Health>0 and Resource.Get(p) and Resource.Get(p).character==p.Character end,12)
 task.wait(.3);m=p.Character;h=m.Humanoid
 check(h.MaxHealth==1120 and Resource.Get(p).pool.maximum==1020,"respawn source pools")
 check(h.Health==1120 and near(Resource.Get(p).pool.mana,1020),"respawn full pools")
 check((m:GetAttribute("SusanooForm") or 0)==0,"respawn no form layer")
 h.Health=500;at=os.clock();task.wait(1.2);elapsed=os.clock()-at
 check(math.abs((h.Health-500)/elapsed-2.3)<.15,"respawn regen no duplicates")
 Dev.Execute(p,"refresh")
end,debug.traceback)
workspace:SetAttribute("SasukeStatsStatus",if ok then "PASS" else "FAIL")
workspace:SetAttribute("SasukeStatsError",if ok then "" else tostring(err))
print("[SasukeStatsQA]",if ok then "PASS" else "FAIL",checks,err or "")
