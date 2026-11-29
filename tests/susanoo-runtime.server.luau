--!nocheck
-- Inject only into a Studio play session. Uses the normal server script context.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local A=require(S.SasukeAbilityService);local Dev=require(S.DeveloperCommandService)
local Match=require(S.MatchService);local Combat=require(S.CombatService)
local count=0
local function check(name,ok) assert(ok,name);count+=1;print("[SusanooQA] PASS "..name);workspace:SetAttribute("SusanooQAChecks",count) end
local function waitFor(fn,seconds)local deadline=os.clock()+seconds;repeat if fn()then return end;task.wait(.1)until os.clock()>deadline;error("Wait timed out")end
local ok,err=xpcall(function()
 waitFor(function()return Match.GetState() and #game.Players:GetPlayers()>0 end,20)
 workspace:SetAttribute("DeveloperSoloMode",true);waitFor(function()return Match.GetState().phase=="InProgress"end,45)
 Match.GetState().nextWaveAt=workspace:GetServerTimeNow()+10000;require(S.MinionAIService).Reset();require(S.JungleService).Stop()
 require(game.ReplicatedStorage.Shared.Config.TowerConfig).Range=0;require(S.TowerService).CancelAll()
 local p=game.Players:GetPlayers()[1];p:SetAttribute("HeroId","Sasuke");p:LoadCharacterAsync()
 waitFor(function()return p.Character and string.find(p.Character:GetAttribute("HeroAppearanceVersion") or "","Sasuke") and require(S.NarutoAbilityService).Get(p)end,20)
 Dev.Execute(p,"level 30");Dev.Execute(p,"learnall");Dev.Execute(p,"nocd on");task.wait(.3)
 local m=p.Character;local r=m.HumanoidRootPart;local h=m.Humanoid
 r:SetNetworkOwner(nil);r.CFrame=CFrame.new(-275,36,0);r.AssemblyLinearVelocity=Vector3.zero
 local function cast(id)Dev.Execute(p,"refresh");return A.TryCast(p,id,1,workspace:GetServerTimeNow())end
 local speed,hip=h.WalkSpeed,h.HipHeight
 check("Garuda rejected by server",not cast("Garuda"))
 check("no flight speed or elevation",h.WalkSpeed==speed and h.HipHeight==hip and m:GetAttribute("GarudaActive")==nil)
 check("Sharingan",cast("Sharingan"));check("Mangekyo",cast("Mangekyo"))
 check("rib form",cast("SusanooRibs"));task.wait(.2)
 check("ribs retain separate silhouette",m.HeroAppearance:FindFirstChild("SusanooRib")~=nil)
 check("armoured form",cast("Susanoo"));task.wait(.3)
 check("armoured form has no legs or wings",not m.HeroAppearance:FindFirstChild("Rleg1") and not m.HeroAppearance:FindFirstChild("RightWing"))
 check("upper form has articulated forearm",m.HeroAppearance.Rarm2:GetAttribute("SusanooJoint")=="RightElbow")
 check("complete transformation",cast("CompleteSusanoo"));task.wait(3.3)
 check("complete form active",m:GetAttribute("SusanooForm")==3)
 local appearance=m.HeroAppearance
 for _,name in {"Rarm1","Rarm2","Larm1","Larm2","Rleg1","Rleg2","Lleg1","Lleg2","Head","RightWing","LeftWing","SusanooSword","SusanooLeftGrip","SusanooTenguMask"} do
  check("part "..name,appearance:FindFirstChild(name)~=nil and appearance[name]:GetAttribute("SusanooJoint")~=nil)
 end
 local before=r.CFrame
 local request=(workspace:GetAttribute("SusanooQARequest") or 1000)+1;workspace:SetAttribute("SusanooQARequest",request)
 check("basic attack accepted",Combat.TryAttack(p,request,m)=="Started")
 check("authoritative attack timestamps",m:GetAttribute("CombatAttackHitAt")>m:GetAttribute("CombatLastAttackAt") and m:GetAttribute("CombatAttackEndsAt")>m:GetAttribute("CombatAttackHitAt"))
 task.wait(1.5)
 check("cosmetics do not displace character",(r.Position-before.Position).Magnitude<1)
 check("Susanoo lightning charge",cast("SusanooChidori"));task.wait(.9)
 check("charge state retained",m:GetAttribute("ChidoriHeld")==true)
 check("mode exit",cast("SasukeModeOff"));task.wait(.8)
 check("complete form removed",m:GetAttribute("SusanooForm")==0 and not m.HeroAppearance:FindFirstChild("SusanooSword"))
 check("charge removed on exit",m:GetAttribute("ChidoriHeld")==false)
 -- Leave a fresh complete form available for visual inspection.
 cast("Sharingan");cast("Mangekyo");cast("CompleteSusanoo");task.wait(3.3)
 Dev.Execute(p,"refresh");workspace:SetAttribute("SusanooQA","PASS")
end,debug.traceback)
if not ok then workspace:SetAttribute("SusanooQA","FAIL");workspace:SetAttribute("SusanooQAError",err);warn(err)end
