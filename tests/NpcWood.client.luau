-- Solo Studio, Madara at base. Start this LocalScript before NpcWood.server.
assert(game.RunService:IsStudio() and game.RunService:IsClient())
local player=game.Players.LocalPlayer
local hero=assert(player.Character)
assert(hero:GetAttribute("HeroId")=="Madara")
local controllers=player.PlayerScripts.Client.Controllers
local views=require(controllers.NpcViews)
local joints=require(game.ReplicatedStorage.Shared.Combat.RigJoints)
local hud=require(controllers.MobaHUDView)
local seen={}

local function group(key,timeout)
 local deadline=os.clock()+timeout
 repeat
  task.wait(.1)
  local visible={}
  for _,model in game.CollectionService:GetTagged("MadaraWoodClone") do
   if model:GetAttribute("SummonOwner")~=player.UserId then continue end
   local rig=views.get(model)
   if rig~=model and rig.Name==key and rig.HeroAppearance:FindFirstChild("Gunbai")
    and rig:GetAttribute("MadaraEye")==hero:GetAttribute("MadaraEye")
    and rig:GetAttribute("MadaraEyeRank")==hero:GetAttribute("MadaraEyeRank") then
    table.insert(visible,rig)
   end
  end
  if #visible==5 then return visible end
 until os.clock()>=deadline
 error("Timed out waiting for five dressed "..key.." in view")
end

local function measure(key,pass)
 local rigs=group(key,if key=="Madara_Wood" then 75 else 12)
 local parts,avatars,reused=0,0,0
 for _,rig in rigs do
  assert(rig.Humanoid.RigType==Enum.HumanoidRigType.R15 and #joints.Collect(rig)==15)
  assert(rig.Head.Transparency==0 and rig.UpperTorso.Transparency==0)
  assert(rig.HeroAppearance.Gunbai.FormVisualWeld.Part0==rig.UpperTorso)
  for _,item in rig:GetDescendants() do
   if item:IsA("BasePart") then
    assert(not item.CanCollide and not item.CanTouch and not item.CanQuery,item:GetFullName())
    parts+=1
   elseif item.Name=="AvatarJoint" then avatars+=1 end
  end
  if seen[rig] then reused+=1 end
  seen[rig]=true
 end
 assert(avatars==(if key=="Madara_WoodArmor" then 85 else 0))
 assert(pass~=2 or reused==5,"pooled rigs were not reused")
 script:SetAttribute(key..pass,table.concat({parts,avatars,reused},","))
 -- Exercise the actual PC bust even when this test runs in the device simulator.
 local host=Instance.new("Frame")
 local portrait=hud.portrait(host,UDim2.fromOffset(150,150),UDim2.new())
 hud.updatePortrait(portrait,hero)
 task.wait()
 local copy=assert(portrait.copy,"portrait did not mount")
 assert(copy.Head.Transparency==0 and copy.UpperTorso.Transparency==0)
 assert(not copy:FindFirstChild("MadaraAvatar"))
 assert(copy:FindFirstChild("Gunbai") and (copy:FindFirstChild("Face") or copy:FindFirstChild("Iris")))
 host:Destroy()
end
for pass=1,2 do
 measure("Madara_Wood",pass)
 measure("Madara_WoodArmor",pass)
 script:SetAttribute("Completed",pass)
end
print("PASS Madara R15, pooled clones, eyes, armor and portrait")
