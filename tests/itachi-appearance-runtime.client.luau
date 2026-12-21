--!nonstrict
-- Studio regression fixture: empty meshes simulate missing downloads without a network dependency.
local controllers=game.Players.LocalPlayer.PlayerScripts.Client.Controllers
local bind=require(controllers.ItachiBody)
local kakashi=require(controllers.KakashiJutsuEffects)
local function run()
 local model=Instance.new("Model")
 local costume=Instance.new("Folder");costume.Name="HeroAppearance";costume.Parent=model
 local function missing(name)
  local b=Instance.new("MeshPart")
  b.Name=name;b.Color=Color3.fromRGB(32,32,43);b.Size=Vector3.new(1,1.2,1)
  b.Anchored=true;b.Parent=model
  return b
 end
 local torso=missing("UpperTorso")
 missing("Head");missing("LeftUpperLeg")
 local eyes={}
 for i=1,2 do
  eyes[i]=Instance.new("Part");eyes[i].Name="Iris";eyes[i].Parent=costume
 end
 bind(model,costume)
 local arm=missing("RightUpperArm")
 task.wait()
 local proxy=costume.BackupUpperTorso
 assert(proxy.Color==torso.Color and proxy.Size==torso.Size)
 assert(proxy.Massless and not proxy.CanCollide and not proxy.CanQuery and not proxy.CanTouch)
 assert(not costume:FindFirstChild("BackupHead") and not costume:FindFirstChild("BackupLeftUpperLeg"))
 assert(costume.BackupRightUpperArm:FindFirstChildOfClass("WeldConstraint").Part0==arm)
 model:SetAttribute("ItachiEye",true);costume:SetAttribute("RosterVariant","Face1")
 task.wait()
 for _,eye in eyes do assert(eye:FindFirstChild("SharinganFlash")) end
 model:SetAttribute("ItachiEye",false);costume:SetAttribute("RosterVariant","Face0")
 torso.Transparency=1
 arm.LocalTransparencyModifier=1
 task.wait()
 for _,eye in eyes do assert(not eye:FindFirstChild("SharinganFlash")) end
 assert(proxy.Transparency==1 and costume.BackupRightUpperArm.LocalTransparencyModifier==1)
 torso.Transparency=0;arm.LocalTransparencyModifier=0
 model:SetAttribute("KakashiConcealed",true)
 model:SetAttribute("ItachiEye",true);costume:SetAttribute("RosterVariant","Face1")
 task.wait()
 assert(proxy.Transparency==0 and costume.BackupRightUpperArm.LocalTransparencyModifier==0)
 for _,eye in eyes do assert(not eye:FindFirstChild("SharinganFlash")) end
 arm:Destroy()
 task.wait()
 assert(not costume:FindFirstChild("BackupRightUpperArm"))
 eyes[1].Name="LeftSharingan"
 model:SetAttribute("KakashiConcealed",nil)
 model:SetAttribute("KakashiEyeActive",true)
 assert(kakashi.play({id="KakashiSharingan",character=model,origin=Vector3.zero}))
 assert(eyes[1].SharinganFlash.Brightness>0 and not eyes[2]:FindFirstChild("SharinganFlash"))
 task.wait(.45)
 assert(not eyes[1]:FindFirstChild("SharinganFlash"))
 model:Destroy()
end
run()
print("PASS Itachi missing meshes, hide/restore, shared iris activation and cleanup")
