--!nocheck
-- Studio visual fixture: an anchored Sasuke clone with HeroId="Preview",
-- SusanooForm=3 and a replicated HeroAppearance. It must not be a real player.
local m=workspace:FindFirstChild("SusanooVisualPreview");assert(m and m:GetAttribute("HeroId")=="Preview")
local f=m:FindFirstChild("DisplayedHeroAppearance");assert(f)
local V=require(game.Players.LocalPlayer.PlayerScripts.Client.Controllers.SusanooVisualController)
local now=workspace:GetServerTimeNow();local checks=0
local function check(name,value)assert(value,name);checks+=1 end
local function update(t)V.Update(m,t,1/60)end
m:SetAttribute("SusanooFormAt",now-2);update(now)
local torso=f.Torso.CFrame;local head=f.Head.CFrame;local wing=f.RightWing.CFrame
update(now+.3)
check("idle breath animates torso",(torso.Position-f.Torso.Position).Magnitude>.00001)
check("neck is articulated",(head.LookVector-f.Head.CFrame.LookVector).Magnitude>1e-6)
check("wings follow breathing torso",(wing.Position-f.RightWing.Position).Magnitude>1e-6)
for _,p in f:GetChildren()do if p:GetAttribute("SusanooJoint")then
 check("safe cosmetic "..p.Name,p.Anchored and not p.CanCollide and not p:FindFirstChild("FormVisualWeld"))
end end
local at=now+1;m:SetAttribute("CombatLastAttackAt",at);m:SetAttribute("CombatAttackEndsAt",at+1.1);m:SetAttribute("CombatAttackHitAt",at+.6);m:SetAttribute("CombatAttackSerial",1)
update(at+.32);local wind=f.Rarm2.CFrame
update(at+.6);local contact=f.Rarm2.CFrame
check("forearm sweeps through contact",(wind.Position-contact.Position).Magnitude>1)
check("blade trail active at hit",f.SusanooSword.SusanooSwordArc.Enabled)
local tip=m.HumanoidRootPart.CFrame:PointToObjectSpace(f.SusanooSword.CFrame:PointToWorldSpace(Vector3.new(0,-4.5,0)))
check("blade reaches forward combat area",tip.Z< -6 and math.abs(tip.X)<6 and math.abs(tip.Y)<3)
update(at+1.1);check("trail disabled after recovery",not f.SusanooSword.SusanooSwordArc.Enabled)
m:SetAttribute("ChidoriVariant","SusanooChidori");m:SetAttribute("ChidoriHeld",true);m:SetAttribute("ChidoriReadyAt",at-.5)
update(at);local charge=f.SusanooLeftGrip.Position;update(at+.6)
check("charge extends into contact without teleport",(charge-f.SusanooLeftGrip.Position).Magnitude>2)
check("sword trail stays off during lightning thrust",not f.SusanooSword.SusanooSwordArc.Enabled)
m:SetAttribute("ChidoriHeld",false);m:SetAttribute("ChidoriStrikeUntil",at+.9);update(at+.61)
check("lightning follows animated hand",f.SusanooLeftGrip:GetAttribute("SusanooJoint")=="LeftElbow")
m:SetAttribute("ChidoriStrikeUntil",0);m:SetAttribute("CombatAttackEndsAt",0);update(now)
workspace:SetAttribute("SusanooVisualQA","PASS");workspace:SetAttribute("SusanooVisualQAChecks",checks)
return checks
