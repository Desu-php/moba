--!strict
local Storage=game:GetService("ReplicatedStorage")
local Input=game:GetService("UserInputService")
local Gui=game:GetService("GuiService")
local Players=game:GetService("Players")
local Items=require(Storage.Shared.Config.ItemConfig)
local Aim=require(script.Parent.CameraController)
local Rounds=require(script.Parent.RoundController)
local keys={Enum.KeyCode.One,Enum.KeyCode.Two,Enum.KeyCode.Three,Enum.KeyCode.Q,Enum.KeyCode.E,Enum.KeyCode.R}
local Throw={Labels={"Ctrl+1","Ctrl+2","Ctrl+3","Ctrl+Q","Ctrl+E","Ctrl+R"}}
function Throw.slot(key: Enum.KeyCode): number?
 if not (Input:IsKeyDown(Enum.KeyCode.LeftControl) or Input:IsKeyDown(Enum.KeyCode.RightControl)) then return nil end
 if Input:IsKeyDown(Enum.KeyCode.LeftShift) or Input:IsKeyDown(Enum.KeyCode.RightShift) or Input:IsKeyDown(Enum.KeyCode.LeftAlt) or Input:IsKeyDown(Enum.KeyCode.RightAlt) then return nil end
 return table.find(keys,key)
end
function Throw.cast(id: string,clicked: boolean)
 local p=Players.LocalPlayer
 if Gui.MenuIsOpen or Input:GetFocusedTextBox() or p:GetAttribute("StatsOpen") or p:GetAttribute("ShopOpen") or p:GetAttribute("HeroSelectionOpen") or p:GetAttribute("DeveloperConsoleOpen") or p:GetAttribute("ObitoKamuiMapOpen") then return end
 local char=p.Character
 local state=p:FindFirstChild("HeroState")
 local remote=Storage:FindFirstChild("ThrowTool")
 if not char or not state or not remote or not remote:IsA("RemoteEvent") or not state:GetAttribute("Own_"..id) then return end
 local item=Items.Items[id]
 if item and item.ActiveCooldown then
  if ((state:GetAttribute("Ready_"..id) or 0) :: number)<=workspace:GetServerTimeNow() then
   remote:FireServer(id,Vector3.zero,Rounds.Current())
  end
  return
 end
 local cd=math.max((state:GetAttribute("NextThrow") or 0) :: number,(state:GetAttribute("Ready_"..id) or 0) :: number)
 if cd>workspace:GetServerTimeNow() then return end
 local ray=Aim.GetAimRay()
 if not clicked and not Aim.IsCaptured() and Input.MouseEnabled then ray=p:GetMouse().UnitRay end
 if not ray then return end
 local direction=ray.Direction.Unit*180
 local params=RaycastParams.new()
 params.FilterDescendantsInstances={char}
 local hit=workspace:Raycast(ray.Origin,direction,params)
 remote:FireServer(id,if hit then hit.Position else ray.Origin+direction,Rounds.Current())
end
return Throw
