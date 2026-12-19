--!strict
-- Run in a Studio client. A local target exercises all observer roles without
-- changing the live player's team or the server's concealment attributes.
assert(game:GetService("RunService"):IsStudio())
local player=game:GetService("Players").LocalPlayer
local appearance=require(player.PlayerScripts.Client.Controllers.HeroAppearanceTransition)
local visibility=require(game:GetService("ReplicatedStorage").Shared.Combat.EnemyVisibility)
local viewer=Instance.new("Model")
local target=Instance.new("Model")
target:SetAttribute("TeamId","Blue")
target:SetAttribute("ItachiHidden",true)
local body=Instance.new("Part")
body.Transparency=.17
body.LocalTransparencyModifier=.12
body.Parent=target
local face=Instance.new("Decal",body)
local lamp=Instance.new("PointLight",body)
local hp=Instance.new("BillboardGui",body)
local function check(viewerModel:Model,team:string,expected:number)
 local alpha=visibility.presentation(viewerModel,team,target)
 assert(alpha==expected)
 appearance.conceal(target,alpha)
 task.wait()
 assert(math.abs(body.Transparency-.17)<.001)
 assert(math.abs(body.LocalTransparencyModifier-math.max(.12,alpha))<.001)
 assert(math.abs(face.LocalTransparencyModifier-alpha)<.001)
 assert(lamp.Enabled==(alpha<1) and hp.Enabled==(alpha<1))
 assert((target:FindFirstChild("StealthSilhouette")~=nil)==(alpha>0 and alpha<1))
end
check(target,"Blue",.52)
check(viewer,"Blue",.52)
check(viewer,"Red",1)
local gear=Instance.new("Part")
gear.LocalTransparencyModifier=.31
gear.Parent=target
local sparks=Instance.new("ParticleEmitter",gear)
task.wait()
assert(gear.LocalTransparencyModifier==1 and not sparks.Enabled)
appearance.localFade(gear,.42)
assert(gear.LocalTransparencyModifier==1)
target:SetAttribute("BrushHidden",true)
target:SetAttribute("ItachiHidden",nil)
check(viewer,"Red",1)
target:SetAttribute("ZabuzaHidden",7)
target:SetAttribute("BrushHidden",nil)
check(viewer,"Red",1)
check(viewer,"Blue",.52)
assert(sparks.Enabled)
target:SetAttribute("ZabuzaHidden",nil)
check(viewer,"Red",0)
assert(math.abs(gear.LocalTransparencyModifier-.42)<.001)
target:Destroy()
viewer:Destroy()
print("PASS: owner, ally, enemy, late gear, effects, overlapping masks and restoration")
