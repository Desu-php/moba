--!nonstrict
-- Run in Studio on a local fixture; no match or character is modified.
local shared=game.ReplicatedStorage.Shared
local controllers=game.Players.LocalPlayer.PlayerScripts.Client.Controllers
local visual=require(controllers.SusanooVisualController)
local effects=require(controllers.ItachiEffects)
local profiles=require(shared.Config.CombatConfig).Profiles
local rules=require(shared.Combat.BasicAttackRules)
local reach=profiles.ItachiSusanoo.MaxTargetDistance
local m=Instance.new("Model")
local root=Instance.new("Part")
root.Name="HumanoidRootPart";root.Anchored=true;root.CFrame=CFrame.new(0,500,0);root.Parent=m
m.PrimaryPart=root
local hp=Instance.new("Humanoid");hp.RequiresNeck=false;hp.Parent=m
m:SetAttribute("HeroId","Itachi")
m:SetAttribute("ItachiForm",2)
m.Parent=workspace
local function check()
 local count=0
 for serial=1,2 do
  effects.avatar(m,2)
  local avatar=m.ItachiAvatar
  local sword=avatar.Totsuka
  local move=rules.strike(profiles.ItachiSusanoo.MeleeStyle,serial)
  local _,duration,delay=rules.timing(profiles.ItachiSusanoo,move,1)
  local at=100+serial
  m:SetAttribute("CombatLastAttackAt",at)
  m:SetAttribute("CombatAttackHitAt",at+delay)
  m:SetAttribute("CombatAttackEndsAt",at+duration)
  m:SetAttribute("CombatAttackSerial",serial)
  for i=0,120 do
   visual.Update(m,at+duration*i/120,duration/120)
   assert(sword.Position.Magnitude<600 and avatar.Yata.Position.Magnitude<600)
   count+=1
  end
  visual.Update(m,at+delay,1/60)
  local tip=root.CFrame:PointToObjectSpace(sword.Position+sword.CFrame.UpVector*sword.Size.Y/2)
  assert((tip-Vector3.new(0,0,-reach)).Magnitude<.45,tostring(tip))
  assert(sword.SusanooSwordArc.Enabled and avatar.Yata.Position.X<0)
  visual.Update(m,at+duration+.01,1/60)
  assert(not sword.SusanooSwordArc.Enabled)
  for _,piece in avatar:GetChildren() do
   assert(piece.Anchored and not piece.CanCollide and not piece.CanQuery and not piece.CanTouch)
  end
  effects.avatar(m,0)
  assert(not m:FindFirstChild("ItachiAvatar"))
 end
 effects.avatar(m,2)
 m:SetAttribute("ItachiCast","ItachiYata")
 m:SetAttribute("ItachiCastAt",104)
 visual.Update(m,105,1/60)
 local shield=root.CFrame:PointToObjectSpace(m.ItachiAvatar.Yata.Position)
 assert(math.abs(shield.X)<.1 and shield.Z < -3)
 return count
end
local ok,result=pcall(check)
m:Destroy()
assert(ok,tostring(result))
print("PASS Itachi sword contact and recovery, shield block, frames",result)
