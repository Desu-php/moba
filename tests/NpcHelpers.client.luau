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
   local original=assert(hero:FindFirstChild("HeroAppearance"))
   local costume=assert(m:FindFirstChild("HeroAppearance"))
   assert(costume:GetAttribute("AppearanceForm")==original:GetAttribute("AppearanceForm"))
   if not kakashi and original:GetAttribute("AppearanceForm")~="Kurama" then
    local key=assert(original:GetAttribute("CostumeKey"))
    assert(costume:HasTag("RosterR15Costume") and costume:GetAttribute("CostumeKey")==key)
    assert(typeof(costume:GetAttribute("RosterDetailed"))=="boolean")
    assert(costume:GetAttribute("RosterDetailed")==original:GetAttribute("RosterDetailed"))
    local visible={}
    for _,part in costume:GetChildren() do
     if part:IsA("BasePart") and part:GetAttribute("HeroCosmetic") and part.Transparency<1 then
      local body=part:GetAttribute("CosmeticBody")
      local weld=assert(part:FindFirstChild("FormVisualWeld"))
      assert(weld.Part0==m:FindFirstChild(body) and weld.Part1==part and part.Massless)
      visible[body]=true
     end
    end
    assert(visible.Head and visible.UpperTorso)
    assert(m.Head.Transparency==0 and m.UpperTorso.Transparency==0)
    assert(m.Head.Color==hero.Head.Color and m.UpperTorso.Color==hero.UpperTorso.Color)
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
