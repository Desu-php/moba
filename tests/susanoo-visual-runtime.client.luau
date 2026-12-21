--!nocheck
-- Studio client only. Keep the source player's attributes and combat state intact.
assert(game:GetService("RunService"):IsStudio())
local player=game:GetService("Players").LocalPlayer
local source=assert(player.Character)
local Rig=require(game.ReplicatedStorage.Shared.Combat.RigJoints)
local m=Instance.new("Model")
m.Name="SusanooVisualPreview"
m:SetAttribute("HeroId","Preview")
Rig.copyBody(source,m)
Rig.cosmetic(m)
local hp=Instance.new("Humanoid")
hp.RigType=Enum.HumanoidRigType.R15
hp.RequiresNeck=false
hp.BreakJointsOnDeath=false
hp.EvaluateStateMachine=false
hp.AutomaticScalingEnabled=false
hp.Parent=m
local suit=Instance.new("Folder")
suit.Name="HeroAppearance"
suit:SetAttribute("CostumeKey","Sasuke")
suit:AddTag("RosterR15Costume")
suit.Parent=m
m.Parent=workspace
local ok,result=xpcall(function()
local V=require(game.Players.LocalPlayer.PlayerScripts.Client.Controllers.SusanooVisualController)
local now=workspace:GetServerTimeNow();local checks=0
local function check(name,value)assert(value,name);checks+=1 end
local function update(t)V.Update(m,t,1/60)end
local function form(stage)
 m:SetAttribute("SusanooForm",stage)
 local deadline=os.clock()+5
 repeat
  task.wait()
  local active=m:FindFirstChild("SasukeAvatar")
  if (stage==0 and not active) or (active and active:GetAttribute("Stage")==stage) then return active end
 until os.clock()>deadline
 error("Missing local avatar stage "..stage)
end
local ribs=form(1)
check("separate rib silhouette",ribs:FindFirstChild("SusanooRib") and #ribs:GetChildren()==48)
local upper=form(2)
check("upper armor has no legs or wings",not upper:FindFirstChild("Rleg1") and not upper:FindFirstChild("RightWing"))
check("upper armor has articulated forearm",upper.Rarm2:GetAttribute("SusanooJoint")=="RightElbow")
check("R15 head visible in upper armor",m.Head.LocalTransparencyModifier==0)
local f=form(3)
for _,name in {"Rarm1","Rarm2","Larm1","Larm2","Rleg1","Rleg2","Lleg1","Lleg2","Head","RightWing","LeftWing","SusanooSword","SusanooLeftGrip","SusanooTenguMask"} do
 check("part "..name,f:FindFirstChild(name)~=nil and f[name]:GetAttribute("SusanooJoint")~=nil)
end
m:SetAttribute("SusanooFormAt",now-2);update(now)
local torso=f.Torso.CFrame;local head=f.Head.CFrame;local wing=f.RightWing.CFrame
update(now+.3)
check("R15 head hidden under complete armor",m.Head.LocalTransparencyModifier==1)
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
form(0)
check("restored head and original suit on exit",m.Head.LocalTransparencyModifier==0 and m.HeroAppearance==suit)
for _,piece in suit:GetChildren() do
 if piece:IsA("BasePart") then check("restored "..piece.Name,piece.LocalTransparencyModifier==0) end
end
workspace:SetAttribute("SusanooVisualQA","PASS");workspace:SetAttribute("SusanooVisualQAChecks",checks)
return checks
end,debug.traceback)
m:Destroy()
if not ok then workspace:SetAttribute("SusanooVisualQA","FAIL");error(result) end
return result
