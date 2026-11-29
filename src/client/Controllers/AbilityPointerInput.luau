--!strict
-- A locked pointer aims at the world, even when a HUD label covers the reticle.
local Players=game:GetService("Players")
local Input=game:GetService("UserInputService")
local Camera=require(script.Parent.CameraController)
local M={}
function M.overHUD(position:Vector3):boolean
 local gui=Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
 local hud=if gui then gui:FindFirstChild("AbilityHUD") else nil
 if gui and hud then
  for _,object in gui:GetGuiObjectsAtPosition(position.X,position.Y) do
   if object:IsDescendantOf(hud) then return true end
  end
 end
 return false
end
function M.worldClick(processed:boolean,position:Vector3):boolean
 local over=M.overHUD(position)
 return if Camera.IsCaptured() then not processed or over else not processed and not over
end
function M.hudClick():boolean
 return not Input.MouseEnabled or not Camera.IsCaptured()
end
return M
