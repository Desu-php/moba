-- Solo Studio. Run after the start of a fresh Madara match.
assert(game.RunService:IsStudio() and game.RunService:IsServer())
local s=game.ServerScriptService.Server.Services
local p=game.Players:GetPlayers()[1]
local d=require(s.DeveloperCommandService)
local ability=require(s.AbilityService)
local rigJoints=require(game.ReplicatedStorage.Shared.Combat.RigJoints)
local templates={}
assert(d.Execute(p,"level 30"))
task.wait(.6)
local pass=1
local function cast(id,k)
 assert(d.Execute(p,"refresh"))
 local ok,r=ability.TryCast(p,240000+pass*10+k,p.Character,id)
 script:SetAttribute(id..pass,tostring(ok)..tostring(r))
 assert(ok,r)
end
local function measure(id)
 local total,n,part,joint=0,0,0,0
 for _,m in game.CollectionService:GetTagged("MadaraWoodClone") do
  total+=1+#m:GetDescendants();n+=1
  for _,v in m:GetDescendants() do if v:IsA("BasePart") then part+=1 elseif v:IsA("JointInstance") or v:IsA("WeldConstraint") then joint+=1 end end
 end
 script:SetAttribute(id..pass,table.concat({n,total,part,joint},","))
 assert(n==5 and total==15 and part==5 and joint==0,id)
 local key=if id=="Armor" then "Madara_WoodArmor" else "Madara_Wood"
 local rig=assert(game.ReplicatedStorage.NpcSkins:FindFirstChild(key))
 assert(rig.PrimaryPart==rig.HumanoidRootPart and #rigJoints.Collect(rig)==15)
 assert(rig.Head.Transparency==0 and rig.UpperTorso.Transparency==0)
 assert(rig.HeroAppearance:GetAttribute("AppearanceForm")=="Madara")
 assert(#rig:GetDescendants()==rig:GetAttribute("PartsReady"))
 assert((rig:FindFirstChild("MadaraAvatar")~=nil)==(id=="Armor"))
 if pass==2 then assert(templates[key]==rig,"template rebuilt on second cast") end
 templates[key]=rig
 for _,m in game.CollectionService:GetTagged("MadaraWoodClone") do
  assert(m:GetAttribute("NpcSkin")==key)
  assert(m:GetAttribute("MadaraEyeRank")==p.Character:GetAttribute("MadaraEyeRank"))
 end
end
for i=1,2 do
 pass=i
 if i>1 then
  local deadline=os.clock()+65
  repeat task.wait(.5) until (#game.CollectionService:GetTagged("MadaraWoodClone")==0 and p.Character:GetAttribute("MadaraForm")~=2) or os.clock()>deadline
  assert(os.clock()<=deadline,"first group did not expire")
 end
 cast("WoodClones",1)
 task.wait(3)
 measure("Normal")
 task.wait(2)
 cast("MadaraSusanoo",2)
 task.wait(2)
 measure("Armor")
end
