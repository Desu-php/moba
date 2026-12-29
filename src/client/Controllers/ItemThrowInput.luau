--!strict
local Storage=game:GetService("ReplicatedStorage")
local Input=game:GetService("UserInputService")
local Gui=game:GetService("GuiService")
local Players=game:GetService("Players")
local Items=require(Storage.Shared.Config.ItemConfig)
local Aim=require(script.Parent.CameraController)
local Targeting=require(script.Parent.AbilityTargeting)
local Rounds=require(script.Parent.RoundController)
local keys={Enum.KeyCode.One,Enum.KeyCode.Two,Enum.KeyCode.Three,Enum.KeyCode.Q,Enum.KeyCode.E,Enum.KeyCode.R}
local selected: string? = nil
local Throw={Labels={"Ctrl+1","Ctrl+2","Ctrl+3","Ctrl+Q","Ctrl+E","Ctrl+R"}}
function Throw.slot(key: Enum.KeyCode): number?
 if not (Input:IsKeyDown(Enum.KeyCode.LeftControl) or Input:IsKeyDown(Enum.KeyCode.RightControl)) then return nil end
 if Input:IsKeyDown(Enum.KeyCode.LeftShift) or Input:IsKeyDown(Enum.KeyCode.RightShift) or Input:IsKeyDown(Enum.KeyCode.LeftAlt) or Input:IsKeyDown(Enum.KeyCode.RightAlt) then return nil end
 return table.find(keys,key)
end
function Throw.cancel()
 selected=nil
 Players.LocalPlayer:SetAttribute("SelectingItem",nil)
end
function Throw.selected(): string?
 return selected
end
function Throw.cast(id: string,clicked: boolean,point: Vector2?)
 local previous=selected
 Throw.cancel()
 local p=Players.LocalPlayer
 if Gui.MenuIsOpen or Input:GetFocusedTextBox() or p:GetAttribute("StatsOpen") or p:GetAttribute("ShopOpen") or p:GetAttribute("HeroSelectionOpen") or p:GetAttribute("DeveloperConsoleOpen") or p:GetAttribute("KamuiAiming") then return end
 local char=p.Character
 local state=p:FindFirstChild("HeroState")
 local remote=Storage:FindFirstChild("ThrowTool")
 if not char or not state or not remote or not remote:IsA("RemoteEvent") or not state:GetAttribute("Own_"..id) then return end
 local item=Items.Items[id]
 if item and item.ActiveCooldown and not item.Aimed then
  if ((state:GetAttribute("Ready_"..id) or 0) :: number)<=workspace:GetServerTimeNow() then
   remote:FireServer(id,Vector3.zero,Rounds.Current())
  end
  return
 end
 local cd=math.max((state:GetAttribute("NextThrow") or 0) :: number,(state:GetAttribute("Ready_"..id) or 0) :: number)
 if cd>workspace:GetServerTimeNow() then return end
 if clicked then
  if previous~=id then
   selected=id
   p:SetAttribute("SelectingItem",id)
  end
  return
 end
 if not Aim.CanAim() then return end
 local root=char:FindFirstChild("HumanoidRootPart")
 if not root or not root:IsA("BasePart") then return end
 -- On empty ground throw horizontally at chest height. Taking the camera
 -- ray as projectile velocity would drive every projectile into the floor.
 local direction=Aim.GetAimDirection()
 if not direction then return end
 local aim=root.Position+Vector3.yAxis*.8+direction*100
 if item and item.Aimed and not point then
  local ray=Aim.GetAimRay()
  if ray and math.abs(ray.Direction.Y)>.001 then aim=ray.Origin+ray.Direction*((root.Position.Y-ray.Origin.Y)/ray.Direction.Y) end
 end
 local hit=if point or Input.PreferredInput~=Enum.PreferredInput.Touch then Targeting.Pick(point) else nil
 if point then
  local ray=Aim.GetAimRay(point)
  if ray and math.abs(ray.Direction.Y)>.001 then
   local flat=(ray.Origin+ray.Direction*((root.Position.Y-ray.Origin.Y)/ray.Direction.Y)-root.Position)*Vector3.new(1,0,1)
   if flat.Magnitude>.01 then aim=if item and item.Aimed then root.Position+flat else root.Position+Vector3.yAxis*.8+flat.Unit*100 end
  end
 end
 if hit then
  local model=hit.Instance:FindFirstAncestorOfClass("Model")
  local body=if model then model:FindFirstChild("HumanoidRootPart") else nil
  if body and body:IsA("BasePart") then aim=body.Position
  elseif math.abs(hit.Position.Y-root.Position.Y)>6 then aim=hit.Position end
 end
 remote:FireServer(id,aim,Rounds.Current())
end
Rounds.Watch(Throw.cancel)
return Throw
