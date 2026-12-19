--!strict
local Input = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local View = require(script.Parent.MobaHUDView)
local Pointer = require(script.Parent.AbilityPointerInput)
local Targeting = require(script.Parent.AbilityTargeting)

export type Card = {
	hovered: (GuiButton) -> boolean,
	show: (GuiButton, string, string, string, string, string?, string, string?) -> (),
}

local Tooltip = {}

function Tooltip.new(panel: Frame, blocked: () -> boolean): Card
	local screen = assert(panel:FindFirstAncestorOfClass("ScreenGui"))
	local card = View.frame(screen, "AbilityTooltip", UDim2.fromOffset(352, 0), UDim2.new())
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	card.ZIndex = 20
	card.Visible = false
	View.round(card, 8)
	View.border(card, View.Brass)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(Color3.fromRGB(33, 47, 66), View.Ink)
	gradient.Parent = card
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 16)
	padding.PaddingRight = UDim.new(0, 16)
	padding.PaddingTop = UDim.new(0, 12)
	padding.PaddingBottom = UDim.new(0, 14)
	padding.Parent = card
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = card

	local function row(name: string, order: number, size: number, color: Color3): TextLabel
		local label = View.label(card, name, UDim2.new(1, 0, 0, 0), UDim2.new(), size)
		label.LayoutOrder = order
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.TextWrapped = true
		label.TextTruncate = Enum.TextTruncate.None
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = color
		return label
	end
	local category = row("Category", 1, 12, View.Gold)
	local title = row("Title", 2, 22, Color3.fromRGB(249, 244, 230))
	title.Font = Enum.Font.GothamBold
	local rule = View.frame(card, "Divider", UDim2.new(1, 0, 0, 1), UDim2.new())
	rule.LayoutOrder = 3
	rule.BackgroundColor3 = View.Gold
	rule.BackgroundTransparency = 0.6
	local body = row("Description", 4, 15, Color3.fromRGB(222, 226, 228))
	local cost = row("Cost", 5, 14, Color3.fromRGB(137, 205, 246))
	local status = row("Status", 6, 13, Color3.fromRGB(200, 206, 198))

	local anchor: GuiButton? = nil
	local focused = true
	Input.WindowFocusReleased:Connect(function() focused = false; card.Visible = false end)
	Input.WindowFocused:Connect(function() focused = true end)
	local function hovered(button: GuiButton): boolean
		if not focused or not Input.MouseEnabled or not Pointer.hudClick() or blocked() then return false end
		local mouse = Input:GetMouseLocation() - (button.AbsolutePosition - screen.AbsolutePosition)
		local size = button.AbsoluteSize
		if mouse.X < 0 or mouse.Y < 0 or mouse.X >= size.X or mouse.Y >= size.Y then return false end
		local parent: Instance? = button
		while parent and parent:IsA("GuiObject") do
			if not parent.Visible then return false end
			parent = parent.Parent
		end
		return screen.Enabled and parent == screen
	end
	Run.PreRender:Connect(function()
		local button = anchor
		if not card.Visible or not button then return end
		if not hovered(button) then card.Visible = false; return end
		local viewport = screen.AbsoluteSize
		local width = math.clamp(viewport.X - 16, 1, 352)
		card.Size = UDim2.fromOffset(width, 0)
		local top = button.AbsolutePosition - screen.AbsolutePosition
		local deck = button.Parent
		local edge = if deck and deck:IsA("Frame") then deck.AbsolutePosition.Y - screen.AbsolutePosition.Y else top.Y
		-- Leave the aiming prompt and clone instruction visible above the primary row.
		if deck == panel or (deck and deck:GetAttribute("Spellbook")) then
			for _,notice in panel:GetChildren() do
				if notice:IsA("GuiObject") and notice.Visible and (notice:GetAttribute("Spellbook")
					or notice.Name=="AbilityStatus" or notice.Name=="CloneComboTip" or notice.Name=="ItemTooltip") then
					edge = math.min(edge, notice.AbsolutePosition.Y - screen.AbsolutePosition.Y)
				end
			end
		end
		local h = card.AbsoluteSize.Y
		local x = math.clamp(top.X, 8, math.max(8, viewport.X - width - 8))
		local y = math.clamp(edge - h - 6, 8, math.max(8, viewport.Y - h - 8))
		-- Keep the hovered slot accessible when a tall deck leaves little room above it.
		if y + h > top.Y and y < top.Y + button.AbsoluteSize.Y then
			local left = top.X - width - 6
			local right = top.X + button.AbsoluteSize.X + 6
			if left >= 8 then x = left elseif right + width <= viewport.X - 8 then x = right end
		end
		card.Position = UDim2.fromOffset(x, y)
	end)
	local function show(button: GuiButton, key: string, group: string, name: string, detail: string, expense: string?, state: string, id: string?)
		anchor = button
		category.Text = key .. "   /   " .. group
		title.Text = name
		body.Text = detail
		local aim = if id and Targeting.IsTargeted(id) then Targeting.Caption(id) .. "    /    " else ""
		cost.Text = if expense then aim .. "Расход · " .. expense else ""
		cost.Visible = expense ~= nil
		status.Text = state
		card.Visible = true
	end
	return { hovered = hovered, show = show }
end

return Tooltip
