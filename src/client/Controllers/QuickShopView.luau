--!strict
local I18n = require(script.Parent.Parent.Localization)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Input = game:GetService("UserInputService")
local Items = require(Shared.Config.ItemConfig)
local Suggestions = require(Shared.Game.ShopSuggestions)
local Icons = require(script.Parent.ItemIcons)
local View = require(script.Parent.MobaHUDView)
local TouchLayout = require(script.Parent.TouchLayout)
local QuickShop = {}

local function button(parent: Instance, name: string, size: UDim2, y: number): TextButton
 local b = Instance.new("TextButton")
 b.Name = name
 b.Text = ""
 b.AnchorPoint = Vector2.new(1,0)
 b.Position = UDim2.new(1,0,0,y)
 b.Size = size
 b.BackgroundColor3 = View.Ink
 b.BackgroundTransparency = .08
 b.BorderSizePixel = 0
 View.round(b,9)
 b.Parent = parent
 return b
end

function QuickShop.new(gui: ScreenGui, open: () -> (), buy: (string) -> ())
 local dock = View.frame(gui,"QuickShop",UDim2.fromOffset(188,166),UDim2.new(1,-12,0,9))
 dock.AnchorPoint = Vector2.new(1,0)
 dock.BackgroundTransparency = 1
 dock.Visible = false
 local wallet = button(dock,"OpenShop",UDim2.fromOffset(154,38),0)
 View.rim(wallet,View.Brass,1)
 local coin = View.frame(wallet,"Ryo",UDim2.fromOffset(18,18),UDim2.fromOffset(10,10))
 coin.BackgroundColor3 = View.Gold
 View.round(coin)
 View.rim(coin,Color3.fromRGB(171,107,38),1.5)
 View.frame(coin,"Center",UDim2.fromOffset(6,6),UDim2.fromOffset(6,6)).BackgroundColor3 = View.Ink
 local balance = View.label(wallet,"Gold",UDim2.fromOffset(68,32),UDim2.fromOffset(31,3),17)
 balance.Font = Enum.Font.GothamBold
 balance.TextColor3 = View.Gold
 View.fit(balance,17)
 local hint = View.label(wallet,"Label",UDim2.fromOffset(50,32),UDim2.fromOffset(97,3),13)
 I18n.set(hint, "Лавка")
 View.fit(hint,13)
 wallet.Activated:Connect(function() open() end)
 local feedback = View.label(dock,"Feedback",UDim2.fromOffset(187,42),UDim2.new(1,0,0,172),13)
 feedback.AnchorPoint = Vector2.new(1,0)
 feedback.TextWrapped = true
 feedback.BackgroundTransparency = .1
 feedback.BackgroundColor3 = View.Ink
 feedback.Visible = false
 View.round(feedback,7)
 local rows: {{button: TextButton, caption: TextLabel, price: TextLabel, art: Frame, id: string?}} = {}
 for i=1,2 do
  local card = button(dock,"Offer"..i,UDim2.fromOffset(188,54),46+(i-1)*61)
  local rim = View.rim(card,View.Brass,1)
  rim.Transparency = if i==1 then .25 else .65
  local art = View.frame(card,"Art",UDim2.fromOffset(42,42),UDim2.new(1,-48,0,6))
  View.rim(art,View.Gold,1)
  local caption = View.label(card,"ItemName",UDim2.fromOffset(126,29),UDim2.fromOffset(9,3),13)
  caption.TextWrapped = true
  caption.TextXAlignment = Enum.TextXAlignment.Right
  View.fit(caption,13)
  local price = View.label(card,"Price",UDim2.fromOffset(126,19),UDim2.fromOffset(9,31),14)
  price.Font = Enum.Font.GothamBold
  price.TextColor3 = View.Gold
  price.TextXAlignment = Enum.TextXAlignment.Right
  local row = {button=card,caption=caption,price=price,art=art,id=nil :: string?}
  rows[i] = row
  card.Visible = false
  card.Activated:Connect(function()
   if dock.Visible and card.Visible and card.Active and row.id then buy(row.id) end
  end)
 end
 local function layout()
  local touch = Input.PreferredInput == Enum.PreferredInput.Touch
  local compact = gui.AbsoluteSize.X < 850 or gui.AbsoluteSize.Y < 460
  -- TouchHUD owns the balance beside KDA. Leave the next row for offers.
  wallet.Visible = not touch
  dock.Size = if touch then UDim2.fromOffset(100,42) else UDim2.fromOffset(188,166)
  dock.Position = if touch then UDim2.new(1,-5,0,TouchLayout.offerTop(gui.AbsoluteSize.X,gui.AbsoluteSize.Y)) else UDim2.new(1,-12,0,9)
  wallet.Size = UDim2.fromOffset(if compact then 104 else 154,38)
  hint.Visible = not compact
  for i,row in rows do
   row.button.Position = if touch then UDim2.new(1,-52*(i-1),0,0) else UDim2.new(1,0,0,46+(i-1)*61)
   row.button.Size = if touch then UDim2.fromOffset(48,42) else UDim2.fromOffset(if compact then 104 else 188,54)
   row.art.Position = if touch then UDim2.fromOffset(6,2) else UDim2.new(1,-48,0,6)
   row.art.Size = if touch then UDim2.fromOffset(36,36) else UDim2.fromOffset(42,42)
   row.caption.Visible = not touch and not compact
   row.price.BackgroundColor3=View.Ink
   row.price.BackgroundTransparency=if touch then .13 else 1
   row.price.TextSize=if touch then 12 else 14
   row.price.Position = if touch then UDim2.fromOffset(2,27) elseif compact then UDim2.fromOffset(3,11) else UDim2.fromOffset(9,31)
   row.price.Size = if touch then UDim2.fromOffset(44,15) elseif compact then UDim2.fromOffset(47,32) else UDim2.fromOffset(126,19)
   row.price.TextXAlignment = if touch or compact then Enum.TextXAlignment.Center else Enum.TextXAlignment.Right
  end
 end
 gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
 Input:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
 layout()
 local function show(gold: number, offers: {Suggestions.Offer}, pending: boolean, message: string, color: Color3)
  local touch = Input.PreferredInput == Enum.PreferredInput.Touch
  dock.Visible = not touch or #offers > 0 or message ~= ""
  balance.Text = tostring(gold)
  feedback.Visible = message ~= ""
  I18n.set(feedback, message)
  feedback.TextColor3 = color
  feedback.Position = UDim2.new(1,0,0,if touch then (if #offers > 0 then 46 else 0) else 46+#offers*61)
  for i,row in rows do
   local offer = offers[i]
   row.button.Visible = offer ~= nil
   row.button.Active = not pending
   row.button.AutoButtonColor = not pending
   if not offer then continue end
   if row.id ~= offer.id then
    row.id = offer.id
    local old = row.art:FindFirstChild("Icon")
    if old then old:Destroy() end
    Icons.draw(row.art,offer.id)
    I18n.set(row.caption, Items.Items[offer.id].Name)
   end
   row.price.Text = if pending then "…" else tostring(offer.cost)
  end
 end
 return {dock=dock,show=show}
end
return QuickShop
