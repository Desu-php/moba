--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInput = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Config.ItemConfig)
local Rules = require(Shared.Game.ProgressionRules).configure(require(Shared.Config.ProgressionConfig), Items.Items)
local ItemIcons = require(script.Parent.ItemIcons)
local Rounds = require(script.Parent.RoundController)
local HUD = {}
local started = false
local colors = { Background = Color3.fromRGB(17, 24, 35), Card = Color3.fromRGB(29, 40, 55),
 Text = Color3.fromRGB(235, 242, 255), Muted = Color3.fromRGB(164, 182, 202), Gold = Color3.fromRGB(255, 207, 94),
 Green = Color3.fromRGB(83, 211, 151), Blue = Color3.fromRGB(90, 160, 255) }
local messages: { [string]: string } = {
 InventoryFull = "Инвентарь заполнен",
 Purchased = "Предмет куплен", NotEnoughGold = "Недостаточно золота", FullHealth = "Здоровье уже полное",
 TooFar = "Вернитесь к магазину своей базы", Dead = "Магазин доступен живому герою",
 Unavailable = "Магазин сейчас недоступен", RateLimited = "Слишком много запросов. Попробуйте ещё раз",
 Replay = "Запрос уже обработан", Busy = "Покупка уже выполняется", UnknownItem = "Неизвестный предмет", Malformed = "Некорректный запрос",
}
function HUD.Start()
 if started then return end; started = true
 task.spawn(function()
  local player = Players.LocalPlayer
  local state = player:WaitForChild("HeroState", 30)
  local match = ReplicatedStorage:WaitForChild("SurvivalState", 30)
  local remote = ReplicatedStorage:WaitForChild("ItemShop", 30)
  if not state or not match or not remote or not remote:IsA("RemoteEvent") then return end
  local gui = Instance.new("ScreenGui"); gui.Name = "HeroHUD"; gui.ResetOnSpawn = false; gui.DisplayOrder = 10
  gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; gui.Parent = player:WaitForChild("PlayerGui")
  local function round(parent: GuiObject, radius: number)
   local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, radius); c.Parent = parent
  end
  local function frame(parent: Instance, name: string, size: UDim2, position: UDim2): Frame
   local f = Instance.new("Frame"); f.Name = name; f.Size = size; f.Position = position; f.BorderSizePixel = 0
   f.BackgroundColor3 = colors.Background; f.Parent = parent; return f
  end
  local function label(parent: Instance, name: string, text: string, size: UDim2, position: UDim2, fontSize: number): TextLabel
   local l = Instance.new("TextLabel"); l.Name = name; l.Text = text; l.Size = size; l.Position = position
   l.BackgroundTransparency = 1; l.TextColor3 = colors.Text; l.Font = Enum.Font.GothamMedium; l.TextSize = fontSize
   l.TextXAlignment = Enum.TextXAlignment.Left; l.Parent = parent; return l
  end
  local function button(parent: Instance, name: string, text: string, size: UDim2, position: UDim2): TextButton
   local b = Instance.new("TextButton"); b.Name = name; b.Text = text; b.Size = size; b.Position = position
   b.BackgroundColor3 = colors.Gold; b.TextColor3 = colors.Background; b.TextSize = 14; b.Font = Enum.Font.GothamBold
   b.BorderSizePixel = 0; b.Parent = parent; round(b, 6); return b
  end
  local shade = frame(gui, "Shop", UDim2.fromScale(1, 1), UDim2.new()); shade.Visible = false
  shade.BackgroundColor3 = Color3.new(); shade.BackgroundTransparency = 0.4; shade.Active = true
  local panel = frame(shade, "Window", UDim2.fromScale(0.92, 0.88), UDim2.fromScale(0.5, 0.5))
  panel.AnchorPoint = Vector2.new(0.5, 0.5); round(panel, 12)
  local constraint = Instance.new("UISizeConstraint")
  constraint.MaxSize = Vector2.new(610, 525)
  constraint.Parent = panel
  label(panel, "Title", "Лавка шиноби", UDim2.new(1, -75, 0, 28), UDim2.fromOffset(16, 9), 21)
  local shopGold = label(panel, "Balance", "", UDim2.new(1, -72, 0, 22), UDim2.fromOffset(16, 38), 14)
  shopGold.TextColor3 = colors.Gold
  local close = button(panel, "Close", "×", UDim2.fromOffset(38, 38), UDim2.new(1, -50, 0, 10))
  local recommended = button(panel, "ForHero", "Для героя", UDim2.new(.5, -17, 0, 32), UDim2.fromOffset(12, 68))
  local all = button(panel, "AllItems", "Все предметы", UDim2.new(.5, -17, 0, 32), UDim2.new(.5, 5, 0, 68))
  local list = Instance.new("ScrollingFrame")
  list.Name = "Items"
  list.Position = UDim2.fromOffset(12, 108)
  list.Size = UDim2.new(1, -24, 1, -148)
  list.BackgroundTransparency = 1
  list.BorderSizePixel = 0
  list.CanvasSize = UDim2.new()
  list.AutomaticCanvasSize = Enum.AutomaticSize.Y
  list.ScrollBarThickness = 4
  list.Parent = panel
  local layout = Instance.new("UIListLayout")
  layout.Padding = UDim.new(0, 7)
  layout.SortOrder = Enum.SortOrder.LayoutOrder
  layout.Parent = list
  local status = label(panel, "Status", "", UDim2.new(1, -28, 0, 32), UDim2.new(0, 14, 1, -36), 12)
  status.TextWrapped = true

  type Card = {frame: Frame, buy: TextButton, reason: TextLabel, parts: {[string]: TextButton}}
  local cards: {[string]: Card} = {}
  local forHero = true
  local serial = 0
  local pending: number? = nil
  local refresh: () -> ()
  local function setOpen(open: boolean)
   shade.Visible = open
   player:SetAttribute("ShopOpen", open)
  end
  local function order(id: string, control: TextButton)
   if pending or not control.Active then return end
   serial += 1
   local request = serial
   pending = request
   status.Text = "Покупка…"
   refresh()
   remote:FireServer(request, id, Rounds.Current())
   task.delay(4, function()
    if pending == request then
     pending = nil
     status.Text = "Ответ задержался. Проверь инвентарь."
     refresh()
    end
   end)
  end
  local function makeCard(id: string): Card
   local item = Items.Items[id]
   local card = frame(list, id, UDim2.new(), UDim2.new())
   card.BackgroundColor3 = colors.Card
   round(card, 8)
   local art = frame(card, "Art", UDim2.fromOffset(50, 50), UDim2.fromOffset(8, 8))
   ItemIcons.draw(art, id)
   local name = label(card, "Name", item.Name, UDim2.new(1, -166, 0, 24), UDim2.fromOffset(66, 4), 15)
   name.TextTruncate = Enum.TextTruncate.AtEnd
   local desc = label(card, "Bonuses", item.Description, UDim2.new(1, -166, 0, 50), UDim2.fromOffset(66, 27), 12)
   desc.TextColor3 = colors.Muted
   desc.TextWrapped = true
   desc.TextYAlignment = Enum.TextYAlignment.Top
   local buy = button(card, "Buy", "", UDim2.fromOffset(86, 46), UDim2.new(1, -94, 0, 9))
   buy.Activated:Connect(function() order(id, buy) end)
   local reason = label(card, "PickReason", "", UDim2.new(1, -20, 0, 31), UDim2.fromOffset(10, 78), 12)
   reason.TextColor3 = colors.Blue
   reason.TextWrapped = true
   local parts: {[string]: TextButton} = {}
   for index, partId in item.Recipe or {} do
    local part = button(card, partId, "", UDim2.new(.5, -12, 0, 38), UDim2.new((index-1)*.5, 8, 1, -46))
    part.TextSize = 12
    part.TextWrapped = true
    parts[partId] = part
    part.Activated:Connect(function() order(partId, part) end)
   end
   return {frame=card, buy=buy, reason=reason, parts=parts}
  end
  local function tabs()
   for _, tab in {recommended, all} do
    local active = (tab == recommended) == forHero
    tab.BackgroundColor3 = if active then colors.Gold else colors.Card
    tab.TextColor3 = if active then colors.Background else colors.Muted
   end
  end
  local function showCatalog()
   tabs()
   local picks = Items.Picks[tostring(player:GetAttribute("HeroId"))] or Items.Picks.OrangeNinja
   for _, card in cards do card.frame.Visible = false end
   local function show(id: string, index: number, reason: string?)
    local card = cards[id]
    if not card then card = makeCard(id); cards[id] = card end
    card.frame.Visible = true
    card.frame.LayoutOrder = index
    card.reason.Visible = reason ~= nil
    card.reason.Text = reason or ""
    local height = 80 + (if reason then 31 else 0) + (if Items.Items[id].Recipe then 46 else 0)
    card.frame.Size = UDim2.new(1, -7, 0, height)
   end
   if forHero then
    for index, pick in picks do show(pick.Id, index, pick.Reason) end
   else
    for index, id in Items.Order do show(id, index, nil) end
   end
   list.CanvasPosition = Vector2.zero
   status.Text = "Купи предмет целиком или начни с компонента под ним."
   status.TextColor3 = colors.Muted
   refresh()
  end
  local function numberAttribute(name: string): number
   local value = state:GetAttribute(name)
   return if typeof(value) == "number" then value else 0
  end
  refresh = function()
   if not shade.Visible then return end
   local health = numberAttribute("CurrentHealth")
   if health <= 0 or match:GetAttribute("Phase") ~= "InProgress" or player:GetAttribute("Eliminated") == true then
    setOpen(false)
    return
   end
   local balance = numberAttribute("Gold")
   local owned: {[string]: boolean} = {}
   local count = 0
   for _, id in Items.Order do
    if state:GetAttribute("Own_" .. id) == true then owned[id] = true; count += 1 end
   end
   shopGold.Text = string.format("%d золота     ·     Инвентарь  %d / %d", balance, count, Items.Slots)
   for id, card in cards do
    if not card.frame.Visible then continue end
    local item = Items.Items[id]
    local cost = Rules.purchaseCost(owned, id)
    local room = Rules.hasRoom(owned, id)
    local fullHealth = item.Heal ~= nil and health >= numberAttribute("MaxHealth")
    local buy = card.buy
    buy.Active = pending == nil and not owned[id] and room and not fullHealth and balance >= cost
    buy.AutoButtonColor = buy.Active
    buy.BackgroundColor3 = if buy.Active then colors.Gold else colors.Background
    buy.TextColor3 = if buy.Active then colors.Background else colors.Muted
    buy.Text = if owned[id] then "Куплено" elseif not room then "Нет места" elseif fullHealth then "HP полные"
     else (if item.Recipe and cost < item.Cost then "Собрать" else "Купить") .. "\n" .. cost .. " зол."
    for partId, control in card.parts do
     local part = Items.Items[partId]
     control.Active = not owned[id] and not owned[partId] and pending == nil and balance >= part.Cost and Rules.hasRoom(owned, partId)
     control.AutoButtonColor = control.Active
     control.BackgroundColor3 = colors.Background
     control.TextColor3 = if owned[partId] then colors.Green elseif control.Active then colors.Gold else colors.Muted
     control.Text = if owned[partId] then "✓ " .. part.Name else part.Name .. " · " .. part.Cost
    end
   end
  end
  close.Activated:Connect(function() setOpen(false) end)
  recommended.Activated:Connect(function() forHero = true; showCatalog() end)
  all.Activated:Connect(function() forHero = false; showCatalog() end)
  UserInput.InputBegan:Connect(function(input, processed)
   if not processed and input.KeyCode == Enum.KeyCode.Escape then setOpen(false) end
  end)
  remote.OnClientEvent:Connect(function(kind: string, request: number?, success: boolean?, reason: string?, roundId: number?)
   if not Rounds.Accepts(roundId) then return end
   if kind == "Open" then
    forHero = true
    setOpen(true)
    showCatalog()
   elseif kind == "Result" and request == pending then
    pending = nil
    refresh()
    status.Text = messages[reason or "Unavailable"] or "Покупка недоступна"
    status.TextColor3 = if success then colors.Green else colors.Gold
   end
  end)
  Rounds.Watch(function() pending = nil; setOpen(false) end)
  state:GetAttributeChangedSignal("Revision"):Connect(refresh)
  state:GetAttributeChangedSignal("CurrentHealth"):Connect(refresh)
  state:GetAttributeChangedSignal("MaxHealth"):Connect(refresh)
  match:GetAttributeChangedSignal("Phase"):Connect(refresh)
  player:GetAttributeChangedSignal("Eliminated"):Connect(refresh)
  player:GetAttributeChangedSignal("HeroId"):Connect(function()
   if shade.Visible then showCatalog() end
  end)
 end)
end
return HUD
