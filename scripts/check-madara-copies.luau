-- Studio Play client, solo Madara at base. No attributes on the real hero change.
local run=game:GetService("RunService")
assert(run:IsStudio() and run:IsClient() and run:IsRunning())
local player=game.Players.LocalPlayer
local hero=assert(player.Character)
assert(hero:GetAttribute("HeroId")=="Madara","Select Madara first")
local modules=player.PlayerScripts.Client.Controllers
local views=require(modules.NpcViews)
local effects=require(modules.MadaraEffects)
local costume=require(modules.HeroAppearanceTransition)
local hud=require(modules.MobaHUDView)
local host=Instance.new("Frame")
local helper=assert(views.helper(hero,"MadaraProbe",workspace))
local function exercise()
 task.wait(.1)
 assert(#views.joints(helper)==15 and helper.Head.Transparency==0)
 assert(helper.HeroAppearance:FindFirstChild("Gunbai"))
 local portrait=hud.portrait(host,UDim2.fromOffset(150,150),UDim2.new())
 hud.updatePortrait(portrait,hero)
 local bust=assert(portrait.copy,"missing portrait")
 assert(bust.Head.Transparency==0 and bust.UpperTorso.Transparency==0)
 assert(not bust:FindFirstChild("MadaraAvatar"))
 if hero.HeroAppearance:GetAttribute("MadaraDetailed") then
  assert(bust.Face:GetAttribute("Stage")==hero.HeroAppearance.Face:GetAttribute("Stage"))
 else
  assert(bust.Iris.Color==hero.HeroAppearance.Iris.Color)
 end
 costume.conceal(helper,1)
 for _,part in helper:GetDescendants() do
  if part:IsA("BasePart") then assert(part.LocalTransparencyModifier==1,part.Name) end
 end
 costume.conceal(helper,0)
 assert(helper.Head.LocalTransparencyModifier==0)
 local point=helper:GetPivot().Position
 for _,id in {"Bind","Limbo"} do
  local msg={id=id,character=helper,life=helper:GetAttribute("LifeId"),origin=point,position=point,
   at=workspace:GetServerTimeNow(),duration=2}
  effects.play(msg)
  local layer=assert(workspace:FindFirstChild("Madara"..id),id)
  local heads=0
  local found=false
  for _,piece in layer:GetChildren() do
   assert(piece.Anchored and not piece.CanCollide and not piece.CanTouch and not piece.CanQuery)
   if piece.Name=="Head" and not piece:GetAttribute("HeroCosmetic") then heads+=1 end
   if piece:GetAttribute("ShadowSilhouette") then found=true end
  end
  assert(found and heads==(if id=="Bind" then 1 else 4),id.." missing silhouette")
  helper:SetAttribute("ItachiSealed",true)
  run.PreRender:Wait()
  run.Heartbeat:Wait()
  assert(not layer.Parent,"afterimage survived concealment")
  effects.play(msg)
  assert(not workspace:FindFirstChild("Madara"..id),"afterimage spawned while hidden")
  helper:SetAttribute("ItachiSealed",nil)
 end
 local grip=helper.HeroAppearance.Gunbai.FormVisualWeld
 grip.Part0=helper.RightHand
 grip.C0=CFrame.identity
 views.giveBack(helper)
 local prior=helper
 helper=assert(views.helper(hero,"MadaraProbe",workspace))
 assert(helper==prior and grip.Part0==helper.UpperTorso,"stale grip from pooled strike")
end
local ok,reason=pcall(exercise)
views.giveBack(helper)
host:Destroy()
assert(ok,reason)
print("PASS Madara R15 helper, portrait, Bind, Limbo, concealment and recycled grip")
