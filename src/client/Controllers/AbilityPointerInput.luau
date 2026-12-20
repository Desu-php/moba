--!strict
local Players = game:GetService("Players")
local Gui = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local Pointer = {}

-- GetGuiObjectsAtPosition and InputObject.Position use inset-relative pixels.
-- GetMouseLocation and ViewportPointToRay use pixels from the window origin.
function Pointer.overHUD(position: Vector2): boolean
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not gui then return false end
	local hud = gui:FindFirstChild("AbilityHUD")
	local layout = if hud and Input.PreferredInput == Enum.PreferredInput.Touch then hud:FindFirstChild("Abilities") else nil
	for _, object in gui:GetGuiObjectsAtPosition(position.X, position.Y) do
		-- Keep empty space and the non-interactive aim hint tappable.
		if layout and (object == layout or (object.Parent == layout and object.Name == "AbilityStatus")) then continue end
		if (hud and object:IsDescendantOf(hud)) or object:IsA("GuiButton") then return true end
	end
	return false
end

function Pointer.overWorld(mouse: Vector2, viewport: Vector2): boolean
	local inset = Gui:GetGuiInset()
	if mouse.X < 0 or mouse.Y < inset.Y or mouse.X >= viewport.X or mouse.Y >= viewport.Y then return false end
	return not Pointer.overHUD(mouse - inset)
end

function Pointer.worldClick(processed: boolean, position: Vector3): boolean
	return not processed and not Pointer.overHUD(Vector2.new(position.X, position.Y))
end

function Pointer.hudClick(): boolean
	return not Gui.MenuIsOpen and Input:GetFocusedTextBox() == nil
end

return Pointer
