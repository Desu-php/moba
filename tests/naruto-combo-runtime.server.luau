--!nocheck
-- Run only in a temporary Studio Play after normal Naruto selection; restart afterward.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local A=require(S.AbilityService);local N=require(S.NarutoAbilityService);local Combo=require(S.NarutoComboService)
local Damage=require(S.DamageService)
local Resource=require(game.ReplicatedStorage.Shared.Abilities.NarutoResources)
local Dev=require(S.DeveloperCommandService);local P=require(S.HeroProgressionService);local Clones=require(S.NarutoSummonService)
local Teams=require(S.TeamService);local F=require(S.FighterStateService);local p=game.Players:GetPlayers()[1]
local serial=900000;local count=0;local m;local enemy;local blastHits=0;local ends={};local lastDebit=0
workspace:SetAttribute("NarutoComboQAStatus","RUNNING");workspace:SetAttribute("NarutoComboQAChecks",0);workspace:SetAttribute("NarutoComboQAError","")
local function check(ok,label) assert(ok,label);count+=1;workspace:SetAttribute("NarutoComboQAChecks",count);workspace:SetAttribute("NarutoComboQAStage",label) end
local function waitFor(fn,limit) local t=os.clock()+limit;repeat if fn()then return end;task.wait(.03)until os.clock()>t;error("timeout: "..tostring(workspace:GetAttribute("NarutoComboQAStage")))end
-- Exercise the same request validation, catalog and rate limiter as the client.
-- The head's second press intentionally bypasses the delay: its window is .5 s.
local function cast(id,target,immediate)
 if not immediate then task.wait(.38) end
 serial+=1;Resource.update(N.Get(p).pool,workspace:GetServerTimeNow());local before=N.Get(p).pool.mana;local ok,reason
 if target==nil then ok,reason=A.TryCast(p,serial,p.Character,id)
 else ok,reason=A.TryCast(p,serial,p.Character,id,target) end
 lastDebit=before-N.Get(p).pool.mana
 workspace:SetAttribute("NarutoComboQALastCast",id..":"..tostring(ok)..":"..tostring(reason))
 return ok,reason
end
local function refresh()Dev.Execute(p,"refresh");task.wait(.2)end
local function clones()local n=0;for _,r in Clones.GetAll()do if r.owner==p then n+=1 end end;return n end
local function sleeping(model)local fighter=F.Get(model);return fighter~=nil and fighter.sleep~=nil and fighter.sleep.active==true end
local event=Combo.Visual.Event:Connect(function(message)
 if message.kind=="NarutoComboBlast" then blastHits+=1
 elseif message.kind=="NarutoComboEnd" then ends[message.ability]=(ends[message.ability] or 0)+1 end
end)
local function placeCharacter()
 m=p.Character;m.HumanoidRootPart:SetNetworkOwner(nil);m:PivotTo(CFrame.new(-800,104,-800));task.wait(.25)
 for _,v in m:GetChildren()do if v:IsA("ForceField")then v:Destroy()end end
end
local ok,err=xpcall(function()
 waitFor(function()return p and p:GetAttribute("HeroChosenRound") and N.Get(p) and require(S.MatchService).GetState().phase=="InProgress"end,40)
 Dev.Execute(p,"level 30");Dev.Execute(p,"learnall");P.Get(p).Learned.ShadowClones=1;P.Publish(p)
 require(S.MatchService).GetState().nextWaveAt=workspace:GetServerTimeNow()+10000;require(S.MinionAIService).Reset();require(S.JungleService).Stop()
 local floor=Instance.new("Part");floor.Name="ComboQAFloor";floor.Anchored=true;floor.Size=Vector3.new(400,2,400);floor.Position=Vector3.new(-800,100,-800);floor.Parent=workspace
 placeCharacter()
 enemy=Instance.new("Model");enemy.Name="ComboQAEnemy";enemy:SetAttribute("EntityKind","Minion");enemy:SetAttribute("RoundId",m:GetAttribute("RoundId"))
 local root=Instance.new("Part");root.Name="HumanoidRootPart";root.Size=Vector3.new(2,4,2);root.Anchored=true;root.CanCollide=false;root.Position=m.HumanoidRootPart.Position+Vector3.new(0,0,-45);root.Parent=enemy
 local hp=Instance.new("Humanoid");hp.RequiresNeck=false;hp.MaxHealth=100000;hp.Health=100000;hp.Parent=enemy;enemy.PrimaryPart=root;enemy.Parent=workspace;Teams.RegisterNeutral(enemy);F.GetOrCreate(enemy)
 -- Oiroke is the rank-II enemy branch of the same clone cooldown.
 refresh();local oldCooldown=N.Get(p).clones.cooldownAt
 check(not cast("ShadowSleep",enemy),"rank I Oiroke rejected at public ingress")
 check(math.abs(lastDebit)<.01 and N.Get(p).clones.cooldownAt==oldCooldown,"rank I rejection has no debit or cooldown")
 P.Get(p).Learned.ShadowClones=2;P.Publish(p);refresh()
 check(cast("ShadowSleep",enemy),"rank II Oiroke admitted at public ingress")
 check(math.abs(lastDebit-200)<.01,"Oiroke exactly 200 ordinary mana")
 check((enemy:GetAttribute("SleepUntil") or 0)>workspace:GetServerTimeNow() and sleeping(enemy),"Oiroke applies real sleep")
 check(clones()==0,"Oiroke summons no combat clones")
 local sharedCooldown=N.Get(p).clones.cooldownAt;local accepted,reason=cast("ShadowClones")
 check(not accepted and reason=="Cooldown","Oiroke blocks ordinary clone reuse")
 check(math.abs(lastDebit)<.01 and N.Get(p).clones.cooldownAt==sharedCooldown,"shared cooldown rejection is free")
 check(Damage.ApplyAttack(m,hp,1)>0,"sleeping target receives ordinary attack")
 task.wait(.03);check(not sleeping(enemy),"attack wakes Oiroke sleep")
 refresh();check(cast("ShadowSleep",enemy),"second Oiroke admitted after refresh")
 waitFor(function()return not sleeping(enemy)end,3.5)
 check((enemy:GetAttribute("SleepUntil") or 0)<=workspace:GetServerTimeNow(),"Oiroke expires after native three seconds")
 -- Real Sage preparation and book selection, then the dedicated point helper.
 refresh();check(cast("CloneCommand","Hold"),"hold command admitted through public ingress")
 check(cast("SageMode"),"Sage mode admitted")
 waitFor(function()return N.Get(p).sageTechniquesReady end,6)
 check(cast("Rasengan"),"Sage base Rasengan admitted")
 check(cast("Rasenshuriken"),"Sage shuriken book admitted")
 check(cast("SageRasenshuriken"),"Sage held shuriken selected")
 waitFor(function()local s=N.Get(p);return s.q.active and s.q.active.phase=="Holding" and s.selfControlUntil<=workspace:GetServerTimeNow()end,3)
 local charge=N.Get(p).q.active;local expires=charge.expiresAt;local helperEnds=ends.CloneShuriken or 0;local helperHp=hp.Health
 check(cast("CloneShuriken",root.Position),"Sage point helper admitted at public ingress")
 check(math.abs(lastDebit-1000)<.01,"helper costs 200 plus 800 ordinary mana")
 check(N.Get(p).q.active==charge and charge.phase=="Holding" and charge.expiresAt==expires,"helper preserves held charge and deadline")
 waitFor(function()return clones()==4 end,2);check(true,"helper creates rank II ordinary clone burst")
 sharedCooldown=N.Get(p).clones.cooldownAt;accepted,reason=cast("ShadowClones")
 check(not accepted and reason=="Cooldown" and math.abs(lastDebit)<.01,"helper shares ordinary clone cooldown without second debit")
 check(Combo.Ready(p).CloneShuriken==sharedCooldown,"helper publishes shared clone deadline")
 waitFor(function()return (ends.CloneShuriken or 0)>helperEnds end,8)
 check(hp.Health<helperHp,"helper projectile and area deal damage")
 check(N.Get(p).q.active==charge and charge.phase=="Holding" and charge.expiresAt==expires,"completed helper leaves owner's shuriken ready")
 Clones.ClearOwner(p)
 local oldCharacter=m;p:LoadCharacterAsync()
 waitFor(function()return p.Character and p.Character~=oldCharacter and N.Get(p) and N.Get(p).character==p.Character and p.Character:FindFirstChild("HumanoidRootPart")end,10)
 placeCharacter();root.Position=m.HumanoidRootPart.Position+Vector3.new(0,0,-45)
 refresh();check(cast("KCM"),"KCM II admitted");task.wait(.6)
 local mana=N.Get(p).pool.mana;check(cast("KuramaHead"),"head costs private chakra")
 check(m:GetAttribute("KuramaHeadReadyUntil")>workspace:GetServerTimeNow(),"head continuation published")
 check(cast("KuramaHeadBomb",root.Position,true),"immediate followup accepted at public ingress")
 check(N.Get(p).pool.mana>=mana-.1,"head never spends ordinary mana")
 local before=hp.Health;waitFor(function()return hp.Health<before end,6)
 check(before-hp.Health>=342-.1 and before-hp.Health<=342+.1,"head A011 owner HP damage")
 waitFor(function()return not Combo.Busy(p)end,4);check(not cast("KuramaHead"),"head cooldown retained")
 check(cast("KcmCancel"),"leave KCM");waitFor(function()return not m:GetAttribute("KcmActive")end,3)
 refresh();check(cast("KuramaForm"),"full Kurama admitted");local target=m.HumanoidRootPart.Position+Vector3.new(0,0,-45)
 check(cast("ShadowClones"),"four ordinary Kurama clones");waitFor(function()return clones()==4 end,2)
 check(cast("CloneCommand","Hold"),"hold pair candidates")
 refresh();local beforeBlasts=blastHits
 check(cast("KuramaCloneCombo",target),"paired full-form combination admitted")
 check(math.abs(lastDebit-200)<.01,"paired combination exactly 200 ordinary mana")
 waitFor(function()return clones()==6 end,2);check(true,"two old clones consumed, four new summoned")
 waitFor(function()return blastHits>beforeBlasts end,5);check(true,"pair projectile contact triggers area")
 waitFor(function()return not Combo.Busy(p)end,3)
 local pool=N.Get(p).pool.mana;check(not cast("CloneShuriken",target),"helper forbidden in full form")
 check(N.Get(p).pool.mana>=pool-.1,"rejected wrong form no debit")
 m.Humanoid.Health=0;task.wait(.25);check(not Combo.Busy(p),"death clears preparation lock")
 check((m:GetAttribute("NarutoComboPreparingUntil") or 0)<=workspace:GetServerTimeNow(),"death clears public preparation deadline")
end,debug.traceback)
event:Disconnect();if enemy then F.Remove(enemy);Teams.RemoveNeutral(enemy);enemy:Destroy()end;Clones.ClearOwner(p)
workspace:SetAttribute("NarutoComboQAStatus",if ok then "PASS" else "FAIL");workspace:SetAttribute("NarutoComboQAError",if ok then "" else tostring(err))
print("[NarutoComboQA]",if ok then "PASS" else "FAIL",count,err or "")
