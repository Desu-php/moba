--!strict
local Players=game:GetService("Players")
local Visibility=require(game:GetService("ReplicatedStorage").Shared.Combat.EnemyVisibility)
local Kurama=require(script.Parent.KuramaVisual)
local Aura={}
type Layer={folder:Folder,parts:{Part},at:number}
type State={folder:Folder,layers:{[string]:Layer}}
local states:{[Model]:State}={}
local function updateLayer(state:State,form:string,enabled:boolean,root:BasePart,now:number)
 local layer=state.layers[form]
 if not enabled then
  if layer then layer.folder:Destroy();state.layers[form]=nil end
  return
 end
 if not layer then
  local f=Instance.new("Folder");f.Name=form.."Aura";f.Parent=state.folder
  local parts:{Part}={}
  for _=1,18 do
   local p=Instance.new("Part");p.Name="ChakraStream";p.Anchored=true;p.CanCollide=false;p.CanQuery=false;p.CanTouch=false;p.CastShadow=false;p.Material=Enum.Material.Neon;p.Parent=f;table.insert(parts,p)
  end
  local created:Layer={folder=f,parts=parts,at=now};layer=created;state.layers[form]=created
 end
 local t=now-layer.at
 for i,p in layer.parts do
  local phase=(t*(if form=="Kurama" then 1.2 else .55)+i/18)%1
  local angle=i*2.399+t*.7
  local radius=(if form=="Kurama" then 1.5 else 2.2)+math.sin(phase*math.pi)*.5
  local pos=root.Position+Vector3.new(math.cos(angle)*radius,-2.7+phase*6,math.sin(angle)*radius)
  p.Color=if form=="Kurama" then Color3.fromRGB(255,151,25) else Color3.fromRGB(231,174,80)
  p.Size=Vector3.new(.035,if form=="Kurama" then .7+phase else .18,.035)
  p.CFrame=CFrame.new(pos)*CFrame.Angles(0,angle,math.sin(angle)*.3)
  p.Transparency=.25+math.abs(phase-.5)*1.4
 end
end
function Aura.Update(parent:Folder,now:number)
 local viewer=Players.LocalPlayer
 local team=viewer:GetAttribute("TeamId") :: string?
 local live:{[Model]:boolean}={}
 local models:{Model}={}
 for _,player in Players:GetPlayers() do if player.Character then table.insert(models,player.Character) end end
 local summons=workspace:FindFirstChild("HeroSummons")
 if summons then for _,model in summons:GetChildren() do if model:IsA("Model") and model:GetAttribute("NativeNarutoClone")==true then table.insert(models,model) end end end
 local camera=workspace.CurrentCamera
 local origin=if camera then camera.Focus.Position else nil
 for _,model in models do
  local root=model:FindFirstChild("HumanoidRootPart");local hp=model:FindFirstChildOfClass("Humanoid")
  local chakra=model:GetAttribute("KcmActive")==true or model:GetAttribute("KuramaActive")==true
  local sagePhase=model:GetAttribute("SagePhase");local auraUntil=model:GetAttribute("SageAuraUntil")
  -- Sage's visible aura ends before its stat layer. Morphs do not replace that independent timer.
  local sage=sagePhase=="Preparing" or (sagePhase=="Active" and typeof(auraUntil)=="number" and now<auraUntil)
  if not (chakra or sage) or not root or not root:IsA("BasePart") or not hp or hp.Health<=0 or (origin and (root.Position-origin).Magnitude>120) then continue end
  local mask=Visibility.presentation(viewer.Character,team,model)
  if mask>=1 then continue end
  if model:GetAttribute("HeroVisualForm")=="Kurama" then Kurama.Avatar(model,root,now) end
  if mask>0 then continue end
  live[model]=true
  local state=states[model]
  if not state then
   local f=Instance.new("Folder");f.Name="ChakraAura";f.Parent=parent
   local createdState:State={folder=f,layers={}};state=createdState;states[model]=createdState
  end
  updateLayer(state,"Kurama",chakra,root,now)
  updateLayer(state,"Sage",sage,root,now)
 end
 for model,state in states do if not live[model] then state.folder:Destroy();states[model]=nil end end
end
return Aura
