--!strict
local Players=game:GetService("Players")
local Visibility=require(game:GetService("ReplicatedStorage").Shared.Combat.EnemyVisibility)
local CameraRules=require(game:GetService("ReplicatedStorage").Shared.Combat.CombatCameraRules)
local Views=require(script.Parent.NpcViews)
local Kurama=require(script.Parent.KuramaVisual)
local Aura={}
type Layer={folder:Folder,parts:{Part},at:number}
type State={folder:Folder,layers:{[string]:Layer}}
local states:{[Model]:State}={}
-- Reuse the detached neon pieces without keeping references to the owner.
local spare:{Layer}={}
local function recycle(layer:Layer)
 if #spare>=36 then layer.folder:Destroy();return end
 layer.folder.Parent=nil
 table.insert(spare,layer)
end
local function acquire():Layer
 local cached=table.remove(spare)
 if cached then return cached end
 local f=Instance.new("Folder")
 local parts:{Part}={}
 for _=1,18 do
  local p=Instance.new("Part")
  p.Name="ChakraStream"
  p.Anchored=true;p.CanCollide=false;p.CanQuery=false;p.CanTouch=false;p.CastShadow=false
  p.Material=Enum.Material.Neon;p.Parent=f;table.insert(parts,p)
 end
 return {folder=f,parts=parts,at=0}
end
local function updateLayer(state:State,form:string,enabled:boolean,root:BasePart,now:number)
 local layer=state.layers[form]
 if not enabled then
  if layer then recycle(layer);state.layers[form]=nil end
  return
 end
 if not layer then
  local fresh=acquire()
  fresh.folder.Name=form.."Aura"
  fresh.at=now
  for _,p in fresh.parts do
   p.Color=if form=="Kurama" then Color3.fromRGB(255,151,25) else Color3.fromRGB(231,174,80)
   if form~="Kurama" then p.Size=Vector3.new(.035,.18,.035) end
  end
  layer=fresh
  state.layers[form]=fresh
 end
 local t=now-layer.at
 local center=root.Position
 for i,p in layer.parts do
  local phase=(t*(if form=="Kurama" then 1.2 else .55)+i/18)%1
  local angle=i*2.399+t*.7
  local radius=(if form=="Kurama" then 1.5 else 2.2)+math.sin(phase*math.pi)*.5
  local pos=center+Vector3.new(math.cos(angle)*radius,-2.7+phase*6,math.sin(angle)*radius)
  if form=="Kurama" then p.Size=Vector3.new(.035,.7+phase,.035) end
  p.CFrame=CFrame.new(pos)*CFrame.Angles(0,angle,math.sin(angle)*.3)
  p.Transparency=.25+math.abs(phase-.5)*1.4
 end
 if not layer.folder.Parent then layer.folder.Parent=state.folder end
end
function Aura.Update(parent:Folder,now:number)
 local viewer=Players.LocalPlayer
 local team=viewer:GetAttribute("TeamId") :: string?
 local live:{[Model]:boolean}={}
 local models:{Model}={}
 for _,player in Players:GetPlayers() do if player.Character then table.insert(models,player.Character) end end
 local summons=workspace:FindFirstChild("HeroSummons")
 if summons then for _,model in summons:GetChildren() do if model:IsA("Model") and model:GetAttribute("NativeNarutoClone")==true then table.insert(models,model) end end end
 local view=CameraRules.view(workspace.CurrentCamera)
 for _,model in models do
  if model:GetAttribute("NativeNarutoClone") and Views.get(model)==model then continue end
  local root=model:FindFirstChild("HumanoidRootPart")
  if not root or not root:IsA("BasePart") then continue end
  local radius=if model:GetAttribute("HeroVisualForm")=="Kurama" then 40 elseif states[model] then 14 else 8
  if not CameraRules.intersects(view,root.Position,radius) then continue end
  local hp=model:FindFirstChildOfClass("Humanoid")
  local chakra=model:GetAttribute("KcmActive")==true or model:GetAttribute("KuramaActive")==true
  local sagePhase=model:GetAttribute("SagePhase");local auraUntil=model:GetAttribute("SageAuraUntil")
  -- Sage's visible aura ends before its stat layer. Morphs do not replace that independent timer.
  local sage=sagePhase=="Preparing" or (sagePhase=="Active" and typeof(auraUntil)=="number" and now<auraUntil)
  if not (chakra or sage) or not hp or hp.Health<=0 then continue end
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
 for model,state in states do
  if live[model] then continue end
  for _,layer in state.layers do recycle(layer) end
  state.folder:Destroy();states[model]=nil
 end
end
return Aura
