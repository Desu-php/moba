--!strict
local I18n = require(script.Parent.Parent.Localization)
local Input = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local View = require(script.Parent.MobaHUDView)
local Pointer = require(script.Parent.AbilityPointerInput)
local Targeting = require(script.Parent.AbilityTargeting)

export type Card = {
	hovered: (GuiButton) -> boolean,
	show: (GuiButton, string, string, string, string?, string, string?) -> (),
}

local Tooltip = {}
local width, margin = 284, 6

-- One card follows the active slot across the main bar and every spellbook.
function Tooltip.new(panel: Frame, blocked: () -> boolean): Card
	local screen = assert(panel:FindFirstAncestorOfClass("ScreenGui"))
	local card = View.frame(screen, "AbilityTooltip", UDim2.fromOffset(width, 0), UDim2.new())
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.AnchorPoint = Vector2.new(0, 1)
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	card.BackgroundTransparency = .035
	card.ZIndex = 20
	card.Visible = false
	View.round(card, 8)
	View.rim(card, Color3.fromRGB(175, 135, 78), 1)
	View.tint(card, Color3.fromRGB(34, 49, 69), View.Ink)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = padding.PaddingLeft
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = padding.PaddingTop
	padding.Parent = card
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = card

	local function row(parent: Frame, name: string, order: number, size: number, color: Color3): TextLabel
		local label = View.label(parent, name, UDim2.new(1, 0, 0, 0), UDim2.new(), size)
		label.LayoutOrder = order
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.TextWrapped = true
		label.TextTruncate = Enum.TextTruncate.None
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = color
		return label
	end
	local header = View.frame(card, "Heading", UDim2.new(1, 0, 0, 20), UDim2.new())
	header.BackgroundTransparency = 1
	header.AutomaticSize = Enum.AutomaticSize.Y
	header.LayoutOrder = 1
	local badge = View.label(header, "Key", UDim2.fromOffset(19, 19), UDim2.fromOffset(0, 1), 13)
	badge.Font = Enum.Font.GothamBold
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = View.Ink
	View.round(badge)
	View.rim(badge, View.Brass, 1)
	local title = row(header, "Title", 1, 15, Color3.fromRGB(255, 222, 161))
	title.Position = UDim2.fromOffset(26, 0)
	title.Size = UDim2.new(1, -26, 0, 20)
	title.Font = Enum.Font.GothamBold
	local body = row(card, "Description", 2, 13, Color3.fromRGB(234, 237, 241))
	local info = row(card, "Cost", 3, 12, Color3.fromRGB(141, 214, 255))
	local status = row(card, "Status", 4, 13, Color3.fromRGB(255, 192, 132))

	local anchor: GuiButton? = nil
	local focused = true
	Input.WindowFocusReleased:Connect(function() focused = false; card.Visible = false end)
	Input.WindowFocused:Connect(function() focused = true end)
	local function hovered(button: GuiButton): boolean
		if Input.PreferredInput==Enum.PreferredInput.Touch then return false end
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

	local function place(button: GuiButton)
		local viewport = screen.AbsoluteSize
		local w = math.clamp(viewport.X - 2*margin, 1, width)
		card.Size = UDim2.fromOffset(w, 0)
		local top = button.AbsolutePosition - screen.AbsolutePosition
		local edge = panel.AbsolutePosition.Y - screen.AbsolutePosition.Y
		for _, notice in panel:GetChildren() do
			if notice:IsA("GuiObject") and notice.Visible and (notice:GetAttribute("Spellbook")
				or notice.Name == "AbilityStatus" or notice.Name == "CloneComboTip" or notice.Name == "ItemTooltip") then
				edge = math.min(edge, notice.AbsolutePosition.Y - screen.AbsolutePosition.Y)
			end
		end
		local x = math.clamp(top.X + (button.AbsoluteSize.X - w)/2, margin, math.max(margin, viewport.X - w - margin))
		local bottom = math.max(edge - margin, card.AbsoluteSize.Y + margin)
		if bottom > top.Y then
			local left, right = top.X - w - margin, top.X + button.AbsoluteSize.X + margin
			if left >= margin then x = left elseif right + w <= viewport.X - margin then x = right end
		end
		card.Position = UDim2.fromOffset(math.round(x), math.round(bottom))
	end
	local function refresh()
		local button = anchor
		if not card.Visible or not button then return end
		if not hovered(button) then card.Visible = false; return end
		place(button)
	end
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	Run.PreRender:Connect(function()
		if card.Visible and anchor and not hovered(anchor) then card.Visible = false end
	end)

	local function show(button: GuiButton, key: string, name: string, detail: string, expense: string?, state: string, id: string?)
		anchor = button
		badge.Text = key
		I18n.set(title, name)
		I18n.set(body, detail)
		body.Visible = detail ~= ""
		local targeted = id and Targeting.IsTargeted(id)
		local cost = if expense == "0 маны" or expense == "0 чакры" then "Без затрат" else expense
		local aim = if targeted and id then "ЛКМ · " .. Targeting.Caption(id) else ""
		I18n.set(info, if not cost then state .. " книгу" elseif aim == "" then cost else cost .. "    " .. aim)
		status.Visible = cost ~= nil and state ~= "" and state ~= "Готово" and state ~= "Сразу"
			and state ~= "Нажмите " .. key and not (targeted and state:sub(1, #"ЛКМ") == "ЛКМ")
		I18n.set(status, state)
		place(button)
		card.Visible = true
	end
	return { hovered = hovered, show = show }
end

return Tooltip
