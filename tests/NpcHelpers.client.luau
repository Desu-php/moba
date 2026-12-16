-- Solo Studio, LocalScript in PlayerScripts, in a fresh match before a summon.
assert(game.RunService:IsStudio() and game.RunService:IsClient())
local p=game.Players.LocalPlayer
local hero=assert(p.Character)
local views=require(p.PlayerScripts.Client.Controllers.NpcViews)
local kakashi=hero:GetAttribute("HeroId")=="Kakashi"
assert(kakashi or hero:GetAttribute("HeroId")=="OrangeNinja")
local seen={}
local sets=if kakashi then {Raiden=1} else {SagePreparationClone=4,KcmRasenganClone=1,ShurikenHelperClone=1,RasenganPreparationHelper=1}
for pass=1,2 do
 local elapsed,total,reused=0,0,0
 for name,n in sets do
  local batch={}
  for i=1,n do
   local start=os.clock()
   local m=assert(views.helper(hero,name,workspace),name)
   elapsed+=os.clock()-start
   assert(m.Humanoid.RigType==Enum.HumanoidRigType.R15 and not m.Humanoid.EvaluateStateMachine)
   assert(m:GetAttribute("EntityKind")=="Cosmetic" and not m:GetAttribute("RasenganHelper"))
   assert(#views.joints(m)==15)
   if not kakashi then
    assert(m:FindFirstChildOfClass("Shirt").ShirtTemplate==hero:FindFirstChildOfClass("Shirt").ShirtTemplate)
    assert(m:FindFirstChildOfClass("Pants").PantsTemplate==hero:FindFirstChildOfClass("Pants").PantsTemplate)
   end
   for _,obj in m:GetDescendants() do
    assert(not obj:IsA("LuaSourceContainer"))
    if obj:IsA("BasePart") then assert(not obj.CanCollide and not obj.CanQuery and not obj.CanTouch and obj.LocalTransparencyModifier==0) end
   end
   for _,entry in views.joints(m) do
    assert(entry.joint.Transform==CFrame.identity)
    entry.joint.Transform=CFrame.Angles(.1,.1,.1)
   end
   if pass==2 then assert(seen[m]) end
   assert(m.Name==name)
   if seen[m] then reused+=1 end
   seen[m]=true
   m:SetAttribute("RasenganHelper",true)
   m.PrimaryPart.LocalTransparencyModifier=.4
   table.insert(batch,m)
   total+=1
  end
  for _,m in batch do views.giveBack(m);assert(not m.Parent) end
 end
 script:SetAttribute("Pass"..pass,("%d rigs, %d reused, %.3f ms acquire"):format(total,reused,elapsed*1000))
end
